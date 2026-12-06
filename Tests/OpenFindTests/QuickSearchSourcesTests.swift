import AppKit
import Contacts
import Testing
@testable import OpenFind

@Suite("Quick Search Source Integration", .serialized)
struct QuickSearchSourcesTests {
    @Test func readsActualBrowserRootStructuresAndDeduplicatesAcrossProfiles() throws {
        let root = try fixtureDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let safari: [String: Any] = ["Children": [["Title": "com.apple.ReadingList", "Children": [
            ["WebBookmarkType": "WebBookmarkTypeLeaf", "URIDictionary": ["title": "中文文档"], "URLString": "https://example.com/docs"]
        ]]]]
        let chrome: [String: Any] = ["roots": ["bookmark_bar": ["type": "folder", "name": "Work", "children": [
            ["type": "url", "name": "Duplicate", "url": "https://example.com/docs"],
            ["type": "url", "name": "Swift Manual", "url": "https://example.org/swift"],
            ["type": "url", "name": "Unsafe", "url": "javascript:alert(1)"]
        ]]]]
        let safariURL = root.appendingPathComponent("Bookmarks.plist")
        try PropertyListSerialization.data(fromPropertyList: safari, format: .binary, options: 0).write(to: safariURL)
        let profile = root.appendingPathComponent("Profile 1")
        try FileManager.default.createDirectory(at: profile, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: chrome).write(to: profile.appendingPathComponent("Bookmarks"))
        let snapshot = BookmarkSearchIndex.discover(safariURL: safariURL, chromeRoots: [profile, profile])
        #expect(snapshot.records.count == 2)
        #expect(snapshot.records.first?.title == "中文文档")
        let chinese = BookmarkSearchIndex.search("zwwd", snapshot: snapshot, limit: 50)
        #expect(chinese.items.map(\.name) == ["中文文档"])
        #expect(chinese.items.first?.kind == .bookmark)
        #expect(BookmarkSearchIndex.search("swift", snapshot: snapshot, limit: 50).items.count == 1)
        #expect(BookmarkSearchIndex.search("", snapshot: snapshot, limit: 1).hasMore)
        try Data("broken".utf8).write(to: profile.appendingPathComponent("Bookmarks"))
        let damaged = BookmarkSearchIndex.discover(safariURL: safariURL, chromeRoots: [profile])
        #expect(damaged.records.count == 1 && damaged.message != nil)
    }

    @Test func contactsMatchCombinedNamesPinyinEmailAndPhoneWithoutReadingTheRealStore() {
        let contact = QuickContact(identifier: "fixture:ABPerson", name: "张三",
                                   emails: ["zhang@example.com"], phones: ["555-0100"], aliases: ["张三", "三张"])
        for query in ["张三", "zhangsan", "zs", "zhang@example.com", "555-0100"] {
            let response = ContactSearchIndex.search(query, contacts: [contact], limit: 50)
            #expect(response.items.count == 1)
            #expect(response.items.first?.action == .showContact(contact))
        }
        #expect(ContactSearchIndex.search("missing", contacts: [contact], limit: 50).items.isEmpty)
        #expect(contact.candidate.url.scheme == "openfind-contact")
        #expect(ContactSearchIndex.search("", contacts: [contact], limit: 1).items.count == 1)
    }

