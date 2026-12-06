import AppKit
import QuickLookThumbnailing
import SwiftUI

enum SearchPreviewHighlighter {
    private static let metadataPrefixes = [
        "ext:", "size:", "dm:", "dc:", "mtime:", "ctime:", "kind:", "type:", "tag:", "in:", "path:",
    ]

    static func terms(from query: String) -> [String] {
        var result: [String] = []
        var index = query.startIndex
        while index < query.endIndex {
            while index < query.endIndex, query[index].isWhitespace { index = query.index(after: index) }
            guard index < query.endIndex else { break }
            var token = ""
            var inQuotes = false
            while index < query.endIndex {
                let ch = query[index]
                if ch == "\"" {
                    inQuotes.toggle()
                } else if ch.isWhitespace && !inQuotes {
                    break
                } else {
                    token.append(ch)
                }
                index = query.index(after: index)
            }
            if token.isEmpty || token.hasPrefix("!") || token == "OR" || token == "|" { continue }
            let lower = token.lowercased()
            if metadataPrefixes.contains(where: { lower.hasPrefix($0) }) { continue }
            if lower.hasPrefix("content:") {
                token = String(token.dropFirst("content:".count))
            } else if lower.hasPrefix("name:") {
                token = String(token.dropFirst("name:".count))
            } else if lower.hasPrefix("regex:") {
                continue
            }
            let cleaned = token
                .replacingOccurrences(of: "*", with: "")
                .replacingOccurrences(of: "?", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty { result.append(cleaned) }
        }
        return Array(Set(result)).sorted { $0.count > $1.count }
    }

    static func excerpt(from text: String, terms: [String], maxLength: Int = 1_000) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxLength else { return trimmed }
        var matchIndex: String.Index?
        for term in terms {
            if let range = trimmed.range(of: term, options: [.caseInsensitive, .diacriticInsensitive]) {
                if matchIndex == nil || range.lowerBound < matchIndex! {
                    matchIndex = range.lowerBound
                }
            }
        }
        let start: String.Index
        if let matchIndex {
            let lead = trimmed.distance(from: trimmed.startIndex, to: matchIndex)
            let offset = max(0, lead - maxLength / 4)
            start = trimmed.index(trimmed.startIndex, offsetBy: offset)
        } else {
            start = trimmed.startIndex
        }
        let end = trimmed.index(start, offsetBy: maxLength, limitedBy: trimmed.endIndex) ?? trimmed.endIndex
        var slice = String(trimmed[start..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        if start > trimmed.startIndex { slice = "…" + slice }
        if end < trimmed.endIndex { slice += "…" }
        return slice
    }

    static func attributedExcerpt(from text: String, query: String, fontSize: CGFloat = 12) -> AttributedString {
        let searchTerms = terms(from: query)
        let snippet = excerpt(from: text, terms: searchTerms)
        var attributed = AttributedString(snippet)
        attributed.font = .system(size: fontSize)
        attributed.foregroundColor = .primary
        for term in searchTerms {
            var searchStart = snippet.startIndex
            while searchStart < snippet.endIndex,
                  let range = snippet.range(
                      of: term,
                      options: [.caseInsensitive, .diacriticInsensitive],
                      range: searchStart..<snippet.endIndex
                  ) {
                if let attrRange = Range(range, in: attributed) {
                    attributed[attrRange].backgroundColor = Color.accentColor.opacity(0.24)
                    attributed[attrRange].font = .system(size: fontSize, weight: .semibold)
                }
                searchStart = range.upperBound
            }
        }
        return attributed
    }
}

struct SearchResultPreviewPane: View {
    let result: SearchResult?
    let selectedCount: Int
    let query: String
    let metadataAvailable: Bool
    let onQuickLook: ([URL]) -> Void

    @Environment(\.openFindInterfaceSize) private var interfaceSize
    @State private var thumbnail: NSImage?
    @State private var kindLabel = ""
    @State private var finderTags: [String] = []
    @State private var excerptText: String?

    var body: some View {
        Group {
            if let result {
                inspectorContent(for: result)
            } else {
                ContentUnavailableView(
                    L("No Selection"),
                    systemImage: "sidebar.right",
                    description: Text(L("Select a search result to inspect details and matching text."))
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .task(id: PreviewTaskKey(resultID: result?.id, query: query)) {
            await loadPreview(for: result)
        }
    }

    private func inspectorContent(for result: SearchResult) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14 * interfaceSize.scale) {
                if selectedCount > 1 {
                    Text(String(format: L("%lld items selected"), Int64(selectedCount)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }

                previewHeader(for: result)
                actionBar(for: result)
                Divider()
                metadataSection(for: result)

                if let excerpt = excerptText ?? result.contentPreview, !excerpt.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("Content Preview"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(SearchPreviewHighlighter.attributedExcerpt(
                            from: excerpt,
                            query: query,
                            fontSize: 12 * interfaceSize.scale
                        ))
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(
                            Color(nsColor: .controlBackgroundColor),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.secondary.opacity(0.16), lineWidth: 1)
                        )
                    }
                }
            }
            .padding(16 * interfaceSize.scale)
        }
    }

    private func previewHeader(for result: SearchResult) -> some View {
        VStack(alignment: .center, spacing: 10) {
            let previewImage = thumbnail ?? NSWorkspace.shared.icon(forFile: result.path)
            Image(nsImage: previewImage)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(maxWidth: 180, maxHeight: 120)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .frame(maxWidth: .infinity)

            Text(result.name)
                .font(.headline)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity)
        }
    }

    private func actionBar(for result: SearchResult) -> some View {
        HStack(spacing: 6) {
            previewActionButton(L("Open"), systemImage: "arrow.up.forward.app") {
                FileActions.open(result.url)
            }
            previewActionButton(L("Quick Look"), systemImage: "eye") {
                onQuickLook([result.url])
            }
            previewActionButton(L("Reveal in Finder"), systemImage: "folder") {
                FileActions.revealInFinder([result.url])
            }
            previewActionButton(L("Manage in File Browser"), systemImage: "macwindow") {
                FileBrowserController.shared.show(
                    location: result.isDirectory ? result.url : result.url.deletingLastPathComponent(),
                    selected: [result.url]
                )
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func previewActionButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .frame(maxWidth: .infinity, minHeight: 24)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .help(title)
        .accessibilityLabel(title)
    }

    private func metadataSection(for result: SearchResult) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !kindLabel.isEmpty {
                metadataRow(L("Kind"), value: kindLabel)
            }
            metadataRow(
                L("Size"),
                value: ResultMetadataDisplay.sizeText(for: result, metadataAvailable: metadataAvailable)
            )
            if ResultMetadataDisplay.showsDates(metadataAvailable: metadataAvailable) {
                metadataRow(
                    L("Date Modified"),
                    value: result.modified.formatted(date: .abbreviated, time: .shortened)
                )
                metadataRow(
                    L("Date Created"),
                    value: result.created.formatted(date: .abbreviated, time: .shortened)
                )
            }
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Location"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text((result.path as NSString).abbreviatingWithTildeInPath)
                        .font(.caption)
                        .textSelection(.enabled)
                        .lineLimit(3)
                }
                Spacer(minLength: 4)
                Button {
                    FileActions.copyPaths([result.url])
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .help(L("Copy Path"))
                .accessibilityLabel(L("Copy Path"))
            }
            if !finderTags.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Tags"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        ForEach(finderTags.prefix(6), id: \.self) { tag in
                            Text(tag)
                                .font(.caption2)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.secondary.opacity(0.14), in: Capsule())
                        }
                    }
                }
            }
        }
    }

    private func metadataRow(_ label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 84, alignment: .leading)
            Text(value)
                .font(.caption)
                .monospacedDigit()
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func loadPreview(for result: SearchResult?) async {
        thumbnail = nil
        kindLabel = ""
        finderTags = []
        excerptText = nil
        guard let result else { return }
        let url = result.url
        let isDirectory = result.isDirectory
        let name = result.name
        let scale = NSScreen.main?.backingScaleFactor ?? 2
        async let thumbImage = Self.generateThumbnail(for: url, scale: scale)
        async let details = Task.detached(priority: .utility) { () -> (String, [String], String?) in
            let values = try? url.resourceValues(forKeys: [.localizedTypeDescriptionKey, .tagNamesKey])
            let kind = values?.localizedTypeDescription ?? ""
            let tags = values?.tagNames ?? []
            var snippet: String?
            if !Task.isCancelled, (!isDirectory || DocumentTextExtractor.isContentBearingDirectory(name: name)) {
                snippet = DocumentTextExtractor.extract(
                    from: url,
                    maxFileSize: 512 * 1_024,
                    allowOCR: false
                )?.text
            }
            return (kind, tags, snippet)
        }.value

        let (cgImage, info) = await (thumbImage, details)
        guard !Task.isCancelled else { return }
        if let cgImage {
            thumbnail = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
        }
        kindLabel = info.0
        finderTags = info.1
        excerptText = info.2
    }

    private static func generateThumbnail(for url: URL, scale: CGFloat) async -> CGImage? {
        await withCheckedContinuation { continuation in
            let request = QLThumbnailGenerator.Request(
                fileAt: url,
                size: CGSize(width: 240, height: 160),
                scale: scale,
                representationTypes: .thumbnail
            )
            QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { representation, _ in
                continuation.resume(returning: representation?.cgImage)
            }
        }
    }
}

private struct PreviewTaskKey: Equatable {
    let resultID: SearchResult.ID?
    let query: String
}
