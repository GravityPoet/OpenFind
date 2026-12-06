import AppKit
import SwiftUI
import Testing
@testable import OpenFind

@Suite("Settings Pane Tests")
struct SettingsPaneTests {
    @Test func resolvesPersistedPaneAndFallsBackToSearch() {
        #expect(SettingsPane.resolve("clipboard") == .clipboard)
        #expect(SettingsPane.resolve("unknown-pane") == .search)
    }

    @MainActor
    @Test func openSettingsPersistsRequestedPane() {
        let key = SettingsPane.persistenceKey
        let defaults = UserDefaults.standard
        let previous = defaults.string(forKey: key)
        defer {
            if let previous {
                defaults.set(previous, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
        FileActions.openSettings(pane: .driveAlive, showSettings: {})
        #expect(defaults.string(forKey: key) == SettingsPane.driveAlive.rawValue)
        FileActions.openSettings(pane: .triggers, showSettings: {})
        #expect(defaults.string(forKey: key) == SettingsPane.triggers.rawValue)
    }

    @MainActor
    @Test func customNavigationRetainsPageDraftsAndHasNoSecondTabBar() async throws {
        var drafts: [SettingsPane: Binding<String>] = [:]
        let content: (SettingsPane) -> AnyView = { pane in
            AnyView(SettingsPageDraftFixture { drafts[pane] = $0 })
        }
        let controller = SettingsPageContainer.Controller(selection: .clipboard, content: content)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 620),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentViewController = controller
        window.orderFront(nil)
        defer { window.close() }
        #expect(controller.tabStyle == .unspecified)
        #expect(controller.tabView.tabViewType == .noTabsNoBorder)
        #expect(window.toolbar == nil)
        let originalPages = controller.children.map(ObjectIdentifier.init)
        for pane in SettingsPane.navigationOrder {
            controller.update(selection: pane, content: content)
            window.contentView?.layoutSubtreeIfNeeded()
            for _ in 0..<20 where drafts[pane] == nil {
                try await Task.sleep(for: .milliseconds(10))
            }
            let draft = try #require(drafts[pane])
            draft.wrappedValue = "Draft for \(pane.rawValue)"
            #expect(controller.tabView.selectedTabViewItem?.identifier as? String == pane.rawValue)
        }
        for pane in SettingsPane.navigationOrder.reversed() {
            controller.update(selection: pane, content: content)
            window.contentView?.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(10))
            #expect(drafts[pane]?.wrappedValue == "Draft for \(pane.rawValue)")
        }
        #expect(controller.children.map(ObjectIdentifier.init) == originalPages)
        #expect(SettingsPane.navigationOrder == [
            .search, .clipboard, .keepAwake, .triggers, .driveAlive, .keyboardCleaning,
        ])
    }

    @Test func settingsSearchIndexRoutesBilingualKeywordsToExpectedPanes() {
        #expect(SettingsSearchIndex.matches(for: "ghostty").first?.pane == .search)
        #expect(SettingsSearchIndex.matches(for: "终端").first?.pane == .search)
        #expect(SettingsSearchIndex.matches(for: "ocr").first?.pane == .clipboard)
        #expect(SettingsSearchIndex.matches(for: "剪贴板").first?.pane == .clipboard)
        #expect(SettingsSearchIndex.matches(for: "clamshell").first?.pane == .keepAwake)
        #expect(SettingsSearchIndex.matches(for: "合盖").first?.pane == .keepAwake)
        #expect(SettingsSearchIndex.matches(for: "wifi").first?.pane == .triggers)
        #expect(SettingsSearchIndex.matches(for: "触发器").first?.pane == .triggers)
        #expect(SettingsSearchIndex.matches(for: "heartbeat").first?.pane == .driveAlive)
        #expect(SettingsSearchIndex.matches(for: "外接硬盘").first?.pane == .driveAlive)
        #expect(SettingsSearchIndex.matches(for: "wipe").first?.pane == .keyboardCleaning)
        #expect(SettingsSearchIndex.matches(for: "键盘清洁").first?.pane == .keyboardCleaning)
        #expect(SettingsSearchIndex.matches(for: "   ").isEmpty)
        #expect(SettingsSearchIndex.matches(for: "zzzz-no-such-setting").isEmpty)
    }
}

private struct SettingsPageDraftFixture: View {
    @State private var draft = ""
    let capture: (Binding<String>) -> Void

    var body: some View {
        TextField("Draft", text: $draft)
            .onAppear { capture($draft) }
    }
}
