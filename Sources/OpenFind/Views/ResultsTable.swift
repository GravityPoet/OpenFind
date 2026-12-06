import SwiftUI

enum ResultMetadataDisplay {
    static func sizeText(for result: SearchResult, metadataAvailable: Bool) -> String {
        guard metadataAvailable else { return "—" }
        if result.isDirectory {
            guard result.isPackage else { return "—" }
            let packageSize = SearchIndexBuilder.packageLogicalSize(
                path: result.path,
                name: result.name,
                isDirectory: true,
                fallback: result.size,
                modifiedTime: result.modified.timeIntervalSinceReferenceDate
            )
            guard packageSize >= 4 * 1_024 else { return "—" }
            return ByteCountFormatter.string(fromByteCount: packageSize, countStyle: .file)
        }
        return ByteCountFormatter.string(fromByteCount: result.size, countStyle: .file)
    }

    static func showsDates(metadataAvailable: Bool) -> Bool {
        metadataAvailable
    }
}

/// Sortable results table: name (via `ResultRow`), location, size, and dates.
/// Double-click or Return opens; right-click reveals the row menu.
struct ResultsTable: View {
    let results: [SearchResult]
    let metadataAvailable: Bool
    @Binding var selection: Set<SearchResult.ID>
    @Binding var sortOrder: [KeyPathComparator<SearchResult>]
    @FocusState.Binding var focusedTarget: SearchFocusTarget?
    let onQuickLook: ([URL]) -> Void
    let onMoveToTrash: ([URL]) -> Void

    var body: some View {
        Table(results, selection: $selection, sortOrder: $sortOrder) {
            TableColumn(L("Name"), value: \.name) { ResultRow(result: $0) }
                .width(min: 200, ideal: 280)

            TableColumn(L("Location"), value: \.locationPath) { result in
                Text(result.locationPath)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help(result.path)
            }
            .width(min: 160, ideal: 320)

            TableColumn(L("Size"), value: \.size) { result in
                Text(ResultMetadataDisplay.sizeText(for: result, metadataAvailable: metadataAvailable))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .width(min: 70, ideal: 90)

            TableColumn(L("Date Modified"), value: \.modified) { result in
                if ResultMetadataDisplay.showsDates(metadataAvailable: metadataAvailable) {
                    Text(result.modified, format: .dateTime.year().month().day().hour().minute())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text("—").foregroundStyle(.secondary)
                }
            }
            .width(min: 130, ideal: 160)

            TableColumn(L("Date Created"), value: \.created) { result in
                if ResultMetadataDisplay.showsDates(metadataAvailable: metadataAvailable) {
                    Text(result.created, format: .dateTime.year().month().day().hour().minute())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text("—").foregroundStyle(.secondary)
                }
            }
            .width(min: 130, ideal: 160)
        }
        .focused($focusedTarget, equals: .results)
        .contextMenu(forSelectionType: SearchResult.ID.self) { ids in
            let urls = orderedURLs(for: ids)
            if !urls.isEmpty {
                Button(L("Open")) { urls.forEach(FileActions.open) }
                    .keyboardShortcut("o", modifiers: .command)
                Button(L("Reveal in Finder")) { FileActions.revealInFinder(urls) }
                    .keyboardShortcut("r", modifiers: .command)
                Divider()
                Button(L("Copy File Name")) { FileActions.copyFileNames(urls) }
                Button(L("Copy Path")) { FileActions.copyPaths(urls) }
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                Button(L("Copy File")) { FileActions.copyFiles(urls) }
                    .keyboardShortcut("c", modifiers: .command)
                Button(L("Quick Look")) { onQuickLook(urls) }
                    .keyboardShortcut(.space, modifiers: [])
                Divider()
                Button(L("Manage in File Browser")) {
                    if let first = urls.first {
                        FileBrowserController.shared.show(
                            location: first.deletingLastPathComponent(),
                            selected: urls
                        )
                    }
                }
                Divider()
                Button(L("Move to Trash"), role: .destructive) { onMoveToTrash(urls) }
                    .keyboardShortcut(.delete, modifiers: .command)
            }
        } primaryAction: { ids in
            let urls = orderedURLs(for: ids)
            urls.forEach(FileActions.open)
        }
        .onKeyPress(.space) {
            let urls = orderedURLs(for: selection)
            guard !urls.isEmpty else { return .ignored }
            onQuickLook(urls)
            return .handled
        }
        .background {
            ResultsTableKeyMonitor(
                isActive: focusedTarget == .results && !selection.isEmpty,
                selectedURLs: { orderedURLs(for: selection) },
                onQuickLook: onQuickLook,
                onMoveToTrash: onMoveToTrash
            )
            .frame(width: 0, height: 0)
        }
    }

    private func orderedURLs(for ids: Set<SearchResult.ID>) -> [URL] {
        guard !ids.isEmpty else { return [] }
        return results.compactMap { ids.contains($0.id) ? $0.url : nil }
    }
}

private struct ResultsTableKeyMonitor: NSViewRepresentable {
    let isActive: Bool
    let selectedURLs: () -> [URL]
    let onQuickLook: ([URL]) -> Void
    let onMoveToTrash: ([URL]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        context.coordinator.update(
            hostView: view,
            isActive: isActive,
            selectedURLs: selectedURLs,
            onQuickLook: onQuickLook,
            onMoveToTrash: onMoveToTrash
        )
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.update(
            hostView: nsView,
            isActive: isActive,
            selectedURLs: selectedURLs,
            onQuickLook: onQuickLook,
            onMoveToTrash: onMoveToTrash
        )
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.stop()
    }

    @MainActor
    final class Coordinator {
        private weak var hostView: NSView?
        private var isActive = false
        private var selectedURLs: () -> [URL] = { [] }
        private var onQuickLook: ([URL]) -> Void = { _ in }
        private var onMoveToTrash: ([URL]) -> Void = { _ in }
        private var monitor: Any?

        func update(
            hostView: NSView,
            isActive: Bool,
            selectedURLs: @escaping () -> [URL],
            onQuickLook: @escaping ([URL]) -> Void,
            onMoveToTrash: @escaping ([URL]) -> Void
        ) {
            self.hostView = hostView
            self.isActive = isActive
            self.selectedURLs = selectedURLs
            self.onQuickLook = onQuickLook
            self.onMoveToTrash = onMoveToTrash
            guard monitor == nil else { return }

            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self, self.handle(event) else { return event }
                return nil
            }
        }

        private func handle(_ event: NSEvent) -> Bool {
            guard isActive,
                  let window = hostView?.window,
                  window === NSApp.keyWindow,
                  window.attachedSheet == nil,
                  !(window.firstResponder is NSTextView) else {
                return false
            }
            let urls = selectedURLs()
            guard !urls.isEmpty else { return false }
            let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
            let char = event.charactersIgnoringModifiers?.lowercased()

            if flags == .command {
                if char == "o" {
                    urls.forEach(FileActions.open)
                    return true
                }
                if char == "r" || event.keyCode == 36 || event.keyCode == 76 {
                    FileActions.revealInFinder(urls)
                    return true
                }
                if char == "c" {
                    FileActions.copyFiles(urls)
                    return true
                }
                if event.keyCode == 51 {
                    onMoveToTrash(urls)
                    return true
                }
            } else if flags == [.command, .shift], char == "c" {
                FileActions.copyPaths(urls)
                return true
            } else if flags.isEmpty, event.keyCode == 36 || event.keyCode == 76 {
                urls.forEach(FileActions.open)
                return true
            }
            return false
        }

        func stop() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }
    }
}
