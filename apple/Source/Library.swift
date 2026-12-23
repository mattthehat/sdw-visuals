import AVFoundation
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The loops that ship with the app, plus any added on this device.
enum Library {
    struct Loop { let id: String; let name: String; let url: URL; let imported: Bool; let focus: [Double]? }
    static let types: [UTType] = [.mpeg4Movie, .quickTimeMovie]
    private static let shipped = Bundle.main.resourceURL!.appendingPathComponent("loops", isDirectory: true)

    static let folder: URL = {
        let fm = FileManager.default
        #if os(macOS)
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("SDW Visuals", isDirectory: true)
        #else
        let base = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        #endif
        let url = base.appendingPathComponent("Loops", isDirectory: true)
        try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    static func all() -> [Loop] {
        var out: [Loop] = []
        if let data = try? Data(contentsOf: shipped.appendingPathComponent("loops.json")), let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
            for r in rows {
                guard let id = r["id"] as? String, let name = r["name"] as? String, let file = r["file"] as? String else { continue }
                let url = shipped.appendingPathComponent(file)
                if FileManager.default.fileExists(atPath: url.path) { out.append(Loop(id: id, name: name, url: url, imported: false, focus: r["focus"] as? [Double])) }
            }
        }
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        for f in files.sorted(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }) where ["mp4", "mov", "m4v"].contains(f.pathExtension.lowercased()) {
            out.append(Loop(id: "file:" + f.lastPathComponent, name: f.deletingPathExtension().lastPathComponent, url: f, imported: true, focus: nil))
        }
        return out
    }
    static func find(_ id: String) -> Loop? { all().first { $0.id == id } }

    /// Copies the chosen films in. Returns how many could be used.
    static func add(_ urls: [URL]) async -> Int {
        var n = 0
        for u in urls {
            let scoped = u.startAccessingSecurityScopedResource(); defer { if scoped { u.stopAccessingSecurityScopedResource() } }
            guard (try? await AVURLAsset(url: u).loadTracks(withMediaType: .video))?.isEmpty == false else { continue }
            let stem = u.deletingPathExtension().lastPathComponent, ext = u.pathExtension
            var to = folder.appendingPathComponent(u.lastPathComponent), k = 2
            while FileManager.default.fileExists(atPath: to.path) { to = folder.appendingPathComponent("\(stem) \(k).\(ext)"); k += 1 }
            if (try? FileManager.default.copyItem(at: u, to: to)) != nil { n += 1 }
        }
        return n
    }
    static func remove(_ id: String) throws { if let l = find(id), l.imported { try FileManager.default.removeItem(at: l.url) } }

    /// The list as the interface wants it, with a still for anything added here.
    static func describe() async -> [[String: Any]] {
        var out: [[String: Any]] = []
        for l in all() {
            var d: [String: Any] = ["id": l.id, "name": l.name, "file": l.url.lastPathComponent, "imported": l.imported]
            if let f = l.focus { d["focus"] = f }
            if l.imported, let p = await still(l.url) { d["poster"] = p }
            out.append(d)
        }
        return out
    }
    private static func still(_ url: URL) async -> String? {
        let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("still-" + url.lastPathComponent + ".jpg")
        if let d = try? Data(contentsOf: cache) { return "data:image/jpeg;base64," + d.base64EncodedString() }
        let asset = AVURLAsset(url: url), g = AVAssetImageGenerator(asset: asset); g.appliesPreferredTrackTransform = true; g.maximumSize = CGSize(width: 960, height: 960)
        let length = (try? await asset.load(.duration).seconds) ?? 2
        guard let image = try? await g.image(at: CMTime(seconds: min(length / 3, 5), preferredTimescale: 600)).image else { return nil }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.75] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        try? (data as Data).write(to: cache)
        return "data:image/jpeg;base64," + (data as Data).base64EncodedString()
    }
}