    @Test(arguments: ["sfl2", "sfl3", "sfl4"])
    func readsSystemRecentArchivesAndRetainsTheOpeningApplication(suffix: String) throws {
        let root = try fixtureDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let document = root.appendingPathComponent("Budget.txt")
        try Data("local fixture".utf8).write(to: document)
        let bookmark = try document.bookmarkData(options: .minimalBookmark)
        let archive: [String: Any] = ["items": [["Bookmark": bookmark], ["Bookmark": bookmark]], "properties": [:]]
        let data = try NSKeyedArchiver.archivedData(withRootObject: archive, requiringSecureCoding: true)
        let app = ApplicationSearchResult(url: URL(fileURLWithPath: "/Applications/Fixture.app"), name: "Fixture", bundleIdentifier: "test.Fixture")
        let directory = root.appendingPathComponent("com.apple.LSSharedFileList.ApplicationRecentDocuments")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: directory.appendingPathComponent("test.fixture." + suffix))
        let response = RecentDocumentsSearch.search("budget", application: app, root: root)
        #expect(response.items.map(\.name) == ["Budget.txt"])
        #expect(response.items.first?.action == .openWithApplication(app.url))
        #expect(RecentDocumentsSearch.search("none", application: app, root: root).items.isEmpty)
        #expect(RecentDocumentsSearch.search("", root: root).items.isEmpty)
        try data.write(to: root.appendingPathComponent("com.apple.LSSharedFileList.RecentDocuments." + suffix))
        #expect(RecentDocumentsSearch.search("", root: root).items.first?.action == .open)
        try FileManager.default.removeItem(at: document)
        #expect(RecentDocumentsSearch.search("", application: app, root: root).items.isEmpty)
    }

    @Test func invalidRecentArchiveReturnsAVisibleError() throws {
        let root = try fixtureDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try Data("not an archive".utf8).write(to: root.appendingPathComponent("com.apple.LSSharedFileList.RecentDocuments.sfl4"))
        let response = RecentDocumentsSearch.search("", root: root)
        #expect(response.items.isEmpty && response.message != nil)
    }

    @Test func navigationKeepsHiddenFilesPackagesExactPathsAndMoreThanFiftyReachable() throws {
        let root = try fixtureDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Normal Folder"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Fixture.app"), withIntermediateDirectories: true)
        for i in 0..<61 { try Data().write(to: root.appendingPathComponent("File-\(i).txt")) }
        try Data().write(to: root.appendingPathComponent(".hidden"))
        try Data().write(to: root.appendingPathComponent("File-1.txt.backup"))
        let first = QuickPathSearch.search(root.path + "/", limit: 50)
        #expect(first.hasMore && first.items.count == 50)
        let all = QuickPathSearch.search(root.path + "/", limit: 100)
        #expect(!all.hasMore && all.items.count == 65)
        #expect(all.items.contains { $0.name == ".hidden" })
        #expect(all.items.first?.name == "Normal Folder")
        let package = try #require(all.items.first { $0.url.lastPathComponent == "Fixture.app" })
        #expect(!package.isDirectory)
        #expect(!QuickPathSearch.search(root.path + "/", limit: 100, includeHidden: false).items.contains { $0.name == ".hidden" })
        #expect(QuickPathSearch.search(root.path + "/File-1.txt").items.map(\.name) == ["File-1.txt"])
        #expect(QuickPathSearch.search(root.path + "/File-?.txt").items.count == 10)
        #expect(QuickPathSearch.parent(of: "/") == "/")
        #expect(QuickPathSearch.search(root.path + "/missing/folder/").message != nil)
    }

    @Test func webQueryEncodingCannotAddParametersOrFragments() throws {
        let term = "a &b=2 + 中文 #part ?next=1"
        for item in WebSearchIndex.results(for: term) {
            let components = try #require(URLComponents(url: item.url, resolvingAgainstBaseURL: false))
            #expect(components.queryItems?.count == 1)
            #expect(components.queryItems?.first?.value == term)
            #expect(components.fragment == nil)
        }
        #expect(WebSearchIndex.directURL("https://example.com/path?q=a") != nil)
        #expect(WebSearchIndex.directURL("https://") == nil)
        #expect(WebSearchIndex.directURL("file:///tmp/file") == nil)
        #expect(WebSearchIndex.directURL("javascript:alert(1)") == nil)
    }

    @Test func arithmeticIsBoundedAndHandlesLargeNumbersAndInvalidInput() {
        for expression in ["", "1/0", "1%0", "1..2", "(1+2", "2+", "1 2", "unknown(0)", String(repeating: "(", count: 513)] {
            #expect(QuickCalculator.evaluate(expression) == nil)
        }
        #expect(QuickCalculator.evaluate("9999999999999999999999999") != nil)
        #expect(QuickCalculator.evaluate("-(-4)+2.5*2") == "9")
        #expect(QuickCalculator.evaluate("10 % 3") == "1")
        #expect(QuickCalculator.evaluate(" 2 + 3 ") == "5")
        #expect(QuickDictionary.definition(for: "") == nil)
        #expect(QuickDictionary.definition(for: String(repeating: "a", count: 121)) == nil)
    }

    @Test func calculatorSupportsScientificFunctionsExponentsPercentagesAndBases() {
        #expect(QuickCalculator.evaluate("2^10") == "1024")
        #expect(QuickCalculator.evaluate("2**10") == "1024")
        #expect(QuickCalculator.evaluate("2^3^2") == "512")
        #expect(QuickCalculator.evaluate("-2^2") == "-4")
        #expect(QuickCalculator.evaluate("(-2)^2") == "4")
        #expect(QuickCalculator.evaluate("2^-3") == "0.125")
        #expect(QuickCalculator.evaluate("100 × 3") == "300")
        #expect(QuickCalculator.evaluate("10 ÷ 4") == "2.5")
        #expect(QuickCalculator.evaluate("（2＋3）×4") == "20")
        #expect(QuickCalculator.evaluate("10 − 3") == "7")
        #expect(QuickCalculator.evaluate("20%") == "0.2")
        #expect(QuickCalculator.evaluate("200 * 15%") == "30")
        #expect(QuickCalculator.evaluate("15% + 25%") == "0.4")
        #expect(QuickCalculator.evaluate("sqrt(16)") == "4")
        #expect(QuickCalculator.evaluate("sin(0)") == "0")
        #expect(QuickCalculator.evaluate("cos(0)") == "1")
        #expect(QuickCalculator.evaluate("abs(-42)") == "42")
        #expect(QuickCalculator.evaluate("log2(1024)") == "10")
        #expect(QuickCalculator.evaluate("log(1000)") == "3")
        #expect(QuickCalculator.evaluate("pow(3, 4)") == "81")
        #expect(QuickCalculator.evaluate("max(3, 9, 5)") == "9")
        #expect(QuickCalculator.evaluate("min(3, 9, 5)") == "3")
        #expect(QuickCalculator.evaluate("round(pi)") == "3")
        #expect(QuickCalculator.evaluate("floor(3.9)") == "3")
        #expect(QuickCalculator.evaluate("ceil(3.1)") == "4")
        #expect(QuickCalculator.evaluate("sqrt(-1)") == nil)
        #expect(QuickCalculator.evaluate("ln(0)") == nil)
        #expect(QuickCalculator.evaluate("0xff") == "255")
        #expect(QuickCalculator.evaluate("0b1010") == "10")
        #expect(QuickCalculator.evaluate("0o77") == "63")
        #expect(QuickCalculator.evaluate("255 in hex") == "0xFF")
        #expect(QuickCalculator.evaluate("0xff to dec") == "255")
        #expect(QuickCalculator.evaluate("10 in bin") == "0b1010")
        #expect(QuickCalculator.evaluate("63 in oct") == "0o77")
        #expect(QuickCalculator.evaluate("1.5 in hex") == nil)
        let tooDeep = String(repeating: "(", count: 80) + "1" + String(repeating: ")", count: 80)
        #expect(QuickCalculator.evaluate(tooDeep) == nil)

        #expect(QuickCalculator.shouldEvaluateInCombinedSearch("2^10"))
        #expect(QuickCalculator.shouldEvaluateInCombinedSearch("sqrt(16)"))
        #expect(QuickCalculator.shouldEvaluateInCombinedSearch("0xff"))
        #expect(QuickCalculator.shouldEvaluateInCombinedSearch("255 in hex"))
        #expect(QuickCalculator.shouldEvaluateInCombinedSearch("100 × 3"))
        #expect(QuickCalculator.shouldEvaluateInCombinedSearch("20%"))
        #expect(!QuickCalculator.shouldEvaluateInCombinedSearch("2026"))
        #expect(!QuickCalculator.shouldEvaluateInCombinedSearch("pi"))
        #expect(!QuickCalculator.shouldEvaluateInCombinedSearch("e"))
        #expect(!QuickCalculator.shouldEvaluateInCombinedSearch("notes"))
    }

    @Test func commandsPreserveApplicationNamesAndQuotedFullSearchTerms() throws {
        for name in ["Contacts", "Dictionary", "Settings", "Calculator", "Recent"] {
            #expect(QuickSearchCommand.parse(name).mode == .combined)
        }
        #expect(QuickSearchCommand.parse("contacts ").mode == .contacts)
        #expect(QuickSearchCommand.parse("bm ").mode == .bookmarks)
        #expect(QuickSearchCommand.parse(" report").mode == .open)
        let term = #"a\b "quoted" text"#
        let command = QuickSearchCommand.parse("in " + term)
        let plan = SearchQueryPlan.parse(command.fullSearchQuery)
        #expect(plan.explicitContentTerms == [term])
        let path = QuickSearchCommand.parse("/tmp/Folder With Spaces/*.txt")
        _ = try SearchQueryPlan.parse(path.fullSearchQuery).compile(options: .init())
        #expect(path.fullSearchQuery.contains("parent:\"/tmp/Folder With Spaces\""))
    }

    private func fixtureDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Launcher-Fixture-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
