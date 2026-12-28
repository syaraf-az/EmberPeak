import AppKit
import IOKit.ps
import MetalKit
import ServiceManagement
import UserNotifications

/// Which parts of the desktop are actually visible, from window bounds only (no screen recording permission).
enum Desktop {
    private static func windows() -> [CGRect] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { w in
            guard (w[kCGWindowLayer as String] as? Int) == 0, (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.9,
                  let b = w[kCGWindowBounds as String] as? NSDictionary else { return nil }
            return CGRect(dictionaryRepresentation: b)
        }
    }

    /// Window bounds use a top-left origin on the primary display; AppKit uses bottom-left.
    private static func flip(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: (NSScreen.screens.first?.frame.maxY ?? 0) - p.y) }

    static func isExposed(at p: CGPoint) -> Bool { let q = flip(p); return !windows().contains { $0.contains(q) } }

    static func exposedFraction(of screen: NSScreen) -> Double { exposedFraction(of: screen.visibleFrame, top: NSScreen.screens.first?.frame.maxY ?? 0) }

    /// Safe off the main thread. Asking for the window list can take longer than a frame.
    static func exposedFraction(of f: CGRect, top: CGFloat) -> Double {
        let wins = windows(), nx = 16, ny = 10
        var open = 0
        for i in 0..<nx { for j in 0..<ny {
            let p = CGPoint(x: f.minX + f.width * (Double(i) + 0.5) / Double(nx), y: top - (f.minY + f.height * (Double(j) + 0.5) / Double(ny)))
            if !wins.contains(where: { $0.contains(p) }) { open += 1 }
        } }
        return Double(open) / Double(nx * ny)
    }
}

extension NSScreen {
    /// The pixels worth drawing. At some display sizes macOS works on a larger picture and shrinks it to fit the panel,
    /// so filling that one would only cost time and memory.
    var usefulPixels: CGSize {
        let full = CGSize(width: frame.width * backingScaleFactor, height: frame.height * backingScaleFactor)
        guard let id = deviceDescription[.init("NSScreenNumber")] as? CGDirectDisplayID,
              let modes = CGDisplayCopyAllDisplayModes(id, [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary) as? [CGDisplayMode],
              let panel = modes.filter({ $0.ioFlags & UInt32(kDisplayModeNativeFlag) != 0 }).map({ Double($0.pixelWidth * $0.pixelHeight) }).max()
        else { return full }
        let k = min(1, (panel / Double(full.width * full.height)).squareRoot())       // by area, so a rotated screen works too
        return CGSize(width: (full.width * k).rounded(), height: (full.height * k).rounded())
    }
}

final class WallpaperView: MTKView, MTKViewDelegate {
    let renderer: Renderer
    private var last = CACurrentMediaTime(), lastMouse = CGPoint.zero, lastMoved = 0.0
    var onBattery = false, saver = false
    private(set) var framesDrawn = 0
    /// Skipping a few frames empties the queue, so a new quality setting starts without the old backlog.
    var skip = 0
    private var lastShown = (time: 0.0, fps: 0)
    private var revealed: Double?, endingStart: Double?, lastPace: Float = 0
    var isLive: Bool { revealed != nil }
    /// The zoom at which the scene lines up with the wallpaper underneath. It starts and ends there.
    var wallpaperZoom: Float = 1
    /// Likewise for where the camera stands. Only differs from the usual place on narrow screens.
    var wallpaperSlide: Float = 0
    private var endingZoom: Float = 1, endingSlide: Float = 0

    /// Play the ending, which stops on the still.
    func end(snow: Float, frozen: Bool) {
        renderer.sim.ending = Ending(renderer.shared.kind, snow: snow, aspect: Float(bounds.width / bounds.height), frozen: frozen)
        if frozen { lastPace = 0 }
        endingZoom = renderer.sim.zoom
        endingSlide = renderer.sim.slide ?? wallpaperSlide
        endingStart = CACurrentMediaTime()
        resumeClock()
        isPaused = false
    }

