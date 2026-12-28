import AppKit

/// Keeps the system wallpaper set to a picture of the scene's opening moment, so there is always something
/// matching underneath: before launch, after quitting, on the lock screen and in Mission Control.
final class StillWallpaper {
    private let shared: SharedResources
    private let queue = DispatchQueue(label: "still", qos: .utility)
    private let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("EmberPeak")
    /// Where macOS keeps the wallpaper of every Space and display.
    static let settings = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/com.apple.wallpaper/Store/Index.plist")
    /// Changes with every build, so an edited scene gets a new picture.
    private let build: Int

    init(shared: SharedResources) {
        self.shared = shared
        let attrs = Bundle.main.executablePath.flatMap { try? FileManager.default.attributesOfItem(atPath: $0) }
        build = Int((attrs?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)
    }

    func apply(to screens: [NSScreen], snow: Float) {
        for screen in screens {
            let w = Int(screen.frame.width * screen.backingScaleFactor), h = Int(screen.frame.height * screen.backingScaleFactor)
            let file = folder.appendingPathComponent("still-\(shared.kind.id)-\(w)x\(h)-snow\(Int(snow * 100))-\(build).png")
            if NSWorkspace.shared.desktopImageURL(for: screen)?.standardizedFileURL == file.standardizedFileURL { continue }
            let aspect = Float(screen.frame.width / screen.frame.height)
            queue.async { [self] in
                do {
                    if !FileManager.default.fileExists(atPath: file.path) {
                        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                        guard let (img, _) = Snapshot.image(shared: shared, width: w, height: h, seconds: 0,
                                                            sim: .opening(shared.kind, snow: snow, aspect: aspect), frames: 1) else { return }
                        try Snapshot.write(img, to: file)
                    }
                    try backUpSettings()
                    DispatchQueue.main.async {
                        do {
                            try NSWorkspace.shared.setDesktopImageURL(file, for: screen, options: [
                                .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue, .allowClipping: true])
                        } catch { NSLog("EmberPeak could not set the still wallpaper: \(error)") }
                    }
                } catch { NSLog("EmberPeak could not make the still wallpaper: \(error)") }
            }
        }
    }

    /// Copies the previous wallpaper settings once, before the first change. Never overwritten.
    private func backUpSettings() throws {
        let copy = folder.appendingPathComponent("previous-wallpaper-settings.plist")
        guard !FileManager.default.fileExists(atPath: copy.path) else { return }
        if FileManager.default.fileExists(atPath: Self.settings.path) { try FileManager.default.copyItem(at: Self.settings, to: copy) }
    }

    /// Deletes the stills of earlier builds and other scenes, except those a Space or display still shows.
    func cleanUp() {
        let shown = NSScreen.screens.compactMap { NSWorkspace.shared.desktopImageURL(for: $0)?.lastPathComponent }
        queue.async { [self] in
            guard let settings = try? Data(contentsOf: Self.settings),
                  let files = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return }
            func inUse(_ name: String) -> Bool { settings.range(of: Data(name.utf8)) != nil }
            let stills = files.filter { $0.hasPrefix("still-") && $0.hasSuffix(".png") }
            // If a still on screen is missing from the settings, they no longer say what is in use, so delete nothing.
            guard stills.filter(shown.contains).allSatisfy(inUse) else { return }
            for name in stills where !(name.hasPrefix("still-\(shared.kind.id)-") && name.hasSuffix("-\(build).png")) && !inUse(name) {
                try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
            }
        }
    }
}
