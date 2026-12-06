import AppKit
import OpenFindBrowser
import SwiftUI

@MainActor
final class FileBrowserController: NSObject, NSWindowDelegate {
    static let shared = FileBrowserController()
    private static let frameAutosaveName = NSWindow.FrameAutosaveName("OpenFind.browser")
    private var window: NSWindow?
    private var handle: BrowserHandle?

    var isVisible: Bool { window?.isVisible == true }
    func hide() { window?.orderOut(nil) }

    func show(location: URL? = nil, selected: [URL] = []) {
        AppDelegate.shared?.prepareForFileBrowserPresentation()
        BrowserSearchProvider.configure { request in
            try await BrowserSearchAdapter.search(request)
        }
        BrowserTerminalProvider.configure { directory in
            let target = await MainActor.run { TerminalCommandTarget.load() }
            let path = directory.standardizedFileURL.path
            let quoted = "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
            let rawCommand = target == .systemDefault
                ? "cd -- \(quoted) && exec \"${SHELL:-/bin/zsh}\" -l"
                : "cd -- \(quoted)"
            guard let command = TerminalCommand(input: rawCommand) else {
                throw BrowserTerminalDeliveryError(message: TerminalCommandError.invalidCommand.userMessage)
            }
            do {
                try await TerminalCommandRunner(target: target).send(command)
            } catch let error as TerminalCommandError {
                throw BrowserTerminalDeliveryError(message: error.userMessage)
            }
        }
        if let window {
            if let location {
                handle?.open(location: location, selection: selected)
            }
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
        } else {
            let handle = BrowserHandle()
            self.handle = handle
            let host = NSHostingController(
                rootView: BrowserRoot(location: location, selection: selected, handle: handle)
                    .openFindInterfaceSizing()
            )
            let window = NSWindow(contentViewController: host)
            window.title = "OpenFind · " + L("File Browser")
            window.identifier = NSUserInterfaceItemIdentifier("OpenFind.browser")
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.minSize = NSSize(width: 850, height: 470)
            window.setContentSize(NSSize(width: 1050, height: 680))
            let restored = window.setFrameUsingName(Self.frameAutosaveName)
            window.setFrameAutosaveName(Self.frameAutosaveName)
            if restored {
                clampToVisibleScreen(window)
            } else {
                window.center()
            }
            window.isReleasedWhenClosed = false
            window.delegate = self
            self.window = window
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowDidMove(_ notification: Notification) {
        (notification.object as? NSWindow)?.saveFrame(usingName: Self.frameAutosaveName)
    }

    func windowDidResize(_ notification: Notification) {
        (notification.object as? NSWindow)?.saveFrame(usingName: Self.frameAutosaveName)
    }

    func windowWillClose(_ notification: Notification) {
        (notification.object as? NSWindow)?.saveFrame(usingName: Self.frameAutosaveName)
        window = nil
        handle = nil
        AppDelegate.shared?.fileBrowserDidClose()
    }

    private func clampToVisibleScreen(_ window: NSWindow) {
        let visibleFrame = NSScreen.screens.first(where: { $0.visibleFrame.intersects(window.frame) })?.visibleFrame
            ?? NSScreen.main?.visibleFrame
        guard let visibleFrame else {
            window.center()
            return
        }
        var frame = window.frame
        frame.size.width = min(max(frame.size.width, min(window.minSize.width, visibleFrame.width)), visibleFrame.width)
        frame.size.height = min(max(frame.size.height, min(window.minSize.height, visibleFrame.height)), visibleFrame.height)
        frame.origin.x = min(max(frame.origin.x, visibleFrame.minX), visibleFrame.maxX - frame.size.width)
        frame.origin.y = min(max(frame.origin.y, visibleFrame.minY), visibleFrame.maxY - frame.size.height)
        if frame != window.frame {
            window.setFrame(frame, display: false)
        }
    }
}

private struct BrowserTerminalDeliveryError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
