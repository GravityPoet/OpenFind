import AppKit
import Carbon
import Testing
@testable import OpenFind

@MainActor
@Suite("Quick Search Interaction", .serialized)
struct QuickSearchTests {
    @Test func appResultsArriveBeforeFilesAndKeepKeyboardSelection() async throws {
        let app = application("OpenFind")
        let file = fileResult("OpenFind Notes.txt")
        let model = QuickSearchViewModel(
            searchApplications: { _ in [app] },
            searchSettings: { _ in [] },
            searchFiles: { _ in
                try? await Task.sleep(for: .milliseconds(150))
                return QuickSearchFileResponse(results: [file])
            }
        )
        defer { model.cancel() }
        model.query = "OpenFind"
        try await waitUntil { !model.results.isEmpty }
        #expect(model.results.first?.isApplication == true)
        #expect(model.isSearching)
        try await waitUntil { !model.isSearching }
        #expect(model.results.map(\.name) == ["OpenFind", "OpenFind Notes.txt"])
        #expect(model.selectedResult?.name == "OpenFind")
        model.moveSelection(by: 1)
        #expect(model.selectedResult?.name == "OpenFind Notes.txt")
    }

    @Test func changingQueryRejectsOldAsyncResultsAndStaleReturnTargets() async throws {
        let model = QuickSearchViewModel(
            searchApplications: { _ in [] },
            searchSettings: { _ in [] },
            searchFiles: { query in
                try? await Task.sleep(for: .milliseconds(query == "old" ? 200 : 10))
                return QuickSearchFileResponse(results: [fileResult(query)])
            }
        )
        defer { model.cancel() }
        model.query = "old"
        try await Task.sleep(for: .milliseconds(60))
        model.query = "new"
        #expect(model.selectedResult == nil)
        try await waitUntil { !model.isSearching }
        #expect(model.results.map(\.name) == ["new"])
        model.query = ""
        #expect(model.results.isEmpty)
        #expect(model.presentationHeight == 118)
    }

