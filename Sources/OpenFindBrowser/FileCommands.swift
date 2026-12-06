// Adapted from FinderSearch (MIT), commit 021ad61679fbb1c1f18f9dc57a7d1bbc6883863e.
import AppKit

/// User commands collect intent on the main actor; filesystem preparation runs in the background.
extension SearchModel {
    func reveal() { NSWorkspace.shared.activateFileViewerSelecting(selectedItems.map(\.url)) }
    func chooseFolder() {
        let panel = NSOpenPanel(); panel.canChooseDirectories = true; panel.canChooseFiles = false;
        panel.prompt = BL("Open")
        if panel.runModal() == .OK, let url = panel.url { navigate(url) }
    }
    func goToFolder() {
        let alert = NSAlert(); alert.messageText = BL("Go to Folder"); alert.addButton(withTitle: BL("Go"));
        alert.addButton(withTitle: BL("Cancel"))
        let field = NSTextField(string: location.path);
        field.frame = NSRect(x: 0, y: 0, width: 420, height: 24); alert.accessoryView = field
        alert.window.initialFirstResponder = field
        if alert.runModal() == .alertFirstButtonReturn {
            let raw = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !raw.isEmpty else { return }
            let expanded = (raw as NSString).expandingTildeInPath
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: expanded, isDirectory: &isDirectory) else {
                error = BLF("Folder not found: %@", raw)
                return
            }
            if isDirectory.boolValue {
                navigate(URL(fileURLWithPath: expanded, isDirectory: true))
            } else {
                let fileURL = URL(fileURLWithPath: expanded).standardizedFileURL
                navigate(fileURL.deletingLastPathComponent())
                selection = [fileURL.path]
            }
        }
    }
    func rename() {
        guard !busy, let hit = selected, selection.count == 1 else { return }
        beginRename(hit)
    }
    func newFolder() {
        guard canWriteHere else { return }
        let folder = location
        prepareOperations(name: "New Folder", renameCreated: true) {
            [.folder(LocalFiles.availableName(in: folder, name: "untitled folder"))]
        }
    }
    func newTextFile() {
        guard canWriteHere else { return }
        let folder = location
        prepareOperations(name: "New Text File", renameCreated: true) {
            [.textFile(LocalFiles.availableName(in: folder, name: "untitled.txt"))]
        }
    }
    func duplicate() {
        let items = selectedItems
        guard !items.isEmpty else { return }
        prepareOperations(name: "Duplicate") {
            try items.map {
                try Task.checkCancellation()
                return .copy(
                    $0.url,
                    LocalFiles.availableName(
                        in: $0.url.deletingLastPathComponent(), name: $0.name, suffix: " copy"))
            }
        }
    }
    func trash() { perform(selectedItems.map { .trash($0.url) }, name: "Move to Trash") }
    func copy() {
        NSPasteboard.general.clearContents();
        NSPasteboard.general.writeObjects(selectedItems.map { $0.url as NSURL })
    }
    func copyFileName() {
        let names = selectedItems.map(\.name).filter { !$0.isEmpty }
        guard !names.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(names.joined(separator: "\n"), forType: .string)
    }
    func copyPath() {
        NSPasteboard.general.clearContents();
        NSPasteboard.general.setString(
            selectedItems.map(\.path).joined(separator: "\n"), forType: .string)
    }
    func openInTerminal(_ url: URL? = nil) {
        let candidate: URL
        if let url {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) {
                candidate = isDirectory.boolValue ? url : url.deletingLastPathComponent()
            } else {
                candidate = url.hasDirectoryPath ? url : url.deletingLastPathComponent()
            }
        } else if let hit = selected {
            candidate = hit.isFolder ? hit.url : hit.url.deletingLastPathComponent()
        } else {
            candidate = location
        }
        let directory = candidate.standardizedFileURL
        if let handler = BrowserTerminalProvider.current() {
            Task { @MainActor [weak self] in
                do {
                    try await handler(directory)
                } catch {
                    self?.error = error.localizedDescription
                }
            }
            return
        }
        if let terminalURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") {
            let configuration = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.open([directory], withApplicationAt: terminalURL, configuration: configuration) { [weak self] _, openError in
                if let openError {
                    Task { @MainActor [weak self] in self?.error = openError.localizedDescription }
                }
            }
        }
    }
    func paste(move: Bool = false) {
        guard canWriteHere else { return }
        let urls =
            NSPasteboard.general.readObjects(
                forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        transfer(urls, to: location, move: move)
    }
    func info() {
        guard let hit = selected else { return }
        let folder = location
        Task {
            do {
                let details = try await BackgroundWork.run {
                    let item = try Hit.read(hit.url)
                    let tags = (try? hit.url.resourceValues(forKeys: [.tagNamesKey]).tagNames) ?? []
                    return (item, tags)
                }
                guard location == folder else { return }
                let item = details.0
                let alert = NSAlert(); alert.messageText = item.name
                alert.informativeText =
                    "\(BL("Kind:")) \(item.typeName)\n\(BL("Size:")) \(ByteCountFormatter.string(fromByteCount: Int64(clamping: item.size), countStyle: .file))\n\(BL("Modified:")) \(item.modified.formatted())\n\(BL("Where:")) \(item.parent)\n\(BL("Tags:")) \(details.1.joined(separator: ", "))"
                alert.addButton(withTitle: BL("OK")); alert.runModal()
            } catch {
                if location == folder { self.error = error.localizedDescription }
            }
        }
    }
    func tag(_ name: String) {
        let items = selectedItems
        guard !items.isEmpty else { return }
        prepareOperations(name: "Tags") {
            try items.map { hit in
                try Task.checkCancellation()
                var tags = (try? hit.url.resourceValues(forKeys: [.tagNamesKey]).tagNames) ?? []
                if tags.contains(name) { tags.removeAll { $0 == name } } else { tags.append(name) }
                return .tags(hit.url, tags)
            }
        }
    }
}
