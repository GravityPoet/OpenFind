import SwiftUI

struct SettingsView: View {
    @Bindable var viewModel: SearchViewModel
    @Bindable var globalHotKey: GlobalHotKeyController
    @Bindable var driveAliveStore: DriveAliveStore
    @Bindable var driveAlive: DriveAliveController
    @Bindable var clipboardStore: ClipboardHistoryStore
    @Bindable var clipboard: ClipboardController
    @Bindable var keyboardLock: KeyboardLockController
    @Bindable var triggerStore: TriggerStore
    @Bindable var triggerCoordinator: TriggerCoordinator
    @Bindable var awakeHotKeys: AwakeHotKeyController
    @Bindable var awakeSessionPreferences: AwakeSessionPreferences
    @Bindable var launchAtLogin: LaunchAtLoginController
    @Bindable var awakeNotifications: AwakeNotificationController
    @Bindable var awakeStatistics: AwakeStatisticsController
    @Bindable var sessionActivity: SessionActivityController
    @Bindable var powerProtect: PowerProtectController
    @Bindable var awakeSession: AwakeSessionController
    @Bindable var configurationSync: ConfigurationSyncController
    @State private var localUsageRecordCount = 0
    @State private var searchQuery = ""
    @FocusState private var isSearchFocused: Bool
    @AppStorage(SettingsPane.persistenceKey)
    private var selectedPaneValue = SettingsPane.search.rawValue
    @AppStorage(OpenFindInterfaceSize.persistenceKey)
    private var interfaceSizeValue = OpenFindInterfaceSize.standard.rawValue

    private var searchMatches: [SettingsSearchItem] {
        SettingsSearchIndex.matches(for: searchQuery)
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                SettingsNavigationBar(selection: selectedPane)
                settingsSearchField
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 10)