    @Test func digitShortcutsUseCharactersAndRespectIMEComposition() throws {
        let panel = QuickSearchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                     backing: .buffered, defer: false)
        var opened: [Int] = []
        var reveals = 0
        var fullSearches = 0
        panel.onOpenNumber = { opened.append($0) }
        panel.onReveal = { reveals += 1 }
        panel.onFullSearch = { fullSearches += 1 }
        let codes = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
                     kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9]
        for (index, code) in codes.enumerated() {
            #expect(panel.handleCommand(key(code, flags: .command, text: String(index + 1))))
        }
        #expect(opened == Array(0...8))
        #expect(!panel.handleCommand(key(kVK_ANSI_Equal, flags: .command, text: "=")))
        #expect(!panel.handleCommand(key(kVK_ANSI_0, flags: .command, text: "0")))
        #expect(panel.handleCommand(key(kVK_Return, flags: .command)))
        #expect(panel.handleCommand(key(kVK_Return, flags: .option)))
        #expect(reveals == 1 && fullSearches == 1)
        let editor = NSTextView()
        panel.contentView = editor
        panel.makeFirstResponder(editor)
        editor.setMarkedText("wei", selectedRange: NSRange(location: 3, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(!panel.handleCommand(key(kVK_Return)))
        #expect(!panel.handleCommand(key(kVK_DownArrow)))
        editor.unmarkText()
        panel.close()
    }

    @Test func typingKeepsRowsAndHeightButCannotOpenAnOldQuery() async throws {
        let model = QuickSearchViewModel(
            searchApplications: { query in
                if query == "new" { try? await Task.sleep(for: .milliseconds(120)) }
                return (0..<12).map { application("\(query)-\($0)") }
            }, searchSettings: { _ in [] }
        )
        defer { model.cancel() }
        model.query = "old"
        try await waitUntil { !model.isSearching }
        #expect(model.results.count == 12)
        model.selectResult(at: 11)
        #expect(model.selectedResult?.name == "old-11")
        let height = model.presentationHeight
        model.query = "new"
        #expect(model.results.count == 12)
        #expect(model.presentationHeight == height)
        #expect(model.selectedResult == nil)
        try await waitUntil { !model.isSearching }
        #expect(model.results.first?.name == "new-0")
        model.moveSelection(by: -1)
        #expect(model.selectedResult?.name == "new-11")
    }

    @Test func loadingMorePreservesSelectionAndSettingsHaveTheirOwnDestination() async throws {
        let settings = ApplicationSearchResult(
            url: URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!,
            name: "Keyboard", bundleIdentifier: "com.apple.Keyboard-Settings.extension"
        )
        let model = QuickSearchViewModel(
            searchApplications: { _ in [] }, searchSettings: { _ in [settings] },
            searchFilesWithLimit: { _, limit in
                .init(results: (0..<min(limit, 65)).map { fileResult("file-\($0)") }, hasMore: limit < 65)
            }
        )
        defer { model.cancel() }
        model.query = "file"
        try await waitUntil { !model.isSearching }
        #expect(model.results.count == 51)
        #expect(model.results.first?.isSystemSetting == true)
        model.selectResult(at: 50)
        let selected = model.selectedResult?.id
        model.moveSelection(by: 1)
        try await waitUntil { !model.isSearching }
        #expect(model.results.count == 66)
        #expect(!model.hasMoreFiles)
        #expect(model.selectedResult?.id == selected)
    }

    @Test func showFocusesTheInputOnFirstAndRepeatedPresentation() async throws {
        let model = QuickSearchViewModel(
            searchApplications: { _ in [
                ApplicationSearchResult(
                    url: URL(fileURLWithPath: "/Applications/fixture.app"),
                    name: "fixture", bundleIdentifier: "test.fixture"
                )
            ] },
            searchSettings: { _ in [] }
        )
        var transferred: String?
        let controller = QuickSearchWindowController(viewModel: model, onShowFullSearch: { transferred = $0 })
        defer { controller.close() }
        controller.show()
        try await Task.sleep(for: .milliseconds(50))
        let panel = try #require(controller.panel)
        let editor = try #require(panel.firstResponder as? NSTextView)
        #expect(editor.isFieldEditor)
        #expect(panel.frame.height <= 160)
        model.query = "fixture"
        try await waitUntil { !model.isSearching }
        #expect(model.selectedResult?.name == "fixture")
        controller.close()
        #expect(model.results.isEmpty)
        #expect(!model.resultsAreCurrent)
        #expect(model.selectedResult == nil)
        controller.show()
        try await Task.sleep(for: .milliseconds(50))
        #expect(model.query.isEmpty)
        #expect(controller.panel === panel)
        #expect(panel.firstResponder is NSTextView)
        model.query = "fixture"
        panel.onFullSearch?()
        #expect(transferred == "fixture")
        #expect(!controller.isVisible)
    }

    @Test func releasingRowsRejectsPendingFileResults() async throws {
        let pending = DeferredQuickSearchFiles()
        let fixture = application("fixture")
        let model = QuickSearchViewModel(
            searchApplications: { _ in [fixture] },
            searchSettings: { _ in [] },
            searchFiles: { _ in await pending.response() }
        )
        model.query = "fixture"
        try await waitUntil { !model.results.isEmpty }
        for _ in 0..<100 {
            if await pending.hasStarted { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(await pending.hasStarted)
        model.releaseTransientResults()
        await pending.finish(with: fileResult("late.txt"))
        for _ in 0..<10 { await Task.yield() }
        #expect(model.results.isEmpty)
        #expect(!model.resultsAreCurrent)
        #expect(!model.isSearching)
    }

    @Test func newSourcesPublishIndependentlyAndModeChangesRejectTheirOldResults() async throws {
        let slow = DeferredQuickSearchFiles()
        let bookmark = QuickSearchItem(url: URL(string: "https://example.com/docs")!, name: "Docs", location: "Safari", kind: .bookmark)
        let model = QuickSearchViewModel(searchApplications: { _ in [] }, searchSettings: { _ in [] },
            searchFiles: { _ in await slow.response() }, searchSource: { command, _, _ in
                command.mode == .combined ? .init(items: [bookmark]) : .init()
            })
        defer { model.cancel() }
        model.query = "docs"
        try await waitUntil { model.selectedResult == bookmark }
        #expect(model.isSearching)
        model.query = "calc 2+3"
        #expect(model.selectedResult == nil)
        try await waitUntil { !model.isSearching }
        #expect(model.selectedResult?.action == .copyText("5"))
        await slow.finish(with: fileResult("old.txt"))
        try await Task.sleep(for: .milliseconds(30))
        #expect(model.selectedResult?.action == .copyText("5"))
    }

    @Test func explicitFindIsFileOnlyAndPreservesRevealAction() async throws {
        let app = application("Fixture")
        let model = QuickSearchViewModel(searchApplications: { _ in [app] },
            searchSettings: { _ in Issue.record("find must not search settings"); return [] },
            searchFiles: { query in
                #expect(query == "report")
                return .init(results: [fileResult("report.txt")])
            }, searchSource: { _, _, _ in Issue.record("find must not search personal sources"); return .init() })
        defer { model.cancel() }
        model.query = "find report"
        try await waitUntil { !model.isSearching }
        #expect(model.results.count == 2)
        #expect(model.results.allSatisfy { $0.action == .reveal })
    }

    @Test func directoryPaginationAndKeyboardNavigationReachEveryPage() async throws {
        let model = QuickSearchViewModel(searchApplications: { _ in [] }, searchSettings: { _ in [] },
            searchSource: { command, limit, _ in
                #expect(command.mode == .path)
                return .page((0..<65).map { .init(url: URL(fileURLWithPath: "/fixtures/Folder-\($0)"),
                    name: "Folder-\($0)", location: "/fixtures", kind: .folder) }, limit: limit)
            })
        defer { model.cancel() }
        let controller = QuickSearchWindowController(viewModel: model, onShowFullSearch: { _ in })
        controller.show()
        defer { controller.close() }
        model.query = "/fixtures/"
        try await waitUntil { !model.isSearching }
        #expect(model.results.count == 50 && model.hasMoreFiles)
        model.selectResult(at: 49)
        model.moveSelection(by: 1)
        try await waitUntil { !model.isSearching }
        #expect(model.results.count == 65 && model.selectedIndex == 49)
        let panel = try #require(controller.panel)
        #expect(panel.handleCommand(key(kVK_Tab)))
        #expect(model.query == "/fixtures/Folder-49/")
        #expect(panel.handleCommand(key(kVK_Tab, flags: .shift)))
        #expect(model.query == "/fixtures/")
    }

    @Test func spaceInvokesQuickLookCallback() {
        let panel = QuickSearchPanel(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        var count = 0
        panel.onQuickLook = { _ in count += 1; return true }
        #expect(panel.handleCommand(key(kVK_Space)))
        #expect(count == 1)
    }

    @Test func quickLookPreservesTypedSpacesAndRejectsStaleAndNonFileRows() async throws {
        let file = fileResult("Sample.txt")
        let model = QuickSearchViewModel(searchApplications: { _ in [] }, searchSettings: { _ in [] },
            searchFiles: { _ in .init(results: [file]) }, searchSource: { _, _, _ in .init() })
        var previewed: [URL] = []
        var previewVisible = false
        let controller = QuickSearchWindowController(viewModel: model, onShowFullSearch: { _ in },
            onQuickLook: { urls in previewed = urls; previewVisible = true }, isQuickLookVisible: { previewVisible })
        controller.show()
        defer { controller.close() }
        let panel = try #require(controller.panel)
        model.query = "Sample"
        try await waitUntil { !model.isSearching }
        #expect(!panel.handleCommand(key(kVK_Space, text: " ")))
        #expect(previewed.isEmpty)
        #expect(panel.handleCommand(key(kVK_ANSI_Y, flags: .command, text: "y")))
        #expect(previewed == [file.url])
        controller.windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification, object: panel))
        #expect(controller.isVisible)
        previewed = []
        model.moveSelection(by: 1)
        #expect(panel.handleCommand(key(kVK_Space, text: " ")))
        #expect(previewed == [file.url])
        model.query = "Sample Notes"
        #expect(!panel.handleCommand(key(kVK_Space, text: " ")))
        #expect(!panel.handleCommand(key(kVK_ANSI_Y, flags: .command, text: "y")))
        try await waitUntil { !model.isSearching }
        #expect(!panel.handleCommand(key(kVK_Space, text: " ")))
        #expect(!controller.preview(.init(url: URL(string: "https://example.com")!, name: "Web", location: "", kind: .web)))
        let editor = try #require(panel.firstResponder as? NSTextView)
        editor.setMarkedText("sample", selectedRange: NSRange(location: 6, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(!panel.handleCommand(key(kVK_ANSI_Y, flags: .command, text: "y")))
        editor.unmarkText()
        previewVisible = false
        controller.windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification, object: panel))
        #expect(!controller.isVisible)
    }

    @Test func contactCardAndPerAppRecentsAreReachableWithoutOpeningExternalApps() async throws {
        let contact = QuickContact(identifier: "fixture:ABPerson", name: "Test Contact", emails: ["test@example.com"], phones: [], aliases: [])
        let app = application("Fixture")
        let model = QuickSearchViewModel(searchApplications: { _ in [app] }, searchSettings: { _ in [] },
            searchSource: { command, _, selectedApp in
                if command.mode == .contacts { return ContactSearchIndex.search("", contacts: [contact], limit: 50) }
                if command.mode == .recent, let selectedApp {
                    return .init(items: [.init(url: URL(fileURLWithPath: "/fixtures/Recent.txt"), name: "Recent.txt",
                                             location: "Fixture", action: .openWithApplication(selectedApp.url))])
                }
                return .init()
            })
        let controller = QuickSearchWindowController(viewModel: model, onShowFullSearch: { _ in })
        controller.show()
        defer { controller.close() }
        model.query = "contacts "
        try await waitUntil { !model.isSearching }
        controller.open(try #require(model.selectedResult))
        try await waitUntil { model.contactDetail != nil }
        #expect(model.selectedResult == nil)
        #expect(model.navigateBack())
        #expect(model.contactDetail == nil && model.selectedResult != nil)
        model.showRecentDocuments(for: app)
        try await waitUntil { !model.isSearching }
        #expect(model.recentApplication == app)
        #expect(model.selectedResult?.action == .openWithApplication(app.url))
        #expect(model.navigateBack())
        #expect(model.recentApplication == nil)
    }

    @Test func fullSearchActionTransfersContentAndNoMatchFallbackRequiresActivation() async throws {
        let model = QuickSearchViewModel(searchApplications: { _ in [] }, searchSettings: { _ in [] },
            searchSource: { _, _, _ in .init() })
        var transferred: String?
        let controller = QuickSearchWindowController(viewModel: model, onShowFullSearch: { transferred = $0 })
        controller.show()
        defer { controller.close() }
        model.query = "in annual budget"
        try await waitUntil { !model.isSearching }
        #expect(transferred == nil)
        controller.open(try #require(model.selectedResult))
        try await waitUntil { transferred != nil }
        #expect(transferred == "content:\"annual budget\"")
        controller.show()
        model.query = "nothing-matches"
        try await waitUntil { !model.isSearching }
        #expect(model.results.count == 4 && model.results.allSatisfy { $0.kind == .web })
    }

    @Test func negativeSelectionOffsetAndControlNavigationStaySafe() async throws {
        let model = QuickSearchViewModel(
            searchApplications: { _ in [application("Alpha"), application("Beta"), application("Gamma")] },
            searchSettings: { _ in [] },
            searchSource: { _, _, _ in .init() }
        )
        defer { model.cancel() }
        model.query = "a"
        try await waitUntil { !model.isSearching }
        #expect(model.results.count == 3)
        model.moveSelection(by: -10)
        #expect(model.selectedIndex == 2)
        #expect(model.selectedResult?.name == "Gamma")

        let panel = QuickSearchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                     backing: .buffered, defer: false)
        var deltas: [Int] = []
        panel.onMoveSelection = { deltas.append($0) }
        #expect(panel.handleCommand(key(kVK_ANSI_N, flags: .control, text: "n")))
        #expect(panel.handleCommand(key(kVK_ANSI_P, flags: .control, text: "p")))
        #expect(deltas == [1, -1])
        panel.close()
    }

    @Test func fullSearchTransferHandlesSpecialCharactersSafely() async throws {
        let model = QuickSearchViewModel(searchApplications: { _ in [] }, searchSettings: { _ in [] },
            searchSource: { _, _, _ in .init() })
        defer { model.cancel() }
        model.query = "in 50% #draft [v2]"
        try await waitUntil { !model.isSearching }
        let item = try #require(model.selectedResult)
        #expect(item.action == .fullSearch("content:\"50% #draft [v2]\""))
    }

    private func key(_ code: Int, flags: NSEvent.ModifierFlags = [], text: String = "\r") -> NSEvent {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                        windowNumber: 0, context: nil, characters: text,
                        charactersIgnoringModifiers: text, isARepeat: false, keyCode: UInt16(code))!
    }

    private nonisolated func application(_ name: String) -> ApplicationSearchResult {
        .init(url: URL(fileURLWithPath: "/Applications/\(name).app"),
              name: name, bundleIdentifier: "test.\(name)")
    }

    private nonisolated func fileResult(_ name: String) -> SearchResult {
        .init(name: name, path: "/fixtures/\(name)", isDirectory: false, size: 1,
              modified: .distantPast, created: .distantPast, matchedContent: false, contentPreview: nil)
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<100 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(condition())
    }
}

private actor DeferredQuickSearchFiles {
    private var continuation: CheckedContinuation<QuickSearchFileResponse, Never>?
    var hasStarted: Bool { continuation != nil }

    func response() async -> QuickSearchFileResponse {
        await withCheckedContinuation { continuation = $0 }
    }

    func finish(with result: SearchResult) {
        continuation?.resume(returning: .init(results: [result]))
        continuation = nil
    }
}
