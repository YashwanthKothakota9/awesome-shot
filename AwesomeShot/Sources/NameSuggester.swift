import AppKit
import Vision
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Suggests descriptive names for a screenshot from what is actually in it.
/// 1. Reads the text in the image with on-device OCR (Vision).
/// 2. If Apple Intelligence is available, asks the on-device model for short, human names.
/// 3. Otherwise picks the most title-like line of text.
/// Everything runs locally: no network, no API keys.
enum NameSuggester {

    static func suggest(for url: URL, frontAppName: String?) async -> [String] {
        let lines = await recognizeText(in: url)
        var names: [String] = []
        if let ai = await aiNames(lines: lines, app: frontAppName) { names += ai }
        names += heuristicNames(lines: lines, app: frontAppName)
        var unique: [String] = []
        for n in names.map(clean) where !n.isEmpty && !unique.contains(where: { $0.caseInsensitiveCompare(n) == .orderedSame }) {
            unique.append(n)
        }
        return Array(unique.prefix(4))
    }

    /// True when the on-device Apple Intelligence model can be used.
    static var aiAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    // MARK: - OCR

    struct TextLine { let text: String; let height: CGFloat }

    private static func recognizeText(in url: URL) async -> [TextLine] {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                guard let cg = downscaled(url, maxPixels: 1800) else { cont.resume(returning: []); return }
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                let handler = VNImageRequestHandler(cgImage: cg, options: [:])
                try? handler.perform([request])
                let isFullScreen = (NSScreen.screens.contains { abs($0.frame.width / $0.frame.height - CGFloat(cg.width) / CGFloat(cg.height)) < 0.02 })
                // Reading order (top to bottom); skip the menu bar strip of full-screen captures.
                let obs = (request.results ?? [])
                    .filter { !isFullScreen || $0.boundingBox.minY < 0.965 }
                    .sorted { $0.boundingBox.maxY > $1.boundingBox.maxY }
                let lines = obs.compactMap { o -> TextLine? in
                    guard let t = o.topCandidates(1).first, t.confidence > 0.4 else { return nil }
                    let s = t.string.trimmingCharacters(in: .whitespacesAndNewlines)
                    return s.count >= 3 ? TextLine(text: s, height: o.boundingBox.height) : nil
                }
                cont.resume(returning: Array(lines.prefix(80)))
            }
        }
    }

    private static func downscaled(_ url: URL, maxPixels: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceThumbnailMaxPixelSize: maxPixels,
                                     kCGImageSourceCreateThumbnailWithTransform: true]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }

    // MARK: - Apple Intelligence

    #if canImport(FoundationModels)
    @available(macOS 26.0, *)
    @Generable
    struct ScreenshotNames {
        @Guide(description: "Three short file names (2 to 6 words, Title Case, no dates, no file extension) describing what the screenshot shows", .count(3))
        var names: [String]
    }
    #endif

    private static func aiNames(lines: [TextLine], app: String?) async -> [String]? {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            guard case .available = SystemLanguageModel.default.availability else { return nil }
            let text = lines.map(\.text).joined(separator: "\n").prefix(1500)
            guard !text.isEmpty || app != nil else { return nil }
            let session = LanguageModelSession(instructions: """
                You name screenshot files. Given the app that was in front and the text visible in the \
                screenshot, reply with short, specific, human-friendly names a person would type, like \
                "Stripe Invoice Settings" or "Flight Booking Confirmation". Never include dates or times.
                """)
            let prompt = "App: \(app ?? "unknown")\nVisible text:\n\(text)"
            do {
                let response = try await withTimeout(seconds: 6) {
                    try await session.respond(to: prompt, generating: ScreenshotNames.self)
                }
                return response?.content.names
            } catch {
                NSLog("Awesome Shot: AI naming failed: \(error)")
                return nil
            }
        }
        #endif
        return nil
    }

    // MARK: - Fallback

    private static let noise = try! NSRegularExpression(
        pattern: "^(mon|tue|wed|thu|fri|sat|sun)\\b|\\b(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)\\b|\\d{1,2}:\\d{2}|^(file|edit|view|go|window|help)$",
        options: [.caseInsensitive])

    /// Titles are usually the biggest text on screen, so prefer large lines of real words.
    private static func heuristicNames(lines: [TextLine], app: String?) -> [String] {
        let candidates = lines.filter { line in
            let t = line.text
            let words = t.split(separator: " ")
            let letters = t.filter(\.isLetter).count
            let range = NSRange(t.startIndex..., in: t)
            return (2...8).contains(words.count) && letters * 3 > t.count * 2 && !t.contains("http") && !t.contains("...") && !t.contains("…")
                && noise.firstMatch(in: t, range: range) == nil
        }
        let ranked = candidates.sorted { $0.height > $1.height }
        var out = ranked.prefix(2).map(\.text)
        if let best = out.first, let app { out.append("\(app) – \(best)") }
        return out
    }

    private static func clean(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        t = t.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: " -")
        return String(t.prefix(60))
    }

    private static func withTimeout<T: Sendable>(seconds: Double, _ op: @escaping @Sendable () async throws -> T) async throws -> T? {
        try await withThrowingTaskGroup(of: T?.self) { group in
            group.addTask { try await op() }
            group.addTask { try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)); return nil }
            let first = try await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }
}
