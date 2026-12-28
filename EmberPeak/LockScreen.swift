import AVFoundation
import AppKit

/// Adds EmberPeak to the aerial wallpapers in System Settings, which is what the lock screen can animate.
///
/// macOS reads its aerials from a list inside the system. An undocumented preference, AerialManifestLocalPathOverride,
/// makes it read another file instead: here, a copy of Apple's list with one entry added. Nothing of Apple's is changed,
/// and removing the preference undoes it. After a macOS update the copy may be out of date; registering again refreshes it.
enum LockScreen {
    private static let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    private static let ours = support.appendingPathComponent("EmberPeak")
    private static let movie = ours.appendingPathComponent("lockscreen.mov"), thumb = ours.appendingPathComponent("lockscreen.png")

    /// Raise this when the scene looks different, so that Moving Video records it again.
    private static let look = "2"
    /// What the video shows: that, and which scene.
    private static var wantedLook: String { SceneKind.chosen == .dusk ? look : "\(look) \(SceneKind.chosen.id)" }
    private static let madeWith = ours.appendingPathComponent("lockscreen-look")

    private static let system = URL(fileURLWithPath: "/System/Library/ExtensionKit/Extensions/WallpaperAerialsExtension.appex/Contents/Resources")
    private static let domain = "com.apple.wallpaper.aerial" as CFString, key = "AerialManifestLocalPathOverride" as CFString

    // Apple's sandboxed wallpaper process can only read inside this folder, so our copies live there too.
    private static let aerials = support.appendingPathComponent("com.apple.wallpaper/aerials")
    private static let folder = aerials.appendingPathComponent("emberpeak")
    private static let list = folder.appendingPathComponent("entries.json"), madeFor = folder.appendingPathComponent("system-version")
    private static let asset = "E3BE4A11-0C5C-4F0E-9B1D-5A0E3B7C2D01"
    private static let group = "E3BE4A11-0C5C-4F0E-9B1D-5A0E3B7C2D03"
    private static let video = aerials.appendingPathComponent("videos/\(asset).mov")
    private static let preview = aerials.appendingPathComponent("thumbnails/\(asset).png")

    private typealias Entry = [String: Any]

    private static func fail(_ s: String) -> NSError { NSError(domain: "EmberPeak", code: 2, userInfo: [NSLocalizedDescriptionKey: s]) }

    /// macOS reads the list once and keeps it in memory. It restarts these by itself, and they then read it again.
    static func reload() {
        for name in ["WallpaperAerialsExtension", "WallpaperAgent"] {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
            p.arguments = [name]
            p.standardError = FileHandle.nullDevice
            try? p.run(); p.waitUntilExit()
        }
    }

    /// Whether our video is chosen in the wallpaper settings, which name each aerial by its id.
    static var isWallpaper: Bool {
        guard let settings = try? Data(contentsOf: StillWallpaper.settings) else { return false }
        return settings.range(of: Data(asset.utf8)) != nil
    }

    /// The video suits every connected screen: as wide as the widest, because macOS crops it to fill the others and the
    /// scene is equally tall on all of them, and as sharp as the sharpest. Playing more pixels than this is untested.
    static var wantedSize: CGSize {
        let screens = NSScreen.screens.map(\.usefulPixels).filter { $0.height > 0 }
        guard let aspect = screens.map({ $0.width / $0.height }).max(), let height = screens.map(\.height).max() else { return CGSize(width: 3840, height: 2160) }
        let k = min(1, (5120 * 2160 / (height * height * aspect)).squareRoot())
        func even(_ v: Double) -> Double { (v / 2).rounded() * 2 }      // the encoder needs even sizes
        return CGSize(width: even(height * aspect * k), height: even(height * k))
    }

    /// Whether to record again, because there is no video yet, the scene is another one or has changed since, or a screen has been added that
    /// the video is too small for.
    static var needsRecording: Bool {
        guard hasRecording, (try? String(contentsOf: madeWith, encoding: .utf8)) == wantedLook, let size = size(of: movie) else { return true }
        let wanted = wantedSize
        return size.width < wanted.width * 0.95 || size.height < wanted.height * 0.95
    }

    /// Width over height of the video in use.
    static var videoAspect: Float? { size(of: video).map { Float($0.width / $0.height) } }

    private static func size(of movie: URL) -> CGSize? {
        let done = DispatchSemaphore(value: 0)
        var size: CGSize?
        Task.detached {
            size = try? await AVURLAsset(url: movie).loadTracks(withMediaType: .video).first?.load(.naturalSize)
            done.signal()
        }
        guard done.wait(timeout: .now() + 0.5) == .success, let size, size.height > 0 else { return nil }
        return size
    }

    static var hasRecording: Bool { [movie, thumb].allSatisfy { FileManager.default.fileExists(atPath: $0.path) } }

    /// False once macOS has been updated, because the copied list may then lack new aerials.
    static var isRegistered: Bool {
        CFPreferencesAppSynchronize(domain)
        return CFPreferencesCopyAppValue(key, domain) as? String == list.path
            && [list, video].allSatisfy { FileManager.default.fileExists(atPath: $0.path) }
            && (try? String(contentsOf: madeFor, encoding: .utf8)) == ProcessInfo.processInfo.operatingSystemVersionString
    }

    /// A recording that can be stopped from another thread.
    final class Job: @unchecked Sendable {
        private let lock = NSLock()
        private var process: Process?, stopped = false
        var isStopped: Bool { lock.withLock { stopped } }

        func stop() { lock.withLock { stopped = true; if process?.isRunning == true { process?.terminate() } } }

