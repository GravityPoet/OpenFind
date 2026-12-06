import Foundation
import OpenFindBrowser
import Testing
@testable import OpenFind

@Suite("Browser Search Adapter and Query Predicate Tests", .serialized)
struct BrowserSearchAdapterTests {
    @Test func datePredicateParsesRelativeAgeDurations() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let fiveDaysAgo = now.addingTimeInterval(-5 * 86_400)
        let fortyFiveDaysAgo = now.addingTimeInterval(-45 * 86_400)

        let recent = try #require(DatePredicate.parse("<30d", now: now))
        #expect(recent.matches(fiveDaysAgo))
        #expect(!recent.matches(fortyFiveDaysAgo))

        let older = try #require(DatePredicate.parse(">30d", now: now))
        #expect(!older.matches(fiveDaysAgo))
        #expect(older.matches(fortyFiveDaysAgo))

        let lastWeek = try #require(DatePredicate.parse("past7d", now: now))
        #expect(lastWeek.matches(fiveDaysAgo))
        #expect(!lastWeek.matches(fortyFiveDaysAgo))
    }

    @Test func sizePredicateRejectsOverflowWithoutTrapping() {
        #expect(SizePredicate.parse(">999999999999pb") == nil)
        #expect(SizePredicate.parse("999999999999999999999gb") == nil)
        #expect(SizePredicate.parse(">10mb") != nil)
    }

    @Test func recentsQueryFindsRecentFilesAndWakesColdIndex() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("OpenFind-BrowserAdapter-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let recentFile = root.appendingPathComponent("RecentBrief.txt")
        let oldFile = root.appendingPathComponent("ArchivedBrief.txt")
        try Data("recent".utf8).write(to: recentFile)
        try Data("old".utf8).write(to: oldFile)
        let sixtyDaysAgo = Date().addingTimeInterval(-60 * 86_400)
        try FileManager.default.setAttributes(
            [.modificationDate: sixtyDaysAgo],
            ofItemAtPath: oldFile.path
        )

        let store = SearchIndexStore(
            persistenceURL: root.appendingPathComponent("index.bin")
        )
        let request = BrowserSearchRequest(
            query: "mtime:<30d kind:file",
            scope: root.path,
            limit: 100
        )
        let reply = try await BrowserSearchAdapter.search(
            request,
            store: store,
            scopes: [root]
        )

        #expect(reply.ok)
        let paths = Set((reply.hits ?? []).map(\.path))
        #expect(paths.contains(recentFile.standardizedFileURL.path))
        #expect(!paths.contains(oldFile.standardizedFileURL.path))
    }

    @Test func invalidQueryReturnsCleanFailureReply() async throws {
        let request = BrowserSearchRequest(
            query: "\"unclosed quote",
            limit: 50
        )
        let reply = try await BrowserSearchAdapter.search(
            request,
            store: SearchIndexStore(persistenceURL: nil),
            scopes: []
        )

        #expect(!reply.ok)
        #expect(reply.error?.isEmpty == false)
    }

    @Test func previewHighlighterExtractsTermsAndCentersLongExcerptOnMatch() {
        let terms = SearchPreviewHighlighter.terms(from: "ext:md content:\"Q4 budget\" !draft alpha*")
        #expect(Set(terms) == ["Q4 budget", "alpha"])

        let prefix = String(repeating: "context ", count: 160)
        let suffix = String(repeating: "tail ", count: 160)
        let fullText = prefix + "Approved Q4 budget target" + suffix
        let excerpt = SearchPreviewHighlighter.excerpt(from: fullText, terms: terms, maxLength: 160)
        #expect(excerpt.contains("Q4 budget"))
        #expect(excerpt.hasPrefix("…"))
        #expect(excerpt.hasSuffix("…"))

        let attributed = SearchPreviewHighlighter.attributedExcerpt(
            from: "Approved Q4 budget target",
            query: "content:\"Q4 budget\""
        )
        #expect(String(attributed.characters) == "Approved Q4 budget target")
        let highlightedRuns = attributed.runs.filter { $0.backgroundColor != nil }
        #expect(!highlightedRuns.isEmpty)
    }

    @Test func clipboardFileEntryDetectsDeletedFiles() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("OpenFind-ClipMissing-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let fileURL = tempDir.appendingPathComponent("report.txt")
        try Data("hello".utf8).write(to: fileURL)
        let entry = ClipboardEntry(
            previewText: "report.txt",
            kind: .file,
            representations: ["public.file-url": fileURL.dataRepresentation]
        )
        #expect(!entry.hasMissingFiles)
        try FileManager.default.removeItem(at: fileURL)
        #expect(entry.hasMissingFiles)
    }
}