    init(frame: CGRect, pixels: CGSize, renderer: Renderer) {
        self.renderer = renderer
        super.init(frame: frame, device: renderer.shared.device)
        autoResizeDrawable = false
        drawableSize = pixels
        colorPixelFormat = SharedResources.output
        colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        framebufferOnly = true
        preferredFramesPerSecond = 30
        delegate = self
    }
    required init(coder: NSCoder) { fatalError("not used") }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    /// Waiting for a drawable can take up to a second while a display is plugged in or out. Doing it here keeps the main
    /// thread free: macOS holds up every screen until each app has answered that the displays changed.
    private let waiting = DispatchQueue(label: "EmberPeak.drawable", qos: .userInteractive, autoreleaseFrequency: .workItem)
    private var isWaiting = false

    func draw(in view: MTKView) {
        if skip > 0 { skip -= 1; return }
        guard !isWaiting, drawableSize.width > 1, let layer = layer as? CAMetalLayer else { return }
        isWaiting = true
        waiting.async { [weak self] in
            let drawable = layer.nextDrawable()
            DispatchQueue.main.async {
                guard let self else { return }
                self.isWaiting = false
                if let drawable, !self.isPaused { self.draw(to: drawable) }
            }
        }
    }

    private func draw(to drawable: CAMetalDrawable) {
        let now = CACurrentMediaTime()
        let dt = Float(min(now - last, 0.1))
        last = now
        if let s = window?.screen {
            let m = NSEvent.mouseLocation
            let here = s.frame.contains(m)
            if m != lastMouse { lastMouse = m; if here { lastMoved = now } }
            let at = Self.ndc(m, s.frame)
            if !here, renderer.sim.cursor != nil { renderer.sim.restingLook = simd_clamp(at, F2(-1, -1), F2(1, 1)) }   // it just left
            renderer.sim.cursor = here ? at : nil
        }
        // Ease off while there is nothing to react to: with two screens it halves the power. 40 only divides evenly into a 120 Hz display.
        let reacting = endingStart != nil || now - lastMoved < 2.5 || renderer.sim.stoke > 0.15
        let calm = (window?.screen?.maximumFramesPerSecond ?? 60) % 40 == 0 ? 40 : 60
        let governor = renderer.shared.governor
        let fps = saver && endingStart == nil ? 24 : governor.lowRate ? (calm == 40 ? 40 : 30) : reacting ? 60 : calm
        if fps != preferredFramesPerSecond { preferredFramesPerSecond = fps }
        renderer.renderScale = min(saver ? 0.5 : onBattery ? 0.8 : 1, governor.scale)

        guard let cb = renderer.shared.queue.makeCommandBuffer() else { return }
        // Hold the opening frame until it is on screen, fade it in over the matching still, then let time start flowing.
        if framesDrawn == 3, revealed == nil {
            revealed = now + 0.35
            NSAnimationContext.runAnimationGroup { $0.duration = 0.35; window?.animator().alphaValue = 1 }
        }
        var pace = revealed.map { Self.pace(after: now - $0) } ?? 0
        renderer.sim.zoom = wallpaperZoom + (1 - wallpaperZoom) * pace
        renderer.sim.slide = wallpaperSlide + (Simulation.slide(for: Float(drawableSize.width / drawableSize.height)) - wallpaperSlide) * pace
        pace *= smooth(0, 0.6, Float(now - wokeAt))
        if let s = endingStart {
            renderer.sim.cursor = nil; renderer.sim.restingLook = .zero
            renderer.sim.ending?.play(to: now - s)
            let blend = renderer.sim.ending?.blend ?? 1
            renderer.sim.zoom = endingZoom + (wallpaperZoom - endingZoom) * blend
            renderer.sim.slide = endingSlide + (wallpaperSlide - endingSlide) * blend
            pace = lastPace         // carries on as it was while it fades into the ending
        }
        lastPace = pace
        renderer.sim.step(dt, aspect: Float(drawableSize.width / drawableSize.height), pace: pace)
        renderer.draw(to: drawable.texture, commandBuffer: cb)
        if revealed != nil, endingStart == nil {
            let done = Finished()
            cb.addCompletedHandler { [weak self] cb in
                let start = cb.gpuStartTime, end = cb.gpuEndTime
                done.time = end
                DispatchQueue.main.async { self?.renderer.shared.governor.worked(from: start, to: end) }
            }
            drawable.addPresentedHandler { [weak self] d in
                let t = d.presentedTime, ready = done.time
                DispatchQueue.main.async { self?.shown(at: t, ready: ready, fps: fps) }
            }
        }
        cb.present(drawable, afterMinimumDuration: 0.9 / Double(fps))      // never early, so the gaps stay even
        cb.commit()
        framesDrawn += 1
    }