            if !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                settingsSearchResultsStrip
                Divider()
            }

            SettingsPageContainer(selection: selectedPane.wrappedValue) { pane in
                AnyView(settingsPage(pane).openFindInterfaceSizing(interfaceSize.wrappedValue))
            }
        }
        .frame(minWidth: 900, minHeight: 620)
        .openFindInterfaceSizing()
        .background {
            Button("") { isSearchFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .hidden()
        }
        .onAppear {
            localUsageRecordCount = SearchUsageStore.shared.recordCount
        }
        .onChange(of: viewModel.options) {
            Preferences.saveOptions(viewModel.options)
        }
    }

    private var settingsSearchField: some View {
        let scale = interfaceSize.wrappedValue.scale
        return HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11.5 * scale))
                .foregroundStyle(.secondary)
            TextField(L("Search Settings"), text: $searchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 12 * scale))
                .focused($isSearchFocused)
                .onSubmit {
                    if let first = searchMatches.first {
                        jump(to: first)
                    }
                }
                .onKeyPress(.escape) {
                    guard !searchQuery.isEmpty else { return .ignored }
                    searchQuery = ""
                    return .handled
                }
            if !searchQuery.isEmpty {
                Button {
                    searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12 * scale))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Clear Search"))
            } else {
                Text("⌘F")
                    .font(.system(size: 10.5 * scale, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 10 * scale)
        .frame(maxWidth: 360 * scale)
        .frame(height: 28 * scale)
        .openFindGlassCapsule()
        .accessibilityIdentifier("OpenFind.settings.search")
    }

    private var settingsSearchResultsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if searchMatches.isEmpty {
                    Text(L("No matching settings"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 4)
                } else {
                    ForEach(searchMatches) { item in
                        Button {
                            jump(to: item)
                        } label: {
                            HStack(spacing: 6) {
                                Text(item.localizedTitle)
                                    .font(.callout.weight(.medium))
                                Text(item.pane.label)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.secondary.opacity(0.14), in: Capsule())
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color(nsColor: .controlBackgroundColor), in: Capsule())
                            .overlay(
                                Capsule().strokeBorder(Color.secondary.opacity(0.22), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 10)
        }
    }

    private func jump(to item: SettingsSearchItem) {
        selectedPane.wrappedValue = item.pane
        searchQuery = ""
        isSearchFocused = false
    }

    @ViewBuilder private func settingsPage(_ pane: SettingsPane) -> some View {
        switch pane {
        case .search: searchSettings
        case .clipboard: clipboardSettings
        case .keepAwake: awakeSettings
        case .triggers: triggerSettings
        case .driveAlive: driveAliveSettings
        case .keyboardCleaning: keyboardCleaningSettings
        }
    }

    private var searchSettings: some View {
        Form {
            ConfigurationSettingsSection(controller: configurationSync)
            Section {
                Picker(L("Interface Size"), selection: interfaceSize) {
                    ForEach(OpenFindInterfaceSize.allCases) { size in
                        Label(size.localizedName, systemImage: size.systemImage)
                            .tag(size)
                    }
                }
                .pickerStyle(.segmented)

                Button(L("Show Welcome Guide")) {
                    AppDelegate.shared?.showWelcomeGuide(nil)
                }
            } header: {
                Text(L("Appearance"))
            } footer: {
                Text(L("Interface Size Help"))
            }

            Section(header: Text(L("Durable Defaults"))) {
                Picker(L("Default Target"), selection: $viewModel.options.target) {
                    Text(L("Name")).tag(SearchTarget.name)
                    Text(L("Contents")).tag(SearchTarget.content)
                    Text(L("Name or Contents")).tag(SearchTarget.both)
                }

                Picker(L("Default Match Mode"), selection: $viewModel.options.matchMode) {
                    Text(L("Contains")).tag(MatchMode.substring)
                    Text(L("Fuzzy Names")).tag(MatchMode.fuzzy)
                    Text(L("Whole Word")).tag(MatchMode.wholeWord)
                    Text(L("Wildcard")).tag(MatchMode.wildcard)
                    Text(L("Regular Expression")).tag(MatchMode.regex)
                }

                Toggle(L("Case Sensitive"), isOn: $viewModel.options.caseSensitive)
                Toggle(L("Include Hidden Files"), isOn: $viewModel.options.includeHidden)
                Toggle(L("Search Inside Packages"), isOn: $viewModel.options.includePackages)
            }

            Section {
                Picker(L("Max Content File Size (MB)"), selection: sizeBinding) {
                    ForEach([1, 5, 16, 50, 100, 256, 512], id: \.self) { mb in
                        Text("\(mb) MB").tag(mb)
                    }
                    Text(L("1 GB")).tag(1_024)
                    Text(L("No Limit")).tag(0)
                }
            } footer: {
                Text(L("Content Size Limit Help"))
            }

            Section {
                Picker(L("Content Acceleration Cache"), selection: contentIndexSizeBinding) {
                    ForEach([1, 2, 4, 8, 16], id: \.self) { gb in
                        Text("\(gb) GB").tag(gb)
                    }
                    Text(L("No Limit")).tag(0)
                }
            } footer: {
                Text(L("Content Acceleration Cache Help"))
            }

            Section {
                Toggle(L("Use Local Open History"), isOn: $viewModel.options.useFrequencyRanking)

                Button(role: .destructive) {
                    SearchUsageStore.shared.clear()
                    localUsageRecordCount = 0
                } label: {
                    HStack {
                        Text(L("Clear Local Usage"))
                        Spacer()
                        Text(String(
                            format: L("Local Usage Count Format"),
                            Int64(localUsageRecordCount)
                        ))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                .disabled(localUsageRecordCount == 0)
            } header: {
                Text(L("Local Ranking"))
            } footer: {
                Text(L("Local Ranking Help"))
            }

            Section(header: Text(L("Keyboard"))) {
                Toggle(L("Global Shortcut"), isOn: globalHotKeyBinding)

                Picker(L("Quick Search Trigger"), selection: Binding(
                    get: { globalHotKey.trigger },
                    set: { globalHotKey.setTrigger($0) }
                )) {
                    Text(L("Shortcut Combination")).tag(GlobalHotKeyController.Trigger.shortcut)
                    Text(L("Double Control")).tag(GlobalHotKeyController.Trigger.doubleControl)
                }

                LabeledContent(L("Quick Search")) {
                    HStack(spacing: 6) {
                        ShortcutRecorder(
                            shortcut: globalHotKey.shortcut,
                            prompt: L("Press Shortcut"),
                            accessibilityLabel: L("Quick Search"),
                            displayOverride: globalHotKey.displayText,
                            onDoubleControl: { globalHotKey.setTrigger(.doubleControl) }
                        ) { shortcut in
                            globalHotKey.setShortcut(shortcut)
                        }
                        .frame(width: 132)

                        if globalHotKey.shortcut != .defaultValue || globalHotKey.trigger != .shortcut {
                            Button {
                                globalHotKey.resetShortcut()
                            } label: {
                                Image(systemName: "arrow.counterclockwise")
                            }
                            .buttonStyle(.borderless)
                            .help(L("Restore Default Shortcut"))
                            .accessibilityLabel(L("Restore Default Shortcut"))
                        }
                    }
                }

                Label(L("Quick Search Shortcut Help"), systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                switch globalHotKey.registrationState {
                case .disabled:
                    EmptyView()
                case .registered:
                    Label(L("Registered"), systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                case .conflict:
                    Label(L("Shortcut Conflicts"), systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                case .failed:
                    Label(L("Shortcut Unavailable"), systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                case .permissionRequired:
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("Double Control Permission Help"))
                        Button(L("Open Accessibility Settings")) { AccessibilityPermission.openSettings() }
                    }
                    .font(.footnote)
                }

                if let conflictMessage = globalHotKey.lastShortcutConflictMessage,
                   !isRegistrationShowingConflictOrFailure {
                    Label(conflictMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }

                Text(L("Quick Search Recording Help"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            TerminalCommandSettingsSection()

            Section {
                Button(L("Clear Recent Searches"), role: .destructive) {
                    viewModel.clearRecentSearches()
                }
            }
        }
        .formStyle(.grouped)
    }

    private var awakeSettings: some View {
        Form {
            AwakeSessionDefaultsSection(
                preferences: awakeSessionPreferences,
                closedDisplaySupported: awakeSession.closedDisplayModeSupported
            )
            AwakeAutomationSettingsSection(
                preferences: awakeSessionPreferences,
                launchAtLogin: launchAtLogin
            )
            AwakeNotificationSettingsSection(controller: awakeNotifications)
            AwakeStatisticsSettingsSection(controller: awakeStatistics)
            SessionActivitySettingsSection(
                preferences: awakeSessionPreferences,
                activity: sessionActivity
            )
            PowerProtectSettingsSection(
                controller: powerProtect,
                canUninstall: !awakeSession.requiresClosedDisplayRestoration
            )
            AwakeHotKeySettingsSection(controller: awakeHotKeys)
        }
        .formStyle(.grouped)
    }

    private var triggerSettings: some View {
        Form {
            TriggerSettingsSection(
                store: triggerStore,
                coordinator: triggerCoordinator,
                closedDisplaySupported: awakeSession.closedDisplayModeSupported
            )
        }
        .formStyle(.grouped)
    }

    private var driveAliveSettings: some View {
        Form {
            DriveAliveSettingsSection(store: driveAliveStore, controller: driveAlive)
        }
        .formStyle(.grouped)
    }

    private var clipboardSettings: some View {
        Form {
            ClipboardSettingsSection(store: clipboardStore, controller: clipboard)
        }
        .formStyle(.grouped)
    }

    private var keyboardCleaningSettings: some View {
        Form {
            KeyboardLockSettingsSection(controller: keyboardLock)
        }
        .formStyle(.grouped)
    }

    private var sizeBinding: Binding<Int> {
        Binding<Int>(
            get: { Int(viewModel.options.maxContentFileSize / (1024 * 1024)) },
            set: { viewModel.options.maxContentFileSize = Int64($0) * 1024 * 1024 }
        )
    }

    private var contentIndexSizeBinding: Binding<Int> {
        Binding<Int>(
            get: { Int(viewModel.options.maxContentIndexBytes / (1024 * 1024 * 1024)) },
            set: { viewModel.options.maxContentIndexBytes = Int64($0) * 1024 * 1024 * 1024 }
        )
    }

    private var isRegistrationShowingConflictOrFailure: Bool {
        switch globalHotKey.registrationState {
        case .conflict, .failed: return true
        default: return false
        }
    }

    private var globalHotKeyBinding: Binding<Bool> {
        Binding(
            get: { globalHotKey.isEnabled },
            set: { globalHotKey.setEnabled($0) }
        )
    }

    private var selectedPane: Binding<SettingsPane> {
        Binding(
            get: { SettingsPane.resolve(selectedPaneValue) },
            set: { selectedPaneValue = $0.rawValue }
        )
    }

    private var interfaceSize: Binding<OpenFindInterfaceSize> {
        Binding(
            get: { OpenFindInterfaceSize.resolve(interfaceSizeValue) },
            set: { interfaceSizeValue = $0.rawValue }
        )
    }
}
