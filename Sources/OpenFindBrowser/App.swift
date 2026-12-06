// Adapted from FinderSearch (MIT), commit 021ad61679fbb1c1f18f9dc57a7d1bbc6883863e.
import SwiftUI
import AppKit
import Quartz
import UniformTypeIdentifiers

extension Notification.Name { static let focusSearch = Notification.Name("focusSearch") }
@MainActor public final class BrowserHandle {
    fileprivate var openHandler: ((URL, [URL]) -> Void)?
    public init() {}
    public func open(location: URL, selection: [URL] = []) {
        openHandler?(location, selection)
    }
}
public struct BrowserRoot: View {
    public init(location: URL? = nil, selection: [URL] = [], handle: BrowserHandle? = nil) {
        let workspace = BrowserWorkspace(sessionDefaults: .standard)
        if let location {
            if workspace.restoredSession {
                workspace.open(location: location, selection: selection)
            } else {
                workspace.current.location = location.standardizedFileURL
                workspace.current.route = location.standardizedFileURL.path
                workspace.current.query = ""
                workspace.current.selection = Set(selection.map { $0.standardizedFileURL.path })
            }
        }
        handle?.openHandler = { [weak workspace] location, selection in
            workspace?.open(location: location, selection: selection)
        }
        _workspace = StateObject(wrappedValue: workspace)
    }
    @StateObject private var workspace: BrowserWorkspace
    public var body: some View {
        BrowserView(workspace: workspace, model: workspace.current)
            .focusedSceneObject(workspace).focusedSceneObject(workspace.current)
    }
}

