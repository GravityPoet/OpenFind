import Foundation

enum SettingsPane: String, CaseIterable, Identifiable {
    case search
    case keepAwake
    case triggers
    case driveAlive
    case clipboard
    case keyboardCleaning

    static let persistenceKey = "OpenFind.settings.selectedPaneV1"
    static let navigationOrder: [Self] = [
        .search, .clipboard, .keepAwake, .triggers, .driveAlive, .keyboardCleaning,
    ]

    var id: Self { self }

    var label: String {
        switch self {
        case .search: L("Search")
        case .clipboard: L("Clipboard History")
        case .keepAwake: L("Keep Awake")
        case .triggers: L("Triggers")
        case .driveAlive: L("Drive Alive")
        case .keyboardCleaning: L("Keyboard Cleaning")
        }
    }

    static func resolve(_ persistedValue: String) -> Self {
        Self(rawValue: persistedValue) ?? .search
    }
}

struct SettingsSearchItem: Identifiable, Hashable, Sendable {
    let id: String
    let pane: SettingsPane
    let titleKey: String
    let keywords: [String]

    var localizedTitle: String { L(String.LocalizationValue(titleKey)) }
}

enum SettingsSearchIndex {
    static let items: [SettingsSearchItem] = [
        SettingsSearchItem(
            id: "search.sync", pane: .search, titleKey: "Configuration Sync",
            keywords: ["sync", "icloud", "backup", "export", "import", "同步", "配置同步", "配置", "备份", "导出", "导入"]
        ),
        SettingsSearchItem(
            id: "search.appearance", pane: .search, titleKey: "Interface Size",
            keywords: ["appearance", "size", "compact", "large", "font", "scale", "welcome", "外观", "界面大小", "界面尺寸", "紧凑", "大号", "缩放", "欢迎指南"]
        ),
        SettingsSearchItem(
            id: "search.defaults", pane: .search, titleKey: "Durable Defaults",
            keywords: ["target", "match", "regex", "fuzzy", "hidden", "package", "content", "cache", "搜索", "默认设置", "正则", "模糊搜索", "隐藏文件", "内容缓存", "文件大小"]
        ),
        SettingsSearchItem(
            id: "search.ranking", pane: .search, titleKey: "Local Ranking",
            keywords: ["ranking", "frequency", "usage", "history", "recent", "本地排序", "频率", "打开记录", "最近搜索"]
        ),
        SettingsSearchItem(
            id: "search.shortcut", pane: .search, titleKey: "Global Shortcut",
            keywords: ["hotkey", "shortcut", "quick search", "double control", "keyboard", "全局快捷键", "快捷键", "双击", "快速搜索"]
        ),
        SettingsSearchItem(
            id: "search.terminal", pane: .search, titleKey: "Terminal",
            keywords: ["terminal", "ghostty", "iterm", "iterm2", "shell", "command", "prefix", "终端", "终端命令", "命令行", "前缀"]
        ),
        SettingsSearchItem(
            id: "clipboard.history", pane: .clipboard, titleKey: "Clipboard History",
            keywords: ["clipboard", "paste", "copy", "ocr", "image", "retention", "exclude", "ignore", "encrypt", "pin", "剪贴板历史", "剪贴板", "粘贴", "复制", "图片识别", "文字识别", "保留天数", "忽略应用", "加密", "固定"]
        ),
        SettingsSearchItem(
            id: "keepAwake.session", pane: .keepAwake, titleKey: "Keep Awake",
            keywords: ["awake", "sleep", "caffeine", "clamshell", "closed display", "battery", "power", "launch at login", "notification", "statistics", "防休眠", "合盖防休眠", "合盖", "电量保护", "开机启动", "通知", "统计"]
        ),
        SettingsSearchItem(
            id: "triggers.rules", pane: .triggers, titleKey: "Triggers",
            keywords: ["trigger", "automation", "rule", "schedule", "app", "wifi", "network", "ac power", "触发器", "自动触发", "自动化", "规则", "定时", "应用", "电源"]
        ),
        SettingsSearchItem(
            id: "driveAlive.drives", pane: .driveAlive, titleKey: "Drive Alive",
            keywords: ["drive", "disk", "external", "usb", "hdd", "ssd", "heartbeat", "idle", "volume", "硬盘保活", "外接硬盘", "外接磁盘", "移动硬盘", "硬盘", "心跳", "休眠"]
        ),
        SettingsSearchItem(
            id: "keyboardCleaning.lock", pane: .keyboardCleaning, titleKey: "Keyboard Cleaning",
            keywords: ["keyboard", "clean", "lock", "wipe", "block", "unlock", "键盘清洁", "键盘锁", "锁定键盘", "擦拭", "解锁"]
        ),
    ]

    static func matches(for rawQuery: String) -> [SettingsSearchItem] {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return [] }
        let tokens = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !tokens.isEmpty else { return [] }

        return items.compactMap { item -> (SettingsSearchItem, Int)? in
            let title = item.localizedTitle.lowercased()
            let paneLabel = item.pane.label.lowercased()
            let haystack = [title, paneLabel] + item.keywords.map { $0.lowercased() }
            var score = 0
            for token in tokens {
                if title.hasPrefix(token) || paneLabel.hasPrefix(token) {
                    score += 3
                } else if title.contains(token) || paneLabel.contains(token) {
                    score += 2
                } else if haystack.contains(where: { $0.hasPrefix(token) }) {
                    score += 2
                } else if haystack.contains(where: { $0.contains(token) }) {
                    score += 1
                } else {
                    return nil
                }
            }
            return (item, score)
        }
        .sorted { lhs, rhs in
            if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
            return lhs.0.id < rhs.0.id
        }
        .map(\.0)
    }
}