    /// When the GPU finished a frame. Written before the frame is shown, read after.
    private final class Finished: @unchecked Sendable { var time = 0.0 }

    private func shown(at t: Double, ready: Double, fps: Int) {
        defer { lastShown = (t, fps) }
        guard t > 0, lastShown.time > 0, lastShown.fps == fps else { return }       // 0 means it was never displayed
        let gap = t - lastShown.time
        guard gap < 1 else { return }
        // It takes macOS up to two refreshes to show a finished frame. Longer means macOS was busy, not us.
        let ours = t - ready < 2 / Double(window?.screen?.maximumFramesPerSecond ?? 60)
        renderer.shared.governor.shown(on: ObjectIdentifier(self), gap: gap, wanted: 1 / Double(fps), ours: ours, now: t)
    }

    /// Speed of the world, `t` seconds after the still has been replaced by the live scene.
    static func pace(after t: Double) -> Float { smooth(0, 2.5, Float(t)) }

    func resumeClock() { last = CACurrentMediaTime(); lastShown = (0, 0) }

    /// Carry on after a pause, easing back into motion instead of jumping.
    func wake() { resumeClock(); wokeAt = last }
    private var wokeAt = 0.0

    static func ndc(_ p: CGPoint, _ f: CGRect) -> F2 {
        F2(Float((p.x - f.minX) / f.width * 2 - 1), Float((p.y - f.minY) / f.height * 2 - 1))
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, UNUserNotificationCenterDelegate {
    private let shaderURL: URL
    private var shared: SharedResources!
    private var walls: [(window: NSWindow, view: WallpaperView, screen: NSScreen)] = []
    private var status: NSStatusItem!
    private var monitor: Any?, timer: Timer?
    private var shownOn: [String] = []
    private var watching = false
    private var quitting = false, paused = false, asleep = false, locked = false
    private let defaults = UserDefaults.standard
    /// --diagnose keeps drawing while covered and prints the frame count every second.
    private static let diagnose = CommandLine.arguments.contains("--diagnose")

    init(shaderURL: URL) { self.shaderURL = shaderURL }

    func applicationDidFinishLaunching(_ note: Notification) {
        Snow.startClock()
        defaults.register(defaults: ["snow": 0.6, "still": true])
        if defaults.bool(forKey: "saver") { defaults.set(LowPower.on.rawValue, forKey: "lowPower") }    // the on/off switch before 0.7
        defaults.removeObject(forKey: "saver")
        do { shared = try SharedResources(shaderURL: shaderURL, kind: .chosen) } catch {
            NSLog("EmberPeak could not start: \(error)")
            NSApp.terminate(nil); return
        }
        still = StillWallpaper(shared: shared)
        UNUserNotificationCenter.current().delegate = self
        buildStatusItem()
        rebuildWindows()

        NotificationCenter.default.addObserver(self, selector: #selector(rebuildWindows), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in self?.asleep = true; self?.refresh() }
        ws.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in self?.asleep = false; self?.refresh() }
        ws.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in self?.updateStill() }
        let dn = DistributedNotificationCenter.default()
        dn.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in self?.locked = true; self?.refresh() }
        dn.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in self?.locked = false; self?.refresh(); self?.showNewVideo() }

