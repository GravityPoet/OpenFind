import AppKit
import Testing
@testable import OpenFind

@MainActor
@Suite("Quick Search terminal paste", .serialized)
struct QuickTerminalPasteTests {
    @Test func pasteAfterPrefixKeepsCommandsSeparateUntilReturn() async throws {
        _ = NSApplication.shared
        let delivered = PasteDelivery()
        let controller = QuickSearchWindowController(
            onShowFullSearch: { _ in Issue.record("Unexpected full search") },
            sendTerminalCommand: { await delivered.record($0.text) }
        )
        defer { controller.close() }
        controller.show()
        controller.beginTerminalCommand()
        let model = controller.viewModel
        let editor = try #require(controller.panel?.firstResponder as? NSTextView)
        try await waitUntil { editor.string == "g " && editor.selectedRange().location == 2 }
        let first = "printf '%s' 'first +tcp @example.test'"
        let second = "printf '%s' 'second +short'"
        let expected = first + "; " + second
        paste(first + "\n" + second, into: editor)
        try await waitUntil { !model.isSearching }
        #expect(editor.string == "g " + expected)
        #expect(model.query == editor.string)
        #expect(model.selectedResult?.action == .terminal(expected))
        #expect(model.statusMessage == String(format: L("Quick Search Terminal Paste Review"), 2))
        #expect(await delivered.commands.isEmpty)
        controller.panel?.onOpen?()
        try await waitUntil { !controller.isVisible && !model.isSendingCommand }
        #expect(await delivered.commands == [expected])
    }

    @Test func fullPrefixedPasteHandlesCRLFBlankLinesAndFinalReturn() async throws {
        _ = NSApplication.shared
        let controller = QuickSearchWindowController(onShowFullSearch: { _ in })
        defer { controller.close() }
        controller.show()
        let editor = try #require(controller.panel?.firstResponder as? NSTextView)
        paste("G printf one\r\n  \r\nprintf two\rprintf three\n", into: editor)
        let expected = "printf one; printf two; printf three"
        try await waitUntil { !controller.viewModel.isSearching }
        #expect(editor.string == "G " + expected)
        #expect(controller.viewModel.selectedResult?.action == .terminal(expected))
        #expect(controller.viewModel.statusMessage == String(format: L("Quick Search Terminal Paste Review"), 3))
    }

    @Test func immediateReturnSendsOnlyTheLatestEditOnce() async throws {
        _ = NSApplication.shared
        let delivered = PasteDelivery()
        let controller = QuickSearchWindowController(
            onShowFullSearch: { _ in Issue.record("Unexpected full search") },
            sendTerminalCommand: { await delivered.record($0.text) }
        )
        defer { controller.close() }
        controller.show()
        let panel = try #require(controller.panel)
        let editor = try #require(panel.firstResponder as? NSTextView)
        paste("g printf old", into: editor)
        try await waitUntil { controller.viewModel.selectedResult != nil }
        let stale = try #require(controller.viewModel.selectedResult)
        editor.selectAll(nil)
        paste("g printf first\nprintf second", into: editor)
        paste("-edited", into: editor)
        controller.open(stale)
        panel.onOpen?()
        panel.onOpen?()
        try await waitUntil { !controller.isVisible && !controller.viewModel.isSendingCommand }
        #expect(await delivered.commands == ["printf first; printf second-edited"])
    }

    @Test func selectionReplacementPreservesSurroundingTextAndCaret() async throws {
        _ = NSApplication.shared
        let controller = QuickSearchWindowController(onShowFullSearch: { _ in })
        defer { controller.close() }
        controller.show()
        let editor = try #require(controller.panel?.firstResponder as? NSTextView)
        let initial = "g printf '中文🍎' && OLD && pwd"
        paste(initial, into: editor)
        // Like two user pastes, finish the first event's undo group before
        // replacing the selection in the next event.
        let undo = try #require(editor.undoManager)
        try await waitUntil { undo.groupingLevel == 0 && undo.canUndo }
        #expect(editor.selectedRange() == NSRange(location: initial.utf16.count, length: 0))
        editor.setSelectedRange((initial as NSString).range(of: "OLD"))
        paste("printf 'one; two'\nprintf '三'", into: editor)
        let left = "g printf '中文🍎' && printf 'one; two'; printf '三'"
        #expect(editor.string == left + " && pwd")
        #expect(editor.selectedRange() == NSRange(location: left.utf16.count, length: 0))
        try await waitUntil { !controller.viewModel.isSearching }
        #expect(controller.viewModel.query == editor.string)
        undo.undo()
        #expect(editor.string == initial)
        #expect(controller.viewModel.query == initial)
        #expect(controller.viewModel.selectedResult?.action == .terminal(String(initial.dropFirst(2))))
        #expect(controller.viewModel.statusMessage != String(format: L("Quick Search Terminal Paste Review"), 2))
        undo.redo()
        #expect(editor.string == left + " && pwd")
        #expect(controller.viewModel.query == editor.string)
        #expect(controller.viewModel.selectedResult?.action == .terminal(String(editor.string.dropFirst(2))))
    }

