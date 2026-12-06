import AppKit
import Carbon
import Foundation
import SwiftUI
import Testing
@testable import OpenFind

@MainActor
@Suite("Alfred-Inspired Clipboard Workflow Tests", .serialized)
struct ClipboardAlfredWorkflowTests {
    @Test func savingForReuseIsIdempotentAndKeepsTheSelectedEntry() throws {
        let context = try makeContext()
        try ingest(["newer", "older"], into: context.store)
        let older = try #require(context.store.entries.first { $0.previewText == "older" })
        context.store.select(older)

        #expect(context.store.saveForReuse(older))
        let saved = try #require(context.store.entries.first { $0.id == older.id })
        let assignedKey = try #require(saved.pinKey)
        #expect(saved.isPinned)
        #expect(context.store.selectedEntry?.id == older.id)

        #expect(context.store.saveForReuse(saved))
        let savedAgain = try #require(context.store.entries.first { $0.id == older.id })
        #expect(savedAgain.pinKey == assignedKey)
        #expect(savedAgain.isPinned)
    }

    @Test func recentClearPreservesSavedAndOlderEntries() throws {
        let context = try makeContext()
        let now = Date(timeIntervalSince1970: 10_000)
        #expect(context.store.ingest(
            representations: ["public.utf8-plain-text": Data("old".utf8)],
            previewText: "old",
            kind: .text,
            createdAt: now.addingTimeInterval(-16 * 60)
        ))
        #expect(context.store.ingest(
            representations: ["public.utf8-plain-text": Data("recent".utf8)],
            previewText: "recent",
            kind: .text,
            createdAt: now.addingTimeInterval(-4 * 60)
        ))
        #expect(context.store.ingest(
            representations: ["public.utf8-plain-text": Data("saved".utf8)],
            previewText: "saved",
            kind: .text,
            createdAt: now.addingTimeInterval(-60)
        ))
        let saved = try #require(context.store.entries.first { $0.previewText == "saved" })
        #expect(context.store.saveForReuse(saved))

        context.store.clearRecent(minutes: 5, referenceDate: now)

        #expect(Set(context.store.entries.map(\.previewText)) == ["old", "saved"])
        #expect(context.store.entries.first { $0.previewText == "saved" }?.isPinned == true)
    }

    @Test func mergeCopiesPlainTextInExplicitSelectionOrder() throws {
        let context = try makeContext()
        try ingest(["first", "second", "third"], into: context.store)
        let byTitle = Dictionary(uniqueKeysWithValues: context.store.entries.map {
            ($0.previewText, $0)
        })
        let ordered = [
            try #require(byTitle["second"]),
            try #require(byTitle["first"]),
            try #require(byTitle["third"]),
        ]

        #expect(context.store.canMergePlainText(ordered))
        try context.store.copyMergedPlainText(ordered)

        #expect(context.pasteboard.string(forType: .string) == "second\nfirst\nthird")
    }

    @Test func actionContextIsTypeAwareForSingleAndMultipleItems() {
        let text = entry("text", kind: .text)
        let single = ClipboardPanelActionContext(
            entry: text,
            selectedEntries: [text],
            canCopyPlainText: true,
            canMergePlainText: false,
            hasOpenableURL: false,
            hasFiles: false
        )
        #expect(single.itemActions == [
            .paste, .pastePlainText, .copy, .copyPlainText, .quickLookFiles,
            .editNote, .saveForReuse, .delete,
        ])

        var savedURL = entry("https://openfind.example", kind: .url)
        savedURL.isPinned = true
        let link = ClipboardPanelActionContext(
            entry: savedURL,
            selectedEntries: [savedURL],
            canCopyPlainText: true,
            canMergePlainText: false,
            hasOpenableURL: true,
            hasFiles: false
        )
        #expect(link.itemActions.contains(.openURL))
        #expect(link.itemActions.contains(.removeFromSaved))
        #expect(!link.itemActions.contains(.saveForReuse))

        let file = entry("file", kind: .file)
        let fileContext = ClipboardPanelActionContext(
            entry: file,
            selectedEntries: [file],
            canCopyPlainText: false,
            canMergePlainText: false,
            hasOpenableURL: false,
            hasFiles: true
        )
        #expect(fileContext.itemActions == [
            .paste,
            .copy,
            .openFiles,
            .revealFiles,
            .quickLookFiles,
            .editNote,
            .saveForReuse,
            .delete,
        ])

        let second = entry("second", kind: .text)
        let multiple = ClipboardPanelActionContext(
            entry: text,
            selectedEntries: [second, text],
            canCopyPlainText: true,
            canMergePlainText: true,
            hasOpenableURL: false,
            hasFiles: false
        )
        #expect(multiple.itemActions == [
            .pasteSelection,
            .pasteSelectionPlainText,
            .mergeSelectionPlainText,
            .delete,
        ])

        let mixedSelection = ClipboardPanelActionContext(
            entry: text,
            selectedEntries: [file, text],
            canCopyPlainText: true,
            canMergePlainText: false,
            hasOpenableURL: false,
            hasFiles: false
        )
        #expect(mixedSelection.itemActions == [.pasteSelection, .delete])
    }

    @Test func shortcutActivationHidesMainAndSettingsWindows() throws {
        let context = try makeContext()
        var activationCount = 0
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            applicationActivator: { activationCount += 1 }
        )
        let mainWindow = testWindow(identifier: "OpenFind.main")
        let settingsWindow = testWindow(identifier: "OpenFind.settings")
        let companionWindow = testWindow(identifier: nil)
        mainWindow.orderFront(nil)
        settingsWindow.orderFront(nil)
        companionWindow.orderFront(nil)
        defer {
            mainWindow.orderOut(nil)
            settingsWindow.orderOut(nil)
            companionWindow.orderOut(nil)
        }

        #expect(mainWindow.isVisible)
        #expect(settingsWindow.isVisible)
        #expect(companionWindow.isVisible)

        controller.activateForClipboardPanel(hideApplicationWindows: true)

        #expect(!mainWindow.isVisible)
        #expect(!settingsWindow.isVisible)
        #expect(!companionWindow.isVisible)
        #expect(mainWindow.animationBehavior == .none)
        #expect(settingsWindow.animationBehavior == .none)
        #expect(companionWindow.animationBehavior == .none)
        #expect(activationCount == 0)

        let panel = controller.makePanelIfNeeded()
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(panel.animationBehavior == .none)
        #expect(!panel.hidesOnDeactivate)
        #expect(panel.canBecomeKey)
    }

    @Test func preparingClipboardPanelKeepsItsSurfaceOffscreen() throws {
        let context = try makeContext()
        let controller = ClipboardHistoryWindowController(store: context.store)

        controller.prepare()

        let panel = try #require(controller.panel)
        #expect(!panel.isVisible)
        #expect(panel.alphaValue == 0)
        #expect(panel.contentView?.alphaValue == 0)
        #expect(panel.ignoresMouseEvents)
        #expect(!panel.hasShadow)
        #expect(!panel.isKeyWindow)
        #expect(panel.contentView != nil)
        #expect(context.store.isPreviewVisible)
        #expect(context.store.preferences.popupPosition == .center)
        #expect(panel.frame.size == ClipboardHistoryPanelMetrics.expandedDefaultSize)
        #expect(panel.minSize == ClipboardHistoryPanelMetrics.expandedMinimumSize)
    }

    @Test func defaultSplitUsesRequestedFourThirtyByFourTwentyProportion() {
        #expect(ClipboardHistoryPanelMetrics.expandedDefaultSize.width == 850)
        #expect(ClipboardHistoryPanelMetrics.historyMinimumWidth == 320)
        #expect(ClipboardHistoryPanelMetrics.historyIdealWidth == 430)
        #expect(ClipboardHistoryPanelMetrics.previewIdealWidth == 419)
        #expect(
            ClipboardHistoryPanelMetrics.historyIdealWidth
                + 1
                + ClipboardHistoryPanelMetrics.previewIdealWidth
                == ClipboardHistoryPanelMetrics.expandedDefaultSize.width
        )
    }

    @Test func balancedSplitMigrationRebalancesOnlyTheAutomaticDividerPosition() throws {
        let automaticContext = try makeContext()
        automaticContext.store.setPreference(
            \.previewWidth,
            to: Double(ClipboardHistoryPanelGeometryMigration.previousBalancedPreviewWidth)
        )
        automaticContext.store.defaults.set(
            3,
            forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
        )
        let automaticController = ClipboardHistoryWindowController(store: automaticContext.store)
        automaticController.migrateSavedPanelFrameIfNeeded(automaticController.makePanelIfNeeded())
        defer { automaticController.close() }

        #expect(
            automaticContext.store.preferences.previewWidth
                == Double(ClipboardHistoryPanelMetrics.previewIdealWidth)
        )
        #expect(
            automaticContext.store.defaults.integer(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            ) == ClipboardHistoryPanelGeometryMigration.currentVersion
        )

        let customizedContext = try makeContext()
        customizedContext.store.setPreference(\.previewWidth, to: 380)
        customizedContext.store.defaults.set(
            3,
            forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
        )
        let customizedController = ClipboardHistoryWindowController(store: customizedContext.store)
        customizedController.migrateSavedPanelFrameIfNeeded(customizedController.makePanelIfNeeded())
        defer { customizedController.close() }

        #expect(customizedContext.store.preferences.previewWidth == 380)
        #expect(
            customizedContext.store.defaults.integer(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            ) == ClipboardHistoryPanelGeometryMigration.currentVersion
        )
    }

    @Test func backgroundResidenceDoesNotCreateOrRetainAClipboardPanel() throws {
        let context = try makeContext()
        let controller = ClipboardHistoryWindowController(store: context.store)

        controller.prepareForBackgroundResidence()

        #expect(controller.panel == nil)
        #expect(!context.store.isPanelPresented)
    }

    @Test func closedClipboardPanelReleasesItsViewAndReopensWithOneAction() async throws {
        let context = try makeContext()
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            applicationActivator: {},
            applicationDeactivator: {},
            backgroundReleaseDelay: .milliseconds(10)
        )

        controller.present(positionOverride: .center, hideApplicationWindows: true)
        let firstPanel = try #require(controller.panel)
        controller.close()
        try await waitUntil { controller.panel == nil }

        #expect(controller.panel == nil)
        #expect(firstPanel.contentView == nil)

        controller.present(positionOverride: .center, hideApplicationWindows: true)
        let reopenedPanel = try #require(controller.panel)
        #expect(reopenedPanel !== firstPanel)
        #expect(context.store.isPanelPresented)
        #expect(reopenedPanel.isVisible)
        controller.close()
        controller.releaseForBackgroundResidence()
    }

    @Test func recentlyClosedClipboardPanelStaysWarmDuringGracePeriod() async throws {
        let context = try makeContext()
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            applicationActivator: {},
            applicationDeactivator: {},
            backgroundReleaseDelay: .milliseconds(500)
        )

        controller.present(positionOverride: .center, hideApplicationWindows: true)
        let firstPanel = try #require(controller.panel)
        controller.close()

        try await Task.sleep(for: .milliseconds(20))
        #expect(controller.panel === firstPanel)
        #expect(firstPanel.contentView != nil)

        try await waitUntil { controller.panel == nil }
        #expect(controller.panel == nil)
        #expect(firstPanel.contentView == nil)
    }

    @Test func panelGraceOutlivesPayloadHibernate() async throws {
        let context = try makeContext()
        #expect(context.store.ingest(
            representations: ["public.utf8-plain-text": Data("hot clip".utf8)],
            previewText: "hot clip",
            kind: .text
        ))
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            applicationActivator: {},
            applicationDeactivator: {},
            backgroundReleaseDelay: .seconds(1),
            backgroundPayloadHibernateDelay: .milliseconds(40)
        )

        controller.present(positionOverride: .center, hideApplicationWindows: true)
        controller.close()
        try await waitUntil { context.store.isClipboardBackgroundResident }

        #expect(context.store.isClipboardBackgroundResident)
        #expect(context.store.entries.first?.hasResidentPayload == true)
        #expect(controller.panel != nil)

        try await waitUntil { controller.panel == nil }
        #expect(controller.panel == nil)
    }

    @Test func foregroundResumeCancelsPendingBackgroundHibernate() async throws {
        let context = try makeContext()
        #expect(context.store.ingest(
            representations: ["public.utf8-plain-text": Data("foreground hot clip".utf8)],
            previewText: "foreground hot clip",
            kind: .text
        ))
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            applicationActivator: {},
            applicationDeactivator: {},
            backgroundReleaseDelay: .milliseconds(100),
            backgroundPayloadHibernateDelay: .milliseconds(20)
        )

        controller.present(positionOverride: .center, hideApplicationWindows: true)
        controller.close()
        controller.resumeForForegroundResidence()
        try await Task.sleep(for: .milliseconds(150))

        #expect(!context.store.isClipboardBackgroundResident)
        #expect(context.store.entries.first?.hasResidentPayload == true)
        #expect(controller.panel == nil)
    }

    @Test func clipboardShortcutDoesNotRequireApplicationActivation() throws {
        let context = try makeContext()
        var activationCount = 0
        let notificationCenter = NotificationCenter()
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            applicationActivator: { activationCount += 1 },
            applicationDeactivator: {},
            notificationCenter: notificationCenter
        )
        defer {
            controller.close()
            controller.panel?.orderOut(nil)
        }

        controller.handleShortcutInvocation(shortcut: ClipboardController.defaultShortcut)
        let panel = try #require(controller.panel)
        #expect(context.store.isPanelPresented)
        #expect(activationCount == 0)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(!panel.hidesOnDeactivate)
        #expect(panel.isVisible)
        #expect(!panel.ignoresMouseEvents)
        #expect(panel.canBecomeKey)

        notificationCenter.post(
            name: NSApplication.didResignActiveNotification,
            object: NSApp
        )
        #expect(context.store.isPanelPresented)
    }

    @Test func repeatedClipboardShortcutsDoNotTrapThePanel() throws {
        let context = try makeContext()
        var activationCount = 0
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            applicationActivator: { activationCount += 1 },
            applicationDeactivator: {}
        )
        defer {
            controller.close()
            controller.panel?.orderOut(nil)
        }

        controller.handleShortcutInvocation(shortcut: ClipboardController.defaultShortcut)
        #expect(context.store.isPanelPresented)
        #expect(activationCount == 0)

        controller.handleShortcutInvocation(shortcut: ClipboardController.defaultShortcut)

        #expect(context.store.isPanelPresented)
        #expect(activationCount == 0)
        #expect(controller.shortcutCycleState.phase == .cycling)
    }

    @Test func secureInputDoesNotDismissClipboardPanelAfterActivationWait() async throws {
        let context = try makeContext()
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            applicationActivator: {},
            applicationDeactivator: {}
        )
        defer {
            controller.close()
            controller.panel?.orderOut(nil)
        }

        controller.handleShortcutInvocation(shortcut: ClipboardController.defaultShortcut)
        #expect(context.store.isPanelPresented)

        // Secure Input can leave OpenFind inactive. The clipboard panel must
        // remain usable instead of being cleared by an activation timeout.
        try await Task.sleep(for: .milliseconds(800))

        #expect(context.store.isPanelPresented)
        #expect(controller.panel?.isVisible == true)
        #expect(controller.panel?.ignoresMouseEvents == false)
    }

    @Test func presentedClipboardPanelTargetsSearchFieldForKeyboardFocus() async throws {
        let context = try makeContext()
        let controller = ClipboardHistoryWindowController(store: context.store)
        controller.prepareForBackgroundResidence()

        controller.present(positionOverride: .center, hideApplicationWindows: true)
        defer { controller.close() }

        let panel = try #require(controller.panel)
        let searchIsFirstResponder = await waitForSearchFirstResponder(in: panel)
        #expect(searchIsFirstResponder)
    }

    @Test func presentingAfterTemporarySingleColumnStartsWithSplitRootView() throws {
        let context = try makeContext()
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            applicationActivator: {},
            applicationDeactivator: {}
        )
        context.store.isPreviewVisible = false

        controller.present(positionOverride: .center, hideApplicationWindows: true)
        defer { controller.close() }

        let panel = try #require(controller.panel)
        let hostingView = try #require(
            panel.contentView as? NSHostingView<ClipboardHistoryView>
        )
        let expectedSize = try expectedExpandedPanelSize()
        #expect(hostingView.rootView.store.isPreviewVisible)
        #expect(context.store.isPreviewVisible)
        #expect(context.store.preferences.popupPosition == .center)
        #expect(panel.frame.size == expectedSize)
    }

    @Test func presentedSplitUsesTheRequestedFourThirtyByFourTwentyWidths() async throws {
        let context = try makeContext()
        try ingest(["split geometry"], into: context.store)
        let controller = ClipboardHistoryWindowController(store: context.store)

        controller.present(positionOverride: .center, hideApplicationWindows: true)
        defer { controller.close() }

        let panel = try #require(controller.panel)
        try await waitUntil {
            panel.contentView?.layoutSubtreeIfNeeded()
            guard let split = findSplitView(in: panel.contentView), split.subviews.count >= 2 else { return false }
            return abs(split.subviews[0].frame.width - 430) < 1
                && abs(split.subviews[1].frame.width - 419) < 1
                && abs(split.frame.width - 850) < 1
        }
        let splitView = try #require(findSplitView(in: panel.contentView))
        let panes = Array(splitView.subviews.prefix(2))
        #expect(panes.count == 2)
        #expect(abs(panes[0].frame.width - 430) < 1)
        #expect(abs(panes[1].frame.width - 419) < 1)
        #expect(abs(splitView.frame.width - 850) < 1)
    }

    @Test func closingPresentedClipboardPanelReturnsApplicationFocus() throws {
        let context = try makeContext()
        var deactivationCount = 0
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            applicationActivator: {},
            applicationDeactivator: { deactivationCount += 1 }
        )

        controller.present(positionOverride: .center, hideApplicationWindows: true)
        controller.close()

        #expect(!context.store.isPanelPresented)
        #expect(deactivationCount == 1)
    }

    @Test func shortcutRestoresSavedClipboardPanelSizeAndPosition() throws {
        let context = try makeContext()
        let frameName = "OpenFindTests.ClipboardFrame.\(UUID())"
        defer { removeSavedFrame(named: frameName) }
        let expectedFrame = try testPanelFrame(width: 880, height: 580)
        let writer = ClipboardHistoryPanel(
            contentRect: .zero,
            styleMask: [.titled, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        writer.setFrame(expectedFrame, display: false)
        writer.saveFrame(usingName: frameName)
        context.store.setPreference(\.popupPosition, to: .lastPosition)
        context.store.defaults.set(
            ClipboardHistoryPanelGeometryMigration.currentVersion,
            forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
        )
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            frameAutosaveName: frameName
        )

        controller.prepareForBackgroundResidence()
        controller.show()
        defer { controller.close() }

        let panel = try #require(controller.panel)
        #expect(framesMatch(panel.frame, expectedFrame))
    }

    @Test func manualResizeAndMoveBecomeTheNextClipboardPanelFrame() throws {
        let context = try makeContext()
        let frameName = "OpenFindTests.ClipboardFrame.\(UUID())"
        defer { removeSavedFrame(named: frameName) }
        let controller = ClipboardHistoryWindowController(
            store: context.store,
            frameAutosaveName: frameName
        )
        context.store.defaults.set(
            ClipboardHistoryPanelGeometryMigration.currentVersion,
            forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
        )
        #expect(
            context.store.defaults.integer(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            ) == ClipboardHistoryPanelGeometryMigration.currentVersion
        )
        let panel = controller.makePanelIfNeeded()
        let resizedFrame = try testPanelFrame(width: 900, height: 600)

        controller.windowWillStartLiveResize(
            Notification(name: NSWindow.willStartLiveResizeNotification, object: panel)
        )
        panel.setFrame(resizedFrame, display: false)
        controller.windowDidEndLiveResize(
            Notification(name: NSWindow.didEndLiveResizeNotification, object: panel)
        )

        #expect(
            context.store.defaults.integer(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            ) == ClipboardHistoryPanelGeometryMigration.currentVersion
        )

        #expect(context.store.preferences.popupPosition == .lastPosition)

        context.store.setPreference(\.popupPosition, to: .center)
        controller.windowWillMove(
            Notification(name: NSWindow.willMoveNotification, object: panel)
        )
        var movedFrame = panel.frame
        movedFrame.origin.x += 36
        movedFrame.origin.y -= 24
        panel.setFrame(movedFrame, display: false)
        controller.windowDidMove(
            Notification(name: NSWindow.didMoveNotification, object: panel)
        )

        #expect(context.store.preferences.popupPosition == .lastPosition)
        controller.close()
        #expect(
            context.store.defaults.integer(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            ) == ClipboardHistoryPanelGeometryMigration.currentVersion
        )

        let reopenedController = ClipboardHistoryWindowController(
            store: context.store,
            frameAutosaveName: frameName
        )
        reopenedController.prepareForBackgroundResidence()
        reopenedController.show()
        defer { reopenedController.close() }

        let reopenedPanel = try #require(reopenedController.panel)
        #expect(framesMatch(reopenedPanel.frame, movedFrame))
    }

    @Test func legacySavedPanelFrameIsExpandedOnceForSplitPreview() throws {
        let context = try makeContext()
        let frameName = "OpenFindTests.ClipboardLegacyFrame.\(UUID())"
        defer {
            removeSavedFrame(named: frameName)
            context.store.defaults.removeObject(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            )
        }

        let legacyFrame = try testPanelFrame(width: 815, height: 647)
        let writer = ClipboardHistoryPanel(
            contentRect: .zero,
            styleMask: [.titled, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        writer.setFrame(legacyFrame, display: false)
        writer.saveFrame(usingName: frameName)
        context.store.setPreference(\.popupPosition, to: .lastPosition)

        let controller = ClipboardHistoryWindowController(
            store: context.store,
            frameAutosaveName: frameName
        )
        controller.present(positionOverride: nil, hideApplicationWindows: true)
        defer { controller.close() }

        let panel = try #require(controller.panel)
        let expectedSize = try expectedExpandedPanelSize()
        let visibleFrame = try #require(NSScreen.main?.visibleFrame)
        #expect(panel.frame.width >= legacyFrame.width)
        #expect(panel.frame.width == expectedSize.width)
        #expect(panel.frame.height == expectedSize.height)
        #expect(abs(panel.frame.midX - visibleFrame.midX) < 1)
        #expect(abs(panel.frame.midY - visibleFrame.midY) < 1)
        #expect(
            context.store.defaults.integer(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            ) == ClipboardHistoryPanelGeometryMigration.currentVersion
        )
    }

    @Test func previousOverexpandedMigrationFrameIsRepairedAndCenteredOnce() throws {
        let context = try makeContext()
        let frameName = "OpenFindTests.ClipboardOverexpandedFrame.\(UUID())"
        defer {
            removeSavedFrame(named: frameName)
            context.store.defaults.removeObject(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            )
        }

        let visibleFrame = try #require(NSScreen.main?.visibleFrame)
        let oldSize = NSSize(
            width: min(
                ClipboardHistoryPanelGeometryMigration.previousExpandedDefaultSize.width,
                visibleFrame.width
            ),
            height: min(
                ClipboardHistoryPanelGeometryMigration.previousExpandedDefaultSize.height,
                visibleFrame.height
            )
        )
        let oldFrame = NSRect(
            x: visibleFrame.minX + 120,
            y: visibleFrame.maxY - oldSize.height - 40,
            width: oldSize.width,
            height: oldSize.height
        )
        let writer = ClipboardHistoryPanel(
            contentRect: .zero,
            styleMask: [.titled, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        writer.setFrame(oldFrame, display: false)
        writer.saveFrame(usingName: frameName)
        context.store.setPreference(\.popupPosition, to: .lastPosition)
        context.store.defaults.set(
            1,
            forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
        )

        let controller = ClipboardHistoryWindowController(
            store: context.store,
            frameAutosaveName: frameName
        )
        controller.present(positionOverride: nil, hideApplicationWindows: true)
        defer { controller.close() }

        let panel = try #require(controller.panel)
        let expectedSize = try expectedExpandedPanelSize()
        #expect(panel.frame.size == expectedSize)
        #expect(abs(panel.frame.midX - visibleFrame.midX) < 1)
        #expect(abs(panel.frame.midY - visibleFrame.midY) < 1)
        #expect(
            context.store.defaults.integer(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            ) == ClipboardHistoryPanelGeometryMigration.currentVersion
        )
    }

    @Test func previousBalancedMigrationFrameIsResizedAndCenteredOnce() throws {
        let context = try makeContext()
        let frameName = "OpenFindTests.ClipboardBalancedFrame.\(UUID())"
        defer {
            removeSavedFrame(named: frameName)
            context.store.defaults.removeObject(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            )
        }

        let visibleFrame = try #require(NSScreen.main?.visibleFrame)
        let oldSize = NSSize(
            width: min(
                ClipboardHistoryPanelGeometryMigration.previousBalancedDefaultSize.width,
                visibleFrame.width
            ),
            height: min(
                ClipboardHistoryPanelGeometryMigration.previousBalancedDefaultSize.height,
                visibleFrame.height
            )
        )
        let oldFrame = NSRect(
            x: visibleFrame.minX + 96,
            y: visibleFrame.maxY - oldSize.height - 32,
            width: oldSize.width,
            height: oldSize.height
        )
        let writer = ClipboardHistoryPanel(
            contentRect: .zero,
            styleMask: [.titled, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        writer.setFrame(oldFrame, display: false)
        writer.saveFrame(usingName: frameName)
        context.store.setPreference(\.popupPosition, to: .lastPosition)
        context.store.defaults.set(
            2,
            forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
        )

        let controller = ClipboardHistoryWindowController(
            store: context.store,
            frameAutosaveName: frameName
        )
        controller.present(positionOverride: nil, hideApplicationWindows: true)
        defer { controller.close() }

        let panel = try #require(controller.panel)
        let expectedSize = try expectedExpandedPanelSize()
        #expect(panel.frame.size == expectedSize)
        #expect(abs(panel.frame.midX - visibleFrame.midX) < 1)
        #expect(abs(panel.frame.midY - visibleFrame.midY) < 1)
        #expect(
            context.store.defaults.integer(
                forKey: ClipboardHistoryPanelGeometryMigration.defaultsKey
            ) == ClipboardHistoryPanelGeometryMigration.currentVersion
        )
    }

    @Test func commandActionsPrecedeTheIMECompositionGuard() throws {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        let container = NSView(frame: panel.contentView?.bounds ?? .zero)
        let hostView = NSView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
        let markedTextView = AlwaysMarkedTextView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
        container.addSubview(hostView)
        container.addSubview(markedTextView)
        panel.contentView = container
        panel.orderFront(nil)
        defer { panel.orderOut(nil) }
        #expect(panel.makeFirstResponder(markedTextView))
        #expect(markedTextView.hasMarkedText())

        var actionPanelToggleCount = 0
        var saveCount = 0
        var editNoteCount = 0
        func makeHandler(
            isPanelPresented: Bool,
            isNoteEditorPresented: Bool = false
        ) -> ClipboardHistoryKeyMonitor {
            ClipboardHistoryKeyMonitor(
                isPanelPresented: isPanelPresented,
                isSearchPresented: true,
                isActionPanelPresented: false,
                isNoteEditorPresented: isNoteEditorPresented,
                pinShortcut: ClipboardPreferences.defaultPinShortcut,
                deleteShortcut: ClipboardPreferences.defaultDeleteShortcut,
                previewShortcut: ClipboardPreferences.defaultPreviewShortcut,
                onMove: { _ in },
                onSelectBoundary: { _ in },
                onExtend: { _ in },
                onExtendBoundary: { _ in },
                onDefaultAction: {},
                onPaste: { _ in },
                onCopyPlainText: {},
                onTogglePin: {},
                onSaveForReuse: { saveCount += 1 },
                onEditNote: { editNoteCount += 1 },
                onToggleActions: { actionPanelToggleCount += 1 },
                onTogglePreview: {},
                onDelete: {},
                onClear: { _ in },
                onUndo: { false },
                onEscape: {},
                onBeginSearch: { _ in },
                onQuickAction: { _, _ in },
                onPinnedAction: { _, _ in }
            )
        }
        let coordinator = ClipboardHistoryKeyMonitor.Coordinator()
        coordinator.hostView = hostView
        coordinator.handler = makeHandler(isPanelPresented: true)

        let commandK = try #require(keyEvent(keyCode: kVK_ANSI_K, characters: "k"))
        let commandS = try #require(keyEvent(keyCode: kVK_ANSI_S, characters: "s"))
        let commandE = try #require(keyEvent(keyCode: kVK_ANSI_E, characters: "e"))
        #expect(coordinator.handle(commandK) == nil)
        #expect(coordinator.handle(commandS) == nil)
        #expect(coordinator.handle(commandE) == nil)
        #expect(actionPanelToggleCount == 1)
        #expect(saveCount == 1)
        #expect(editNoteCount == 1)

        coordinator.handler = makeHandler(
            isPanelPresented: true,
            isNoteEditorPresented: true
        )
        #expect(coordinator.handle(commandE) === commandE)
        #expect(editNoteCount == 1)

        coordinator.handler = makeHandler(isPanelPresented: false)
        #expect(coordinator.handle(commandK) === commandK)
        #expect(actionPanelToggleCount == 1)
    }

    @Test func inputSourceShortcutPassesThroughWithoutCollapsingPreview() throws {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        let hostView = NSView(frame: panel.contentView?.bounds ?? .zero)
        panel.contentView = hostView
        panel.orderFront(nil)
        defer { panel.orderOut(nil) }

        var previewToggleCount = 0
        let coordinator = ClipboardHistoryKeyMonitor.Coordinator()
        coordinator.hostView = hostView
        coordinator.handler = ClipboardHistoryKeyMonitor(
            isPanelPresented: true,
            isSearchPresented: true,
            isActionPanelPresented: false,
            isNoteEditorPresented: false,
            pinShortcut: ClipboardPreferences.defaultPinShortcut,
            deleteShortcut: ClipboardPreferences.defaultDeleteShortcut,
            previewShortcut: ClipboardPreferences.defaultPreviewShortcut,
            onMove: { _ in },
            onSelectBoundary: { _ in },
            onExtend: { _ in },
            onExtendBoundary: { _ in },
            onDefaultAction: {},
            onPaste: { _ in },
            onCopyPlainText: {},
            onTogglePin: {},
            onSaveForReuse: {},
            onEditNote: {},
            onToggleActions: {},
            onTogglePreview: { previewToggleCount += 1 },
            onDelete: {},
            onClear: { _ in },
            onUndo: { false },
            onEscape: {},
            onBeginSearch: { _ in },
            onQuickAction: { _, _ in },
            onPinnedAction: { _, _ in }
        )

        let controlSpace = try #require(keyEvent(
            keyCode: kVK_Space,
            characters: " ",
            modifierFlags: .control
        ))
        let optionSpace = try #require(keyEvent(
            keyCode: kVK_Space,
            characters: " ",
            modifierFlags: .option
        ))

        #expect(coordinator.handle(controlSpace) === controlSpace)
        #expect(previewToggleCount == 0)
        #expect(coordinator.handle(optionSpace) == nil)
        #expect(previewToggleCount == 1)
    }

    @Test func commandZPassesThroughToSearchFieldWhenNoDeletionUndoIsPending() throws {
        let panel = ClipboardHistoryPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        let hostView = NSView(frame: panel.contentView?.bounds ?? .zero)
        panel.contentView = hostView
        panel.orderFront(nil)
        defer { panel.orderOut(nil) }

        var pendingDeletionUndo = false
        panel.onUndo = { pendingDeletionUndo }
        let commandZ = try #require(keyEvent(keyCode: kVK_ANSI_Z, characters: "z"))
        #expect(!panel.performKeyEquivalent(with: commandZ))

        pendingDeletionUndo = true
        #expect(panel.performKeyEquivalent(with: commandZ))

        let coordinator = ClipboardHistoryKeyMonitor.Coordinator()
        coordinator.hostView = hostView
        coordinator.handler = ClipboardHistoryKeyMonitor(
            isPanelPresented: true,
            isSearchPresented: true,
            isActionPanelPresented: false,
            isNoteEditorPresented: false,
            pinShortcut: ClipboardPreferences.defaultPinShortcut,
            deleteShortcut: ClipboardPreferences.defaultDeleteShortcut,
            previewShortcut: ClipboardPreferences.defaultPreviewShortcut,
            onMove: { _ in },
            onSelectBoundary: { _ in },
            onExtend: { _ in },
            onExtendBoundary: { _ in },
            onDefaultAction: {},
            onPaste: { _ in },
            onCopyPlainText: {},
            onTogglePin: {},
            onSaveForReuse: {},
            onEditNote: {},
            onToggleActions: {},
            onTogglePreview: {},
            onDelete: {},
            onClear: { _ in },
            onUndo: { pendingDeletionUndo },
            onEscape: {},
            onBeginSearch: { _ in },
            onQuickAction: { _, _ in },
            onPinnedAction: { _, _ in }
        )

        pendingDeletionUndo = false
        #expect(coordinator.handle(commandZ) === commandZ)
        pendingDeletionUndo = true
        #expect(coordinator.handle(commandZ) == nil)
    }

    private func testWindow(identifier: String?) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: .titled,
            backing: .buffered,
            defer: false
        )
        if let identifier {
            window.identifier = NSUserInterfaceItemIdentifier(identifier)
        }
        return window
    }

    @Test func panelKeyEquivalentsProvideAResponderChainFallback() throws {
        let panel = ClipboardHistoryPanel(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        var actionPanelToggleCount = 0
        var saveCount = 0
        var closeCount = 0
        panel.onToggleActions = { actionPanelToggleCount += 1 }
        panel.onSaveForReuse = { saveCount += 1 }
        panel.onClose = { closeCount += 1 }

        let commandK = try #require(keyEvent(keyCode: kVK_ANSI_K, characters: "k"))
        let commandS = try #require(keyEvent(keyCode: kVK_ANSI_S, characters: "s"))
        let escape = try #require(keyEvent(
            keyCode: kVK_Escape,
            characters: "\u{1b}",
            modifierFlags: []
        ))
        #expect(panel.performKeyEquivalent(with: commandK))
        #expect(panel.performKeyEquivalent(with: commandS))
        #expect(panel.performKeyEquivalent(with: escape))
        #expect(actionPanelToggleCount == 1)
        #expect(saveCount == 1)
        #expect(closeCount == 1)

        panel.sendEvent(commandK)
        panel.sendEvent(commandS)
        panel.sendEvent(escape)
        #expect(actionPanelToggleCount == 2)
        #expect(saveCount == 2)
        #expect(closeCount == 2)
    }

    @Test func escapeClosesClipboardPanelEvenWhenSearchHasText() throws {
        let context = try makeContext()
        let controller = ClipboardHistoryWindowController(store: context.store)
        context.store.beginPresentation()
        context.store.query = "needle"

        controller.makeHistoryView().handleEscape()

        #expect(!context.store.isPanelPresented)
    }

    private func entry(_ text: String, kind: ClipboardEntryKind) -> ClipboardEntry {
        ClipboardEntry(
            previewText: text,
            kind: kind,
            representations: ["public.utf8-plain-text": Data(text.utf8)]
        )
    }

    private func ingest(_ values: [String], into store: ClipboardHistoryStore) throws {
        for (index, value) in values.enumerated() {
            #expect(store.ingest(
                representations: ["public.utf8-plain-text": Data(value.utf8)],
                previewText: value,
                kind: .text,
                createdAt: Date(timeIntervalSince1970: TimeInterval(index + 1))
            ))
        }
    }

    private func makeContext() throws -> AlfredWorkflowContext {
        let suite = "OpenFindTests.ClipboardAlfredWorkflow.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let pasteboard = NSPasteboard(name: .init("OpenFindTests.\(UUID())"))
        return AlfredWorkflowContext(
            store: ClipboardHistoryStore(
                defaults: defaults,
                persistence: AlfredWorkflowMemoryPersistence(),
                pasteboard: pasteboard
            ),
            pasteboard: pasteboard
        )
    }

    private func testPanelFrame(width: CGFloat, height: CGFloat) throws -> NSRect {
        let visibleFrame = try #require(NSScreen.main?.visibleFrame)
        let size = NSSize(
            width: min(width, visibleFrame.width - 80),
            height: min(height, visibleFrame.height - 80)
        )
        return NSRect(
            x: visibleFrame.minX + 40,
            y: visibleFrame.maxY - size.height - 40,
            width: size.width,
            height: size.height
        )
    }

    private func expectedExpandedPanelSize() throws -> NSSize {
        let visibleFrame = try #require(NSScreen.main?.visibleFrame)
        return NSSize(
            width: min(
                ClipboardHistoryPanelMetrics.expandedDefaultSize.width,
                visibleFrame.width
            ),
            height: min(
                ClipboardHistoryPanelMetrics.expandedDefaultSize.height,
                visibleFrame.height
            )
        )
    }

    private func findSplitView(in view: NSView?) -> NSSplitView? {
        guard let view else { return nil }
        if let splitView = view as? NSSplitView { return splitView }
        for child in view.subviews {
            if let splitView = findSplitView(in: child) { return splitView }
        }
        return nil
    }

    private func framesMatch(_ lhs: NSRect, _ rhs: NSRect) -> Bool {
        abs(lhs.origin.x - rhs.origin.x) < 1
            && abs(lhs.origin.y - rhs.origin.y) < 1
            && abs(lhs.width - rhs.width) < 1
            && abs(lhs.height - rhs.height) < 1
    }

    private func removeSavedFrame(named name: NSWindow.FrameAutosaveName) {
        UserDefaults.standard.removeObject(forKey: "NSWindow Frame \(name)")
    }

    private func waitForSearchFirstResponder(in panel: NSPanel) async -> Bool {
        for _ in 0..<20 {
            if panel.firstResponder is NSTextView {
                return true
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return false
    }

    private func waitUntil(
        timeout: Duration = .seconds(3),
        condition: @escaping @MainActor () -> Bool
    ) async throws {
        let deadline = ContinuousClock.now.advanced(by: timeout)
        while !condition(), ContinuousClock.now < deadline {
            await Task.yield()
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(condition())
    }

    private func keyEvent(
        keyCode: Int,
        characters: String,
        modifierFlags: NSEvent.ModifierFlags = .command
    ) -> NSEvent? {
        NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifierFlags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: UInt16(keyCode)
        )
    }
}

private final class AlwaysMarkedTextView: NSTextView {
    override func hasMarkedText() -> Bool { true }
}

private struct AlfredWorkflowContext {
    let store: ClipboardHistoryStore
    let pasteboard: NSPasteboard
}

private final class AlfredWorkflowMemoryPersistence: ClipboardHistoryPersisting {
    var requiresExplicitMigration = false
    private var entries: [ClipboardEntry] = []

    func load() throws -> [ClipboardEntry] { entries }
    func save(_ entries: [ClipboardEntry]) throws { self.entries = entries }
    func remove() throws { entries = [] }
}