struct BrowserView: View {
    @ObservedObject var workspace: BrowserWorkspace
    @ObservedObject var model: SearchModel
    private enum KeyboardFocus: Hashable { case files, search }
    @FocusState private var keyboardFocus: KeyboardFocus?
    private var searchFocused: Bool { keyboardFocus == .search }
    @State private var fileNavigationActive = false
    @State private var keyMonitor: Any?
    @State private var browserWindow: NSWindow?
    @State private var iconSize: Double = 64
    @State private var gridColumns = 5
    @State private var uiScale: CGFloat = BrowserInterfaceScale.current()
    private let tags = SidebarTags.values
    var body: some View {
        NavigationSplitView {
            BrowserSidebar(
                state: SidebarState(
                    route: model.route, favorites: workspace.favorites,
                    volumes: workspace.volumes, ejectingVolumes: workspace.ejectingVolumes,
                    showDiskAccessHint: model.ready && !model.fullDiskAccess),
                select: { route in
                    fileNavigationActive = false; model.sidebar(route)
                },
                removeFavorite: { workspace.removeFavorite($0) },
                eject: { volume in workspace.eject(volume) { model.error = $0 } }
            ).equatable()
        } detail: {
            VStack(spacing: 0) {
                if workspace.tabs.count > 1 { BrowserTabBar(workspace: workspace, uiScale: uiScale) }
                if model.isSearch { searchScopeBar }
                if let error = model.error {
                    HStack {
                        Image(systemName: "exclamationmark.triangle");
                        Text(BL(error)).font(.callout).textSelection(.enabled); Spacer();
                        Button {
                            model.error = nil
                        } label: {
                            Image(systemName: "xmark")
                        }.buttonStyle(.plain).accessibilityLabel(BL("Dismiss"))
                    }.padding(12).background(Color(nsColor: .controlBackgroundColor)); Divider()
                }
                fileContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .contextMenu { backgroundActions }
                    .modifier(SafeBackgroundDropTarget(model: model))
                    .focusable(model.viewMode == .icons || model.viewMode == .gallery)
                    .focused($keyboardFocus, equals: .files).focusEffectDisabled()
                pathBar
                statusBar
            }
            .navigationTitle(model.isSearch ? BLF("Searching “%@”", model.query) : model.title)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    ControlGroup {
                        Button {
                            model.goBack()
                        } label: {
                            Image(systemName: "chevron.left")
                        }.disabled(model.backStack.isEmpty).help(BL("Back")).accessibilityLabel(BL("Back"))
                        Button {
                            model.goForward()
                        } label: {
                            Image(systemName: "chevron.right")
                        }.disabled(model.forwardStack.isEmpty).help(BL("Forward")).accessibilityLabel(BL("Forward"))
                    }
                }
                ToolbarItem {
                    ViewModePicker(selection: $model.viewMode).frame(width: 150, height: 28)
                }
                ToolbarItem {
                    Menu {
                        Picker(BL("Sort By"), selection: $model.sort) {
                            ForEach(FileSort.allCases, id: \.self) { sort in
                                Text(sort.title).tag(sort)
                            }
                        }
                        Toggle(BL("Ascending"), isOn: $model.ascending)
                        Toggle(BL("Show Hidden Files"), isOn: $model.showHidden)
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                    }.help(BL("Sort")).accessibilityLabel(BL("Sort"))
                }
                ToolbarItem {
                    ShareLink(items: model.selectedItems.map(\.url)) {
                        Image(systemName: "square.and.arrow.up")
                    }.disabled(model.selection.isEmpty).help(BL("Share")).accessibilityLabel(BL("Share"))
                }
                ToolbarItem {
                    Menu {
                        ForEach(tags, id: \.0) { name, _ in Button(BL(name)) { model.tag(name) } }
                    } label: {
                        Image(systemName: "tag")
                    }.disabled(model.selection.isEmpty).help(BL("Tags")).accessibilityLabel(BL("Tags"))
                }
                ToolbarItem {
                    Menu {
                        actions
                    } label: {
                        Image(systemName: "ellipsis")
                    }.help(BL("Actions")).accessibilityLabel(BL("Actions"))
                }
            }
            .searchable(text: $model.query, placement: .toolbar, prompt: BL("Search"))
            .onSubmit(of: .search) { model.submitSearch() }
        }
        .background(BrowserWindowCapture { browserWindow = $0 }.frame(width: 0, height: 0))
        .onAppear {
            model.start()
            installKeyMonitor()
        }
        .onChange(of: model.id) { _, _ in
            keyboardFocus = nil; fileNavigationActive = false
            model.start(); installKeyMonitor()
        }
        .onDisappear {
            if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }; keyMonitor = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: .focusSearch)) { _ in
            fileNavigationActive = false; model.sort = .relevance; keyboardFocus = .search
            focusToolbarSearch()
        }
        .onReceive(
            NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didMountNotification)
        ) { _ in workspace.refreshVolumes() }
        .onReceive(
            NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didUnmountNotification)
        ) { _ in workspace.refreshVolumes() }
        .onReceive(
            NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
        ) { _ in
            let updated = BrowserInterfaceScale.current()
            if updated != uiScale { uiScale = updated }
        }
        .onChange(of: model.viewMode) { _, _ in
            model.cancelRename()
            model.extraHits = []; model.selection.formIntersection(Set(model.hits.map(\.path)))
        }
        .onChange(of: model.renaming) { _, hit in
            if hit != nil {
                keyboardFocus = nil; fileNavigationActive = false
            } else if !searchFocused {
                fileNavigationActive = true
            }
        }
        .onChange(of: keyboardFocus) { _, focus in
            if focus == .search { fileNavigationActive = false }
        }
        .onChange(of: model.query) { _, text in
            if model.isSearch && model.sort != .relevance { model.sort = .relevance }
        }
        .task(id: model.id) { await model.monitor() }
        .sheet(item: $model.conflict) { conflict in
            ConflictSheet(conflict: conflict) { choice, all in
                model.resolveConflict(choice, applyToAll: all)
            }
            .interactiveDismissDisabled()
        }
        .sheet(item: $model.batchRename) { request in
            BatchRenameSheet(model: model, request: request)
        }
        .sheet(
            isPresented: Binding(
                get: { model.preview != nil }, set: { if !$0 { model.preview = nil } })
        ) {
            QuickLookBrowser(model: model)
        }
    }
    private func installKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let browserWindow, NSApp.keyWindow === browserWindow else { return event }
            if let command = TabShortcut.command(for: event), !browserWindow.isSheet {
                if command == .new { workspace.newTab() } else { workspace.reopenClosedTab() }
                return nil
            }
            let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
            let char = event.charactersIgnoringModifiers?.lowercased()
            let editingText = browserWindow.firstResponder is NSTextView
            if browserWindow.attachedSheet == nil, !browserWindow.isSheet, model.preview == nil {
                if flags == .command, char == "w", workspace.tabs.count > 1, !model.busy {
                    workspace.closeTab(workspace.current.id); return nil
                }
                if flags == .command, char == "f", model.renaming == nil {
                    NotificationCenter.default.post(name: .focusSearch, object: nil); return nil
                }
                if flags == [.command, .shift], char == ".", !editingText {
                    model.showHidden.toggle(); return nil
                }
                if !model.busy {
                    if flags == [.command, .shift], char == "g", model.renaming == nil {
                        model.goToFolder(); return nil
                    }
                    if flags == [.command, .shift], char == "n", !editingText, model.canWriteHere {
                        model.newFolder(); return nil
                    }
                    if (flags == .command || flags == [.command, .shift]), char == "z", !editingText {
                        if flags.contains(.shift) { model.redo() } else { model.undo() }
                        return nil
                    }
                    if flags == .command, !editingText {
                        if char == "[" { model.goBack(); return nil }
                        if char == "]" { model.goForward(); return nil }
                        if event.keyCode == 126, model.location.path != "/" {
                            model.navigate(model.location.deletingLastPathComponent()); return nil
                        }
                    }
                }
            }
            if searchFocused && event.keyCode == 125 && !model.sortedHits.isEmpty {
                focusFiles(); model.selection = [model.sortedHits[0].path]; return nil
            }
            guard NSApp.keyWindow?.isSheet != true, browserWindow.attachedSheet == nil,
                model.preview == nil, fileNavigationActive && !searchFocused, !editingText
            else { return event }
            if flags == .command || flags == [.command, .option] || flags == [.command, .shift] {
                if flags == .command, char == "c", !model.selection.isEmpty {
                    model.copy(); return nil
                }
                if (flags == [.command, .option] || flags == [.command, .shift]), char == "c",
                    !model.selection.isEmpty
                {
                    model.copyPath(); return nil
                }
                if flags == .command, char == "v", model.canWriteHere, !model.busy {
                    model.paste(move: false); return nil
                }
                if flags == [.command, .option], char == "v", model.canWriteHere, !model.busy {
                    model.paste(move: true); return nil
                }
                if flags == .command, char == "d", !model.selection.isEmpty, !model.busy {
                    model.duplicate(); return nil
                }
                if flags == .command, char == "i", !model.selection.isEmpty {
                    model.info(); return nil
                }
                if flags == .command, char == "o", !model.selection.isEmpty {
                    model.open(); return nil
                }
                if flags == .command, event.keyCode == 51, !model.selection.isEmpty, !model.busy {
                    model.trash(); return nil
                }
            }
            if event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
                if event.keyCode == 49 { model.preview = model.selected; return nil }
                if event.keyCode == 36 { model.rename(); return nil }
                if event.keyCode == 53 { model.selection = []; return nil }
                if (model.viewMode == .icons || model.viewMode == .gallery
                    || (model.viewMode == .columns && [125, 126].contains(event.keyCode))),
                    [123, 124, 125, 126].contains(event.keyCode)
                {
                    let stride = model.viewMode == .icons ? gridColumns : 1
                    let delta =
                        event.keyCode == 123
                        ? -1
                        : event.keyCode == 124 ? 1 : event.keyCode == 125 ? stride : -stride
                    model.moveSelection(
                        by: delta, extending: event.modifierFlags.contains(.shift))
                    return nil
                }
            }
            if event.modifierFlags.contains(.command), event.keyCode == 125 {
                model.open(); return nil
            }
            return event
        }
    }
    private var searchScopeBar: some View {
        HStack(spacing: 10) {
            Text(BL("Search:")).foregroundStyle(.secondary)
            Button(BL("This Mac")) { model.scope = "" }.buttonStyle(.bordered).tint(
                model.scope.isEmpty ? .accentColor : .secondary)
            Button(model.location.lastPathComponent) { model.scope = model.location.path }
                .buttonStyle(.bordered).tint(model.scope.isEmpty ? .secondary : .accentColor)
            Spacer()
            Picker(BL("Kind"), selection: $model.fileType) {
                Text(BL("Any Kind")).tag(""); Text(BL("Folder")).tag("dir"); Text(BL("Document")).tag("doc");
                Text(BL("Image")).tag("image"); Text(BL("Movie")).tag("video"); Text(BL("Audio")).tag("audio")
            }.labelsHidden().frame(width: 130)
        }.font(.system(size: 12 * uiScale)).padding(.horizontal, 16).padding(.vertical, 7).background(
            Color(nsColor: .controlBackgroundColor))
    }
    @ViewBuilder private var fileContent: some View {
        if model.viewMode == .columns && model.canWriteHere {
            ColumnBrowser(model: model, focusFiles: { focusFiles() }, rowMenu: rowActions).id(
                model.id)
        } else if (model.loading || model.searching) && model.sortedHits.isEmpty {
            FolderLoadingSkeleton(mode: model.viewMode, iconSize: iconSize)
        } else if model.sortedHits.isEmpty {
            ContentUnavailableView {
                Label(
                    BL(model.isSearch ? "No Results" : "No Items"),
                    systemImage: model.isSearch ? "magnifyingglass" : "folder")
            } description: {
                Text(
                    BL(
                        model.isSearch
                            ? "Try a different name or search location." : "This folder is empty."))
            }
        } else {
            switch model.viewMode {
            case .icons: iconGrid.id(model.id)
            case .list: fileTable
            case .columns:
                fileTable
            case .gallery:
                GalleryBrowser(model: model, select: select, rowMenu: rowActions).id(model.id)
            }
        }
    }
    private var iconGrid: some View {
        GeometryReader { geometry in
            iconScroll(minHeight: geometry.size.height)
                .onAppear { updateColumns(geometry.size.width) }
                .onChange(of: geometry.size.width) { _, width in updateColumns(width) }
                .onChange(of: iconSize) { _, _ in updateColumns(geometry.size.width) }
        }
    }
    private func updateColumns(_ width: Double) {
        gridColumns = max(1, Int((width - 36) / (iconSize + 69)))
    }
    private func iconScroll(minHeight: Double) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: iconSize + 55), spacing: 14)],
                    alignment: .leading, spacing: 18
                ) {
                    ForEach(model.sortedHits) { hit in iconCell(hit) }
                }.scrollTargetLayout().padding(18)
                    .frame(minHeight: minHeight, alignment: .top)
                    .marqueeSelection(model: model, focusFiles: focusFiles)
            }
            .scrollPosition(id: $model.scrollAnchor)
            .onChange(of: model.focusedPath) { _, path in
                if !model.marqueeSelecting, let path { proxy.scrollTo(path) }
            }
        }
    }
    private func iconCell(_ hit: Hit) -> some View {
        VStack(spacing: 6) {
            FileThumbnail(hit: hit, size: iconSize).frame(
                width: iconSize + 10, height: iconSize + 10)
            FileNameLabel(model: model, hit: hit, lineLimit: 2, centered: true)
                .frame(height: 32, alignment: .top)
        }
        .padding(6).frame(maxWidth: .infinity)
        .background(
            model.selection.contains(hit.path) ? Color.accentColor.opacity(0.22) : Color.clear,
            in: RoundedRectangle(cornerRadius: 5)
        )
        .contentShape(Rectangle())
        .modifier(FileClickActions(select: { select(hit) }, open: { model.open(hit) }))
        .contextMenu { rowActions(hit) }.draggable(hit.url)
        .modifier(FolderDropTarget(hit: hit, model: model))
        .onHover { hovering in if hovering && hit.isFolder { model.prefetchFolder(hit.url) } }
        .marqueeItem(hit.path, in: model.id)
        .id(hit.path)
        .accessibilityLabel(hit.name).accessibilityAddTraits(
            model.selection.contains(hit.path) ? [.isSelected] : [])
    }
    private var fileTable: some View {
        FileList(
            model: model, focusFiles: focusFiles, newTab: { workspace.newTab($0) },
            addFavorite: { workspace.addFavorite($0) }, uiScale: uiScale)
    }
    private var pathBar: some View {
        VStack(spacing: 0) {
            Divider();
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    if !model.isSearch
                        && (model.route == "recents" || model.route.hasPrefix("tag:"))
                    {
                        Label(model.title, systemImage: model.route == "recents" ? "clock" : "tag")
                    } else {
                        ForEach(model.ancestors, id: \.path) { url in
                            Button {
                                model.navigate(url)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(
                                        systemName: url.path == "/"
                                            ? "internaldrive" : "folder.fill"
                                    ).font(.system(size: 11 * uiScale));
                                    Text(url.path == "/" ? BL("Macintosh HD") : url.lastPathComponent)
                                }
                            }.buttonStyle(.plain)
                            if url != model.ancestors.last {
                                Image(systemName: "chevron.right").font(.system(size: 8 * uiScale))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                }.font(.system(size: 11 * uiScale)).padding(.horizontal, 12).padding(.vertical, 6)
            }
        }.background(Color(nsColor: .windowBackgroundColor))
    }
    private var statusBar: some View {
        HStack {
            if model.loading || model.searching || model.sorting || model.busy {
                ProgressView().controlSize(.mini)
            }
            if let progress = model.operationProgress {
                if let fraction = progress.fraction {
                    ProgressView(value: fraction).frame(width: 100)
                }
                Text("\(BL(model.operationName)) · \(progress.item)").lineLimit(1)
                if progress.bytes > 0 {
                    Text(
                        ByteCountFormatter.string(fromByteCount: progress.bytes, countStyle: .file)
                    )
                    .monospacedDigit()
                }
                Button(BL("Cancel")) { model.cancelOperation() }.controlSize(.small)
            } else {
                Text(
                    model.selection.isEmpty
                        ? (model.isSearch && model.hits.count == 500
                            ? BL("First 500 matches") : BLF("%lld items", model.sortedHits.count))
                        : BLF("%lld selected", model.selection.count))
            }
            if model.isSearch { Text(String(format: "· %.1f ms", model.elapsed)).monospacedDigit() }
            Spacer()
            if model.viewMode == .icons {
                Image(systemName: "square").font(.system(size: 8));
                Slider(value: $iconSize, in: 40...96).frame(width: 100).accessibilityLabel(
                    BL("Icon Size"));
                Image(systemName: "square").font(.system(size: 13))
            }
        }.font(.system(size: 11 * uiScale)).foregroundStyle(.secondary).padding(.horizontal, 14).frame(
            height: (28 * uiScale).rounded()
        ).background(Color(nsColor: .windowBackgroundColor))
    }
    @ViewBuilder private var backgroundActions: some View {
        Button(BL("New Folder")) { model.newFolder() }.disabled(model.busy || !model.canWriteHere)
        Button(BL("New Text File")) { model.newTextFile() }.disabled(model.busy || !model.canWriteHere)
        Button(BL("Paste Items")) { model.paste() }.disabled(model.busy || !model.canWriteHere)
        Button(BL("Move Items Here")) { model.paste(move: true) }.disabled(
            model.busy || !model.canWriteHere)
        Divider()
        Button(BL("Open in New Tab")) { workspace.newTab(model.location) }.disabled(!model.canWriteHere)
        Button(BL("Open in Terminal")) { model.openInTerminal(model.location) }.disabled(!model.canWriteHere)
        Button(BL("Add Folder to Sidebar")) { workspace.addFavorite(model.location) }.disabled(
            !model.canWriteHere)
        Divider()
        Menu(BL("View")) {
            ForEach(FileViewMode.allCases, id: \.self) { mode in
                Button(mode.title) { model.viewMode = mode }
            }
        }
        Toggle(BL("Show Hidden Files"), isOn: $model.showHidden)
        Button(BL("Refresh")) { model.schedule() }.disabled(model.busy)
    }
    @ViewBuilder private var actions: some View {
        Button(model.undoStack.last.map { BLF("Undo %@", BL($0.name)) } ?? BL("Undo")) {
            model.undo()
        }.disabled(model.busy || model.undoStack.isEmpty)
        Button(model.redoStack.last.map { BLF("Redo %@", BL($0.name)) } ?? BL("Redo")) {
            model.redo()
        }.disabled(model.busy || model.redoStack.isEmpty)
        Divider()
        Button(BL("Go to Folder")) { model.goToFolder() }.disabled(model.busy)
        Divider()
        Button(BL("Open")) { model.open() }.disabled(model.selection.isEmpty)
        Button(BL("Open in New Tab")) {
            if let hit = model.selected, hit.isFolder { workspace.newTab(hit.url) }
        }.disabled(model.selected?.isFolder != true)
        Divider()
        Button(BL("Get Info")) { model.info() }.disabled(model.selection.isEmpty)
        Button(BL("Quick Look")) { model.preview = model.selected }.disabled(model.selection.isEmpty)
        Button(BL("Rename…")) { model.renameItems() }.disabled(model.selection.isEmpty || model.busy)
        Button(BL("Duplicate")) { model.duplicate() }.disabled(model.selection.isEmpty || model.busy)
        Button(BL("Copy")) { model.copy() }.disabled(model.selection.isEmpty)
        Button(BL("Copy File Name")) { model.copyFileName() }.disabled(model.selection.isEmpty)
        Button(BL("Copy Path")) { model.copyPath() }.disabled(model.selection.isEmpty)
        Button(BL("Paste Items")) { model.paste() }.disabled(model.busy || !model.canWriteHere)
        Button(BL("Move Items Here")) { model.paste(move: true) }.disabled(
            model.busy || !model.canWriteHere)
        Divider()
        Button(BL("New Folder")) { model.newFolder() }.disabled(model.busy || !model.canWriteHere)
        Button(BL("New Text File")) { model.newTextFile() }.disabled(model.busy || !model.canWriteHere)
        Button(BL("Add Folder to Sidebar")) {
            workspace.addFavorite(
                model.selected?.isFolder == true ? model.selected!.url : model.location)
        }
        Button(BL("Open in Terminal")) { model.openInTerminal() }
        Button(BL("Show in Finder")) { model.reveal() }.disabled(model.selection.isEmpty)
        Divider()
        Button(BL("Move to Trash")) { model.trash() }.disabled(model.selection.isEmpty || model.busy)
    }
    @ViewBuilder private func rowActions(_ hit: Hit) -> some View {
        Button(BL("Open")) { model.open(hit) }
        OpenWithMenu(model: model, hit: hit)
        Button(BL("Open in New Tab")) { workspace.newTab(hit.url) }.disabled(!hit.isFolder)
        Button(BL("Quick Look")) { model.preview = hit }
        Button(BL("Open Enclosing Folder")) { model.navigate(hit.url.deletingLastPathComponent()) }
        Button(BL("Open in Terminal")) {
            model.openInTerminal(hit.isFolder ? hit.url : hit.url.deletingLastPathComponent())
        }
        Divider()
        Button(BL("Get Info")) {
            contextual(hit); model.info()
        }
        Button(BL("Rename…")) {
            contextual(hit); model.renameItems()
        }.disabled(model.busy)
        Button(BL("Compress")) {
            contextual(hit); model.compress()
        }.disabled(model.busy || !model.canWriteHere)
        Button(BL("Extract ZIP")) {
            contextual(hit); model.extract()
        }.disabled(model.busy || !model.canWriteHere || hit.url.pathExtension.lowercased() != "zip")
        Button(BL("Duplicate")) {
            contextual(hit); model.duplicate()
        }.disabled(model.busy)
        Button(BL("Copy")) {
            contextual(hit); model.copy()
        }
        Button(BL("Copy File Name")) {
            contextual(hit); model.copyFileName()
        }
        Button(BL("Copy Path")) {
            contextual(hit); model.copyPath()
        }
        Menu(BL("Tags")) {
            ForEach(tags, id: \.0) { name, _ in
                Button(BL(name)) {
                    contextual(hit); model.tag(name)
                }
            }
        }.disabled(model.busy)
        Divider()
        Button(BL("Move to Trash")) {
            contextual(hit); model.trash()
        }.disabled(model.busy)
    }
    private func contextual(_ hit: Hit) {
        if !model.selection.contains(hit.path) { model.selection = [hit.path] }
    }
    private func focusToolbarSearch() {
        guard let browserWindow else { return }
        if let searchItem = browserWindow.toolbar?.items.compactMap({ $0 as? NSSearchToolbarItem }).first {
            searchItem.beginSearchInteraction()
            return
        }
        func findSearchField(in view: NSView) -> NSSearchField? {
            if let field = view as? NSSearchField { return field }
            for subview in view.subviews {
                if let found = findSearchField(in: subview) { return found }
            }
            return nil
        }
        if let root = browserWindow.contentView?.superview,
           let field = findSearchField(in: root) {
            browserWindow.makeFirstResponder(field)
        }
    }
    private func focusFiles() {
        keyboardFocus = nil; fileNavigationActive = true
        if NSApp.keyWindow?.firstResponder is NSTextView {
            NSApp.keyWindow?.makeFirstResponder(nil)
        }
        if model.viewMode == .icons || model.viewMode == .gallery { keyboardFocus = .files }
    }
    private func select(_ hit: Hit) {
        guard model.renaming?.path != hit.path else { return }
        focusFiles()
        model.select(
            hit, extending: NSEvent.modifierFlags.contains(.shift),
            toggling: NSEvent.modifierFlags.contains(.command))
    }

}

struct QuickLook: NSViewRepresentable {
    let url: URL
    func makeNSView(context: Context) -> NSView {
        QLPreviewView(frame: .zero, style: .normal) ?? NSView(frame: .zero)
    }
    func updateNSView(_ view: NSView, context: Context) {
        guard let preview = view as? QLPreviewView else { return }
        if (preview.previewItem as? NSURL) != url as NSURL { preview.previewItem = url as NSURL }
    }
}