    @Test func unsupportedPasteDisarmsTheOldResultUntilEdited() async throws {
        _ = NSApplication.shared
        let controller = QuickSearchWindowController(
            onShowFullSearch: { _ in Issue.record("Unexpected full search") },
            sendTerminalCommand: { _ in Issue.record("A rejected paste must not send a previous command") }
        )
        defer { controller.close() }
        controller.show()
        let model = controller.viewModel
        let editor = try #require(controller.panel?.firstResponder as? NSTextView)
        paste("g printf old", into: editor)
        try await waitUntil { model.selectedResult != nil }
        // A Return already queued on the main actor must also be invalidated.
        controller.panel?.onOpen?()
        editor.selectAll(nil)
        paste("g printf 'unfinished\ntext'", into: editor)
        #expect(editor.string == "g printf old")
        #expect(model.selectedResult == nil)
        #expect(!model.resultsAreCurrent)
        #expect(model.statusMessage == L("Quick Search Terminal Paste Unsupported"))
        controller.panel?.onOpen?()
        controller.panel?.onOpenNumber?(0)
        controller.panel?.onFullSearch?()
        await Task.yield()
        #expect(controller.isVisible)
        editor.selectAll(nil)
        paste("g printf corrected\n", into: editor)
        try await waitUntil { !model.isSearching }
        #expect(model.selectedResult?.action == .terminal("printf corrected"))
        #expect(model.statusMessage == nil)
    }

    @Test func ordinarySearchStillLetsAppKitFlattenPastedText() throws {
        _ = NSApplication.shared
        let controller = QuickSearchWindowController(onShowFullSearch: { _ in })
        defer { controller.close() }
        controller.show()
        let editor = try #require(controller.panel?.firstResponder as? NSTextView)
        paste("find project\nnotes", into: editor)
        #expect(editor.string == "find project notes")
        #expect(controller.viewModel.commandMode == .find)
        editor.selectAll(nil)
        paste("g\nprintf unintentional", into: editor)
        #expect(controller.viewModel.commandMode != .terminal)
        #expect(controller.viewModel.selectedResult == nil)
    }

    @Test func handlesCustomPrefixesAndExistingSeparators() {
        let empty = NSRange(location: 0, length: 0)
        let script = "X printf 'a|b'\r\nprintf c &&\nprintf d ||\nprintf e |\ncat;\nwhoami"
        #expect(QuickTerminalPaste.plan(current: "", range: empty, replacement: script, prefix: "x")
                == .replace("X printf 'a|b'; printf c && printf d || printf e | cat; whoami", lines: 6))
        #expect(QuickTerminalPaste.plan(current: "", range: empty, replacement: script, prefix: "g") == .ordinary)
        #expect(QuickTerminalPaste.plan(current: "x printf ok", range: NSRange(location: 11, length: 0),
                                        replacement: "\npwd", prefix: "x") == .replace("; pwd", lines: 2))
    }

    @Test func rejectsUnsafeBoundariesAndOversizeListsWithoutChangingBridgeValidation() {
        let tooLong = String(repeating: "x", count: TerminalCommand.maxUTF8Count - 2) + "\ny"
        for body in ["printf 'a\nb'", "printf \"a\nb\"", "printf value \\\nnext", "cat <<EOF\ntext\nEOF",
                     "pwd # note\nwhoami", "pwd\ncat <<EOF", "pwd\nprintf 'unfinished", "pwd\nwhoami &&",
                     "a\u{2028}b", "a\u{2029}b", "a\u{85}b", "a\0b\nc", tooLong] {
            #expect(QuickTerminalPaste.plan(current: "g ", range: NSRange(location: 2, length: 0),
                                            replacement: body, prefix: "g") == .unsupported)
        }
        #expect(TerminalCommand(input: "printf first\nprintf second") == nil)
    }

    private func paste(_ value: String, into editor: NSTextView) {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString(value, forType: .string)
        _ = editor.readSelection(from: board, type: .string)
    }

    private func waitUntil(_ predicate: () -> Bool) async throws {
        for _ in 0..<200 {
            if predicate() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        throw CocoaError(.coderInvalidValue)
    }
}

private actor PasteDelivery {
    private(set) var commands: [String] = []
    func record(_ text: String) { commands.append(text) }
}
