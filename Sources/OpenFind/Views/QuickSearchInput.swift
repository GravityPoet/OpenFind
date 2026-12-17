import AppKit
import SwiftUI

/// The AppKit field gives a nonactivating palette an explicit first responder
/// before the first keystroke, including when a cached panel is shown again.
struct QuickSearchInput: NSViewRepresentable {
    @Binding var text: String
    let scale: CGFloat
    let onReady: (NSTextField) -> Void
    let onTerminalPaste: (QuickTerminalPaste) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        let cell = QuickSearchCell(textCell: "")
        cell.editor.onTerminalPaste = onTerminalPaste
        field.cell = cell
        field.isEditable = true
        field.isSelectable = true
        field.cell?.usesSingleLineMode = true
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.placeholderString = L("Quick Search Placeholder")
        field.setAccessibilityLabel(L("Quick Search"))
        field.identifier = NSUserInterfaceItemIdentifier("OpenFind.quickSearch.query")
        field.delegate = context.coordinator
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        onReady(field)
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.text = $text
        (field.cell as? QuickSearchCell)?.editor.onTerminalPaste = onTerminalPaste
        field.isEditable = context.environment.isEnabled
        field.font = .systemFont(ofSize: 24 * scale, weight: .regular)
        if field.stringValue != text, !((field.currentEditor() as? NSTextView)?.hasMarkedText() ?? false) {
            field.stringValue = text
            if let editor = field.currentEditor() as? NSTextView {
                editor.setSelectedRange(NSRange(location: text.utf16.count, length: 0))
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var text: Binding<String>
        private weak var field: NSTextField?
        init(text: Binding<String>) { self.text = text }

        func controlTextDidBeginEditing(_ notification: Notification) {
            guard let field = notification.object as? NSTextField,
                  let undo = field.currentEditor()?.undoManager else { return }
            self.field = field
            for name in [Notification.Name.NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange] {
                NotificationCenter.default.addObserver(self, selector: #selector(historyChanged), name: name, object: undo)
            }
        }

        func controlTextDidEndEditing(_ notification: Notification) {
            NotificationCenter.default.removeObserver(self)
            field = nil
        }

        // AppKit can undo an edit without sending controlTextDidChange. Never
        // leave a command armed that no longer matches the live editor.
        @objc private func historyChanged(_ notification: Notification) {
            guard let editor = field?.currentEditor() as? NSTextView, !editor.hasMarkedText(),
                  editor.string != text.wrappedValue else { return }
            text.wrappedValue = editor.string
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            text.wrappedValue = field.currentEditor()?.string ?? field.stringValue
        }
    }
}

private final class QuickSearchCell: NSTextFieldCell {
    let editor = QuickSearchEditor(frame: .zero)

    override func fieldEditor(for controlView: NSView) -> NSTextView? {
        editor.isFieldEditor = true
        return editor
    }
}

/// A single-line cell converts newlines to spaces before controlTextDidChange.
/// Handle the original edit here, including Paste and Match Style and drops.
private final class QuickSearchEditor: NSTextView {
    var onTerminalPaste: ((QuickTerminalPaste) -> Void)?

    override func shouldChangeText(in range: NSRange, replacementString text: String?) -> Bool {
        guard let text, text.contains(where: \.isNewline), !hasMarkedText() else {
            return super.shouldChangeText(in: range, replacementString: text)
        }
        let plan = QuickTerminalPaste.plan(current: string, range: range, replacement: text)
        switch plan {
        case .ordinary:
            return super.shouldChangeText(in: range, replacementString: text)
        case .unsupported:
            onTerminalPaste?(plan)
        case .replace(let insertion, _):
            insertText(insertion, replacementRange: range)
            onTerminalPaste?(plan)
        }
        return false
    }
}
