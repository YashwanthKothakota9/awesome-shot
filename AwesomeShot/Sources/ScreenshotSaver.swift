import AppKit

enum ScreenshotSaver {
    /// Turns whatever the user typed into a safe file name (no slashes or colons).
    static func sanitize(_ raw: String) -> String {
        var name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for bad in ["/", ":", "\\", "\0"] { name = name.replacingOccurrences(of: bad, with: "-") }
        while name.hasPrefix(".") { name.removeFirst() }
        return String(name.prefix(200))
    }

    /// Smart name suggestions for a new screenshot.
    static func suggestions(for url: URL, frontAppName: String?) -> [String] {
        let date = (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
        let day = DateFormatter()
        day.dateFormat = "yyyy-MM-dd"
        let time = DateFormatter()
        time.dateFormat = "HH.mm.ss"
        let stamp = "\(day.string(from: date)) at \(time.string(from: date))"
        var list: [String] = []
        if let app = frontAppName, !app.isEmpty {
            list.append("\(app) \(stamp)")
            list.append(app)
        }
        list.append("Screenshot \(stamp)")
        list.append(url.deletingPathExtension().lastPathComponent)
        var unique: [String] = []
        for s in list where !unique.contains(s) { unique.append(s) }
        return unique
    }

    /// Returns a URL in `folder` that does not exist yet: "name.png", "name 2.png", ...
    static func uniqueDestination(folder: URL, name: String, ext: String, ignoring source: URL) -> URL {
        var candidate = folder.appendingPathComponent(name).appendingPathExtension(ext)
        var n = 2
        while FileManager.default.fileExists(atPath: candidate.path),
              candidate.standardizedFileURL != source.standardizedFileURL {
            candidate = folder.appendingPathComponent("\(name) \(n)").appendingPathExtension(ext)
            n += 1
        }
        return candidate
    }

    /// Renames/moves the screenshot. Returns the final location.
    static func save(_ source: URL, as rawName: String, to folder: URL) throws -> URL {
        let fallback = source.deletingPathExtension().lastPathComponent
        let clean = sanitize(rawName)
        let name = clean.isEmpty ? fallback : clean
        let ext = source.pathExtension
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let dest = uniqueDestination(folder: folder, name: name, ext: ext, ignoring: source)
        if dest.standardizedFileURL == source.standardizedFileURL { return source }
        ScreenshotWatcher.handledPaths.insert(dest.path)
        try FileManager.default.moveItem(at: source, to: dest)
        return dest
    }

    static func copyToClipboard(_ url: URL) {
        let pb = NSPasteboard.general
        pb.clearContents()
        if let image = NSImage(contentsOf: url), !["mov", "mp4", "pdf"].contains(url.pathExtension.lowercased()) {
            pb.writeObjects([image])
        } else {
            pb.writeObjects([url as NSURL])
        }
    }

    static func moveToTrash(_ url: URL) {
        NSWorkspace.shared.recycle([url], completionHandler: nil)
    }
}
