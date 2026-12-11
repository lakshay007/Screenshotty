import AppKit

/// A screenshot file loaded into memory, so it stays pasteable after the file is deleted.
/// A class, so the card and the naming step share one record that follows renames and deletion.
final class Screenshot {
    private(set) var url: URL
    let pngData: Data
    let image: NSImage
    private(set) var isTrashed = false

    static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff", "tif", "gif", "bmp"]

    /// Returns nil while the file is still being written or if it isn't a decodable image.
    init?(url: URL) {
        guard let data = try? Data(contentsOf: url), !data.isEmpty,
              let rep = NSBitmapImageRep(data: data),
              let image = NSImage(data: data)
        else { return nil }

        if url.pathExtension.lowercased() == "png" {
            pngData = data
        } else if let converted = rep.representation(using: .png, properties: [:]) {
            pngData = converted
        } else {
            return nil
        }
        self.url = url
        self.image = image
    }

    func copyToClipboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setData(pngData, forType: .png)
    }

    /// Moves the file to the Trash (recoverable). Returns false if it could not be moved.
    @discardableResult
    func moveToTrash() -> Bool {
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            isTrashed = true
            return true
        } catch {
            log.error("could not trash \(self.url.path, privacy: .private): \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    /// Renames the file in its folder to `title` plus the original extension, adding " 2", " 3"… if that
    /// name is taken, as Finder does. `reserve` is told the new file name before the move happens.
    /// Returns false if the file could not be renamed.
    @discardableResult
    func rename(to title: String, reserve: (String) -> Void) -> Bool {
        let folder = url.deletingLastPathComponent()
        let ext = url.pathExtension
        for copy in 1...99 {
            let base = copy == 1 ? title : "\(title) \(copy)"
            let candidate = folder.appendingPathComponent(ext.isEmpty ? base : "\(base).\(ext)")
            if candidate.lastPathComponent == url.lastPathComponent { return true }
            guard !FileManager.default.fileExists(atPath: candidate.path) else { continue }
            reserve(candidate.lastPathComponent)
            do {
                try FileManager.default.moveItem(at: url, to: candidate)
                url = candidate
                return true
            } catch {
                log.error("could not rename \(self.url.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
                return false
            }
        }
        return false
    }
}