        /// Whether it ran to the end and succeeded.
        fileprivate func run(_ p: Process) throws -> Bool {
            try lock.withLock { if !stopped { try p.run(); process = p } }
            guard !isStopped || p.isRunning else { return false }
            p.waitUntilExit()
            return !isStopped && p.terminationStatus == 0
        }
    }

    /// Takes up to a minute, so it runs in a second copy of the app.
    static func record(_ job: Job = Job()) throws {
        try FileManager.default.createDirectory(at: ours, withIntermediateDirectories: true)
        let part = ours.appendingPathComponent("lockscreen-part.mov")
        let made = wantedLook, scene = ["--scene", SceneKind.chosen.id]
        for args in [["--record", part.path], ["--snapshot", thumb.path, "--size", "214x130", "--seconds", "5"]] {
            let p = Process()
            p.executableURL = Bundle.main.executableURL
            p.arguments = args + scene
            p.qualityOfService = .utility
            guard try job.run(p) else {
                try? FileManager.default.removeItem(at: part)
                throw fail("The lock screen video could not be recorded.")
            }
        }
        try? FileManager.default.removeItem(at: movie)
        try FileManager.default.moveItem(at: part, to: movie)
        try made.write(to: madeWith, atomically: true, encoding: .utf8)
    }

    static func register(recording: Bool) throws {
        if recording { try record() }
        let fm = FileManager.default
        guard var root = try JSONSerialization.jsonObject(with: Data(contentsOf: system.appendingPathComponent("entries.json"))) as? Entry,
              var assets = root["assets"] as? [Entry], var categories = root["categories"] as? [Entry],
              let i = categories.firstIndex(where: { $0["localizedNameKey"] as? String == "AerialCategoryLandscapes" }),
              let landscapes = categories[i]["id"] as? String,
              assets.first?["url-4K-SDR-240FPS"] is String, assets.first?["subcategories"] is [String] else {
            throw fail("This version of macOS stores its aerials differently, so nothing was changed.")
        }
        let copies = folder.appendingPathComponent("lockscreen.mov"), picture = folder.appendingPathComponent("lockscreen.png")
        let sub: Entry = ["id": group, "preferredOrder": -1, "localizedNameKey": "EmberPeak", "localizedDescriptionKey": "A campfire in the snow.",
                          "previewImage": picture.absoluteString, "representativeAssetID": asset]
        categories[i]["subcategories"] = [sub] + (categories[i]["subcategories"] as? [Entry] ?? [])
        assets.insert(["accessibilityLabel": "EmberPeak", "categories": [landscapes], "id": asset, "includeInShuffle": false,
                       "localizedNameKey": "EmberPeak", "pointsOfInterest": Entry(), "preferredOrder": -1,
                       "previewImage": picture.absoluteString, "shotID": "EMBERPEAK", "showInTopLevel": true,
                       "subcategories": [group], "url-4K-SDR-240FPS": copies.absoluteString], at: 0)
        root["assets"] = assets; root["categories"] = categories

        try? fm.removeItem(at: folder)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let strings = "TVIdleScreenStrings.bundle"
        try fm.copyItem(at: system.appendingPathComponent(strings), to: folder.appendingPathComponent(strings))
        for (src, dst) in [(movie, copies), (thumb, picture), (movie, video), (thumb, preview)] {
            try? fm.removeItem(at: dst)
            try fm.copyItem(at: src, to: dst)           // APFS clones, so they take no extra space
        }
        tag(video, from: copies)
        try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .withoutEscapingSlashes]).write(to: list, options: .atomic)
        try ProcessInfo.processInfo.operatingSystemVersionString.write(to: madeFor, atomically: true, encoding: .utf8)
        CFPreferencesSetAppValue(key, list.path as CFString, domain)
        CFPreferencesAppSynchronize(domain)
    }

    /// Records the chosen scene and puts it in the place of the video that is there. The entry keeps its id, so it stays
    /// picked in System Settings. `reload` then makes macOS show it.
    static func update(_ job: Job) throws {
        try record(job)
        do { try replaceVideo() } catch {
            try? FileManager.default.removeItem(at: madeWith)       // so that it is tried again
            throw error
        }
    }

    /// Each file is swapped in one step, so macOS never finds one missing or half written.
    static func replaceVideo() throws {
        let fm = FileManager.default, copies = folder.appendingPathComponent("lockscreen.mov"), picture = folder.appendingPathComponent("lockscreen.png")
        for (src, dst) in [(movie, copies), (thumb, picture), (movie, video), (thumb, preview)] {
            let new = dst.appendingPathExtension("new")
            try? fm.removeItem(at: new)
            try fm.copyItem(at: src, to: new)
            if dst == video { tag(new, from: copies) }
            guard rename(new.path, dst.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
        }
    }

    /// Apple's downloads say where they came from, so ours do too.
    private static func tag(_ file: URL, from: URL) {
        let source = Array(from.absoluteString.utf8)
        setxattr(file.path, "SourceURL", source, source.count, 0, 0)
    }

    static func unregister() {
        CFPreferencesSetAppValue(key, nil, domain)
        CFPreferencesAppSynchronize(domain)
        for f in [folder, video, preview] { try? FileManager.default.removeItem(at: f) }
    }

    /// EmberPeak --lockscreen add | remove | record | update | status
    static func runCommandLine(_ args: [String]) -> Int32 {
        do {
            switch args.last {
            case "add": try register(recording: needsRecording); reload()
            case "remove": unregister(); reload()
            case "record": try record()
            case "update": if isRegistered, needsRecording { try update(Job()); reload() }
            default: break
            }
            print("registered: \(isRegistered), recorded: \(hasRecording), needs recording: \(needsRecording)")
            return 0
        } catch { print("failed: \(error.localizedDescription)"); return 1 }
    }
}
