import Foundation
import Vision

protocol ClipboardImageTextRecognizing: Sendable {
    func recognizeText(in imageData: Data) async -> String?
}

struct VisionClipboardImageTextRecognizer: ClipboardImageTextRecognizing {
    func recognizeText(in imageData: Data) async -> String? {
        await Task.detached(priority: .utility) {
            autoreleasepool {
                guard !Task.isCancelled else { return nil }
                // Use `.accurate` directly so screenshots mixing Latin/digits
                // with CJK text are never short-circuited by `.fast`, which
                // cannot recognize Chinese characters and returns garbled Latin.
                return recognizedText(in: imageData, level: .accurate)
            }
        }.value
    }

    private func recognizedText(
        in imageData: Data,
        level: VNRequestTextRecognitionLevel
    ) -> String? {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = level
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        if let supported = try? request.supportedRecognitionLanguages() {
            // Vision permits Chinese to be paired with English, but no other languages.
            let languages = ["zh-Hans", "zh-Hant", "en-US"].filter(supported.contains)
            if !languages.isEmpty { request.recognitionLanguages = languages }
        }

        let handler = VNImageRequestHandler(data: imageData, options: [:])
        guard (try? handler.perform([request])) != nil else { return nil }
        guard !Task.isCancelled else { return nil }
        let lines = (request.results ?? []).compactMap { observation in
            observation.topCandidates(1).first?.string
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty }
        guard !lines.isEmpty else { return nil }
        return String(lines.joined(separator: "\n").prefix(20_000))
    }
}