        // Mouse buttons only. Watching these needs no permission.
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in self?.clicked(NSEvent.mouseLocation) }
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
        t.tolerance = 0.3
        RunLoop.main.add(t, forMode: .common)
        timer = t
        // Late enough for macOS to have saved the still that was set on launch.
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in self?.still?.cleanUp() }
    }

    @objc private func rebuildWindows() {
        // macOS also sends this when only the Dock changes size, for example each time a window is minimized. Keep every
        // wallpaper whose display is still the same, so it carries on undisturbed.
        func key(_ s: NSScreen) -> String { "\(s.deviceDescription[.init("NSScreenNumber")] ?? 0) \(s.frame) \(s.backingScaleFactor)" }
        let screens = NSScreen.screens, old = walls
        let same = screens.map(key) == shownOn
        let kept = Dictionary(zip(shownOn, old), uniquingKeysWith: { a, _ in a })
        shownOn = screens.map(key)
        if same {
            walls = zip(old, screens).map { ($0.window, $0.view, $1) }      // same displays, newer visible area
            refresh()
            return
        }
        for (k, w) in kept where !shownOn.contains(k) { w.view.isPaused = true; w.window.orderOut(nil) }
        // start where this set of displays settled last time
        let setup = "quality " + NSScreen.screens.map { let p = $0.usefulPixels; return "\(Int(p.width))x\(Int(p.height))" }.joined(separator: " ")
        shared.governor.start(level: defaults.integer(forKey: setup))
        shared.governor.changed = { [weak self] in
            guard let self else { return }
            defaults.set(shared.governor.level, forKey: setup)
            walls.forEach { $0.view.skip = 3 }
            if Self.diagnose { print("governor: scale \(shared.governor.scale) low rate \(shared.governor.lowRate)"); fflush(stdout) }
        }
        walls = screens.map { screen in
            if let w = kept[key(screen)] { return (w.window, w.view, screen) }
            let w = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)   // above the wallpaper, below the icons
            w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            w.ignoresMouseEvents = true
            w.isReleasedWhenClosed = false
            w.hasShadow = false
            w.canHide = false
            w.backgroundColor = .black
            w.alphaValue = 0
            let v = WallpaperView(frame: CGRect(origin: .zero, size: screen.frame.size), pixels: screen.usefulPixels, renderer: Renderer(shared: shared,
                sim: .opening(shared.kind, snow: Snow.opening(for: defaults.double(forKey: "snow")), aspect: Float(screen.frame.width / screen.frame.height))))
            (v.wallpaperZoom, v.wallpaperSlide) = wallpaperView(on: screen)
            w.contentView = v
            w.setFrame(screen.frame, display: true)
            w.orderFront(nil)
            NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: NSWindow.didChangeOcclusionStateNotification, object: w)
            return (w, v, screen)
        }
        refresh()
        updateStill()
        updateVideo()
    }

    /// The stills are made for each screen, but there is only one lock screen video, and macOS crops it to fill the others.
    private func wallpaperView(on screen: NSScreen) -> (zoom: Float, slide: Float) {
        let aspect = Float(screen.frame.width / screen.frame.height), usual = Simulation.slide(for: aspect)
        guard !defaults.bool(forKey: "still"), LockScreen.isWallpaper, let video = LockScreen.videoAspect else { return (1, usual) }
        return (min(1, video / aspect), video < aspect ? usual : Simulation.slide(for: video))
    }

    /// Stop drawing whenever nobody can see it.
    @objc private func refresh() {
        if quitting { return }
        let top = NSScreen.screens.first?.frame.maxY ?? 0, frames = walls.map(\.screen.visibleFrame), windows = walls.map(\.window)
        checks.async { [weak self] in
            let open = frames.map { Desktop.exposedFraction(of: $0, top: top) }
            DispatchQueue.main.async {
                guard let self, self.walls.map(\.window) == windows else { return }     // the displays changed meanwhile
                self.apply(open)
            }
        }
    }

    private let checks = DispatchQueue(label: "EmberPeak.windows", qos: .utility)

    private func apply(_ open: [Double]) {
        if quitting { return }
        let battery = (IOPSGetProvidingPowerSourceType(nil)?.takeUnretainedValue() as String?) == kIOPMBatteryPowerKey
        let saver = lowPower.isActive
        for ((_, view, _), open) in zip(walls, open) {
            view.onBattery = battery
            view.saver = saver
            view.renderer.sim.snowTarget = Snow.amount(for: defaults.double(forKey: "snow"))
            let stop = paused || asleep || locked || (!Self.diagnose && open < 0.02)
            if view.isPaused != stop {
                if !stop { view.wake() }
                view.isPaused = stop
            }
            if Self.diagnose { print("frames \(view.framesDrawn) paused \(view.isPaused) battery \(battery) saver \(view.saver) drawable \(Int(view.drawableSize.width))x\(Int(view.drawableSize.height)) level \(view.window!.level.rawValue)"); fflush(stdout) }
        }
        // While windows cover the desktop, look more often, so it is moving again as soon as they get out of the way.
        if !watching, !paused, !asleep, !locked, walls.contains(where: { $0.view.isPaused }) {
            watching = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.watching = false; self?.refresh() }
        }
    }

    private func clicked(_ p: CGPoint) {
        guard let w = walls.first(where: { $0.screen.frame.contains(p) }), !w.view.isPaused, Desktop.isExposed(at: p) else { return }
        w.view.renderer.sim.click(at: WallpaperView.ndc(p, w.screen.frame))
    }

    // MARK: Scenes

    private var preparing = false

    /// Builds the other scene in the background, then fades it in over the one that is showing.
    @objc private func chooseScene(_ s: NSMenuItem) {
        guard let kind = (s.representedObject as? Int).flatMap(SceneKind.init), kind != shared.kind, !preparing else { return }
        preparing = true
        DispatchQueue.global(qos: .userInitiated).async { [self] in
            let made = Result { try SharedResources(shaderURL: shaderURL, kind: kind) }
            DispatchQueue.main.async { [self] in
                preparing = false
                if quitting { return }
                switch made {
                case .success(let new): show(new)
                case .failure(let error): show(error)
                }
            }
        }
    }

    private func show(_ new: SharedResources) {
        let old = walls
        shared.governor.changed = {}
        shared = new
        still = StillWallpaper(shared: new)
        SceneKind.chosen = new.kind
        paused = false          // a new scene only appears once it is drawn
        walls = []; shownOn = []
        rebuildWindows()
        retire(old.map { ($0.window, $0.view) }, tries: 20)
    }

    /// Closes the previous scene's windows once the new ones cover them, or can't be seen anyway.
    private func retire(_ old: [(window: NSWindow, view: WallpaperView)], tries: Int) {
        let ready = tries == 0 || walls.allSatisfy { $0.view.isLive || $0.view.isPaused }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
            if quitting { return }
            guard ready else { return retire(old, tries: tries - 1) }
            for w in old { w.view.isPaused = true; w.window.orderOut(nil); w.window.contentView = nil }
        }
    }

    // MARK: Low Power Mode

    private enum LowPower: Int, CaseIterable {
        case auto, on, off

        var title: String {
            switch self {
            case .auto: "Automatic"
            case .on: "On"
            case .off: "Off"
            }
        }
        /// Looked up every second with the rest, so a change on the Mac needs no notification.
        var isActive: Bool { self == .on || (self == .auto && ProcessInfo.processInfo.isLowPowerModeEnabled) }
    }

    private var lowPower: LowPower { LowPower(rawValue: defaults.integer(forKey: "lowPower")) ?? .auto }

    @objc private func setLowPower(_ s: NSMenuItem) { defaults.set(s.representedObject as? Int ?? 0, forKey: "lowPower"); refresh() }

    // MARK: Still wallpaper

    private var still: StillWallpaper!

    private func updateStill() {
        guard defaults.bool(forKey: "still") else { return }
        still.apply(to: walls.map(\.screen), snow: Snow.opening(for: defaults.double(forKey: "snow")))
    }

    /// macOS has no call for selecting an aerial, so let the user pick.
    private func openWallpaperSettings() {
        if let u = URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension") { NSWorkspace.shared.open(u) }
    }

    // MARK: Wallpaper and lock screen

    /// What macOS shows when EmberPeak isn't drawing, which includes the lock screen.
    private enum Wallpaper: Int, CaseIterable {
        case still, video, own

        var title: String {
            switch self {
            case .still: "Still Picture"
            case .video: "Moving Video (Experimental)"
            case .own: "Don't Change My Wallpaper"
            }
        }
        var help: String {
            switch self {
            case .still: "Sets a picture of the scene as the wallpaper of every screen. The lock screen shows it too, without movement."
            case .video: "Adds a video of the scene to System Settings, where you pick it. The lock screen then moves. It follows the scene you choose, about a minute later."
            case .own: "Leaves the wallpaper to you, and takes EmberPeak's video out of System Settings."
            }
        }
    }

    private var wallpaper: Wallpaper { defaults.bool(forKey: "still") ? .still : LockScreen.isRegistered ? .video : .own }
    private var lockBusy = false

    // MARK: Keeping the video up to date

    private var videoJob: LockScreen.Job?, newVideo = false
    /// One at a time: they write the same files.
    private let videoWork = DispatchQueue(label: "EmberPeak.video", qos: .utility)

    /// With the moving video as the wallpaper, records it again if it shows another scene or is too small for a new screen.
    /// Also asked at launch, which finishes one that was interrupted.
    private func updateVideo() {
        stopVideoUpdate()
        guard !quitting, !lockBusy, wallpaper == .video else { return }
        let job = LockScreen.Job()
        videoJob = job
        // a little later, because someone trying out the scenes soon picks another
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [self] in
            guard videoJob === job else { return }
            guard LockScreen.needsRecording else { videoJob = nil; return }
            // macOS only asks the first time. Without permission the video is updated all the same.
            UNUserNotificationCenter.current().requestAuthorization(options: .alert) { _, _ in }
            videoWork.async { [self] in
                let result = Result { try LockScreen.update(job) }
                DispatchQueue.main.async { [self] in
                    guard videoJob === job else { return }
                    videoJob = nil
                    switch result {
                    case .success: newVideo = true; showNewVideo()
                    case .failure(let error):
                        NSLog("EmberPeak could not update the lock screen video: \(error)")
                        notify("Lock screen not updated", "The video of \(shared.kind.title) could not be recorded. Choose Moving Video in the menu to try again.")
                    }
                }
            }
        }
    }

    private func stopVideoUpdate() { videoJob?.stop(); videoJob = nil }

    /// macOS plays the old video until its wallpaper processes restart. Not on the lock screen, where that would show;
    /// on the desktop it happens behind our windows.
    private func showNewVideo() {
        guard newVideo, !locked, !quitting else { return }
        newVideo = false
        let scene = shared.kind.title
        videoWork.async { [self] in
            LockScreen.reload()
            notify("Lock screen updated", "It now shows \(scene).")
        }
    }

    /// Replaces the previous one, so they don't pile up. Does nothing without permission.
    private func notify(_ title: String, _ text: String) {
        let c = UNMutableNotificationContent()
        c.title = title; c.body = text
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "video", content: c, trigger: nil)) { error in
            if let error { NSLog("EmberPeak could not show a notification: \(error)") }
        }
    }

    /// Also show it while our own menu or a message is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) { done([.banner, .list]) }

    @objc private func chooseWallpaper(_ s: NSMenuItem) {
        guard let choice = (s.representedObject as? Int).flatMap(Wallpaper.init) else { return }
        let video = LockScreen.isRegistered
        stopVideoUpdate()
        switch choice {
        case .still:
            defaults.set(true, forKey: "still")
            updateStill()
        case .video where !video || LockScreen.needsRecording: changeVideo(add: true)
        case .own where video:
            defaults.set(false, forKey: "still")
            changeVideo(add: false)
        case .video, .own:
            defaults.set(false, forKey: "still")
            openWallpaperSettings()
        }
    }

    /// Adding is also needed again after a macOS update, which `isRegistered` reports as not being there.
    private func changeVideo(add: Bool) {
        lockBusy = true
        let recording = add && LockScreen.needsRecording
        videoWork.async(qos: .userInitiated, flags: .enforceQoS) { [self] in
            let result = Result { if add { try LockScreen.register(recording: recording) } else { LockScreen.unregister() } }
            if case .success = result {
                // an open Settings window keeps showing the old list
                NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences").forEach { $0.terminate() }
                LockScreen.reload()
                Thread.sleep(forTimeInterval: 2)
            }
            DispatchQueue.main.async { [self] in
                lockBusy = false
                switch result {
                case .success:
                    if add { defaults.set(false, forKey: "still") }     // the aerial takes the still's place
                    openWallpaperSettings()
                case .failure(let error): show(error)
                }
            }
        }
    }

    private func show(_ error: Error) {
        NSApp.activate(ignoringOtherApps: true)
        NSAlert(error: error).runModal()
    }

    func applicationWillTerminate(_ note: Notification) { stopVideoUpdate() }

    /// On quit, play the ending, then dissolve into the still it stops on.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let visible = walls.filter { $0.view.isLive && (!$0.view.isPaused || (paused && Desktop.exposedFraction(of: $0.screen) >= 0.02)) }
        guard !visible.isEmpty, !asleep, !locked else { return .terminateNow }
        quitting = true
        stopVideoUpdate()
        let before = visible[0].view.framesDrawn
        let snow = Snow.opening(for: defaults.double(forKey: "snow"))
        for w in visible {
            (w.view.wallpaperZoom, w.view.wallpaperSlide) = wallpaperView(on: w.screen)
            w.view.end(snow: snow, frozen: paused)
        }
        // As the wallpaper, the video rests wherever it stopped after unlocking. Restarting it, hidden behind the ending,
        // sends it back to its first frame, which is the one the ending stops on.
        if !defaults.bool(forKey: "still"), LockScreen.isWallpaper { DispatchQueue.global(qos: .userInitiated).async { LockScreen.reload() } }
        // Common modes, because AppKit runs a modal loop while it waits for the reply.
        let t = Timer(timeInterval: Ending.length + 0.05, repeats: false) { _ in
            NSAnimationContext.runAnimationGroup({ c in
                c.duration = 0.5
                visible.forEach { $0.window.animator().alphaValue = 0 }
            }, completionHandler: {
                if Self.diagnose { print("ended over \(visible[0].view.framesDrawn - before) frames, blend \(visible[0].view.renderer.sim.ending?.blend ?? 0)"); fflush(stdout) }
                sender.reply(toApplicationShouldTerminate: true)
            })
        }
        RunLoop.main.add(t, forMode: .common)
        return .terminateLater
    }

    // MARK: Menu

    private func buildStatusItem() {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName: "flame.fill", accessibilityDescription: "EmberPeak")
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func item(_ title: String, _ action: Selector, on: Bool = false, value: Any? = nil) -> NSMenuItem {
            let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
            i.target = self; i.state = on ? .on : .off; i.representedObject = value
            return i
        }
        menu.addItem(item("Stoke the Fire", #selector(stoke)))
        menu.addItem(item("Pause", #selector(togglePause), on: paused))
        menu.addItem(.separator())
        let scene = NSMenuItem(title: preparing ? "Scene (preparing…)" : "Scene", action: nil, keyEquivalent: ""), scenes = NSMenu()
        for k in SceneKind.allCases {
            let i = item(k.title, #selector(chooseScene), on: k == shared.kind, value: k.rawValue)
            if preparing || lockBusy { i.action = nil }
            scenes.addItem(i)
        }
        scene.submenu = scenes
        menu.addItem(scene)
        let snow = NSMenuItem(title: "Snow", action: nil, keyEquivalent: ""), sub = NSMenu()
        for (name, v) in Snow.menu {
            sub.addItem(item(name, #selector(setSnow(_:)), on: defaults.double(forKey: "snow") == v, value: v))
        }
        snow.submenu = sub
        menu.addItem(snow)
        let power = NSMenuItem(title: "Low Power Mode", action: nil, keyEquivalent: ""), modes = NSMenu()
        for m in LowPower.allCases {
            let i = item(m.title, #selector(setLowPower(_:)), on: m == lowPower, value: m.rawValue)
            if m == .auto { i.toolTip = "Follows the Low Power Mode of this Mac." }
            modes.addItem(i)
        }
        power.submenu = modes
        menu.addItem(power)
        let paper = NSMenuItem(title: "Wallpaper & Lock Screen" + (lockBusy ? " (preparing…)" : videoJob != nil ? " (updating video…)" : ""), action: nil, keyEquivalent: ""), choices = NSMenu()
        let chosen = wallpaper
        for w in Wallpaper.allCases {
            let i = item(w.title, #selector(chooseWallpaper), on: w == chosen, value: w.rawValue)
            i.toolTip = w.help
            if lockBusy { i.action = nil }
            choices.addItem(i)
        }
        paper.submenu = choices
        menu.addItem(paper)
        menu.addItem(item("Open at Login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit EmberPeak", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func stoke() { walls.forEach { $0.view.renderer.sim.stokeFire() } }
    @objc private func togglePause() { paused.toggle(); refresh() }
    @objc private func setSnow(_ s: NSMenuItem) { defaults.set(s.representedObject as? Double ?? 0.6, forKey: "snow"); refresh(); updateStill() }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch { show(error) }
    }
}
