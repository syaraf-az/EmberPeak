# EmberPeak

A real-time 3D wallpaper for macOS: a campfire on a snowy cliff at dusk, cel-shaded. Swift + Metal, no dependencies.
All geometry, textures and motion are generated in code.

![A campfire on a snowy cliff at dusk, with cel-shaded mountains behind it](docs/screenshot.jpg)

## Build and run

Needs an Apple silicon Mac and Xcode. Developed and tested only on macOS 27.2 with Xcode 27.3, on an M5 Max.

The project is set to allow macOS 15 or later, and its format needs at least Xcode 16, but nothing older than the versions
above has been tried. The lock screen video is the part most likely to break on another macOS version, because it relies on
undocumented behaviour. Reports from other setups are welcome.

Open `EmberPeak.xcodeproj` and press Run, or from a terminal:

    ./build.sh && open build/EmberPeak.app

Run uses the Release configuration, because generating the scene takes over ten seconds in Debug.

It replaces your desktop picture with a matching still (see [Still wallpaper](#still-wallpaper)). To go back, choose
Wallpaper & Lock Screen > Don't Change My Wallpaper in its menu and pick your own in System Settings.

Quit, pause, snow amount, Low Power Mode and Open at Login are in the flame icon in the menu bar.

## What it reacts to

- Moving the cursor shifts the camera; fast sweeps blow the snow, flame and trees.
- Clicking the fire (on bare desktop) stokes it. Clicking elsewhere on the desktop sends out a gust.

It uses the cursor position and left mouse clicks only, so it needs no permissions.

## Power

60 fps, 40 fps on a 120 Hz display while the cursor rests or is on another screen, 24 fps in Low Power Mode, which follows
the Mac's own unless you set it in the menu. Snow and embers get motion blur to match the rate. Drawing stops when windows
cover the desktop, the display sleeps or the screen is locked. On battery the scene is drawn at 80% resolution.

It never draws more pixels than the panel has, even when macOS works at a larger size and shrinks the result to fit.

When frames reach the screen late because the GPU is busy, `EmberPeak/Governor.swift` lowers the resolution on every display
(down to 50%), then the frame rate, and climbs back when there is room. The level is remembered per set of displays.

## Still wallpaper

The app sets the system wallpaper to a picture of the scene's opening moment, one per screen size and snow amount.
It always starts on that same moment, fades in over the picture, then eases into motion. Quitting always plays the same
ending: the scene blends into the last moments before the picture, slows down and stops exactly on it.
If the lock screen video is the wallpaper instead, quitting restarts Apple's wallpaper processes behind the ending, so the
video goes back to its first frame, which is the same moment. There is one video for all screens, recorded as wide as the
widest one connected, and macOS cuts off its sides on the others. After
connecting a wider or sharper screen, or updating to a version that changes the scene, choose Moving Video again to record a
new one. Until then the scene zooms to match a cropped video while it starts and ends.
Pictures live in `~/Library/Application Support/EmberPeak`, next to `previous-wallpaper-settings.plist`, a copy of the
wallpaper settings from before the first change. Pictures from earlier builds are deleted once no Space shows them.
Choosing Wallpaper & Lock Screen > Don't Change My Wallpaper in the menu opens Wallpaper settings so you can pick another one.

## Lock screen

Wallpaper & Lock Screen > Moving Video in the menu adds EmberPeak to the aerials in System Settings > Wallpaper > Landscape
and opens that page, where you pick it. The lock screen then plays a 24 second loop of the scene. It is a recording, so it
does not react to input. "Still Picture" replaces it as the wallpaper; "Don't Change My Wallpaper" also removes it.

This is not supported by Apple. macOS normally reads its aerials from a list inside the system; an undocumented
preference (`AerialManifestLocalPathOverride` in `com.apple.wallpaper.aerial`) points it at our copy of that list with one
entry added. Nothing of Apple's is changed. After a macOS update the tick moves away: choose Moving Video again to rebuild the copy, so
new Apple aerials show up too. Adding or removing restarts Apple's two wallpaper processes, so the desktop may flash.

The video has to be HEVC with temporal layers (`NumberOfTemporalLayers` in `EmberPeak/Recorder.swift`). Apple's player slows
an aerial to a stop by dropping layers; without them it plays once, logs `VideoSampleReadingErrors Code=4` and stays black.

If the lock screen looks frozen, check **Show on all Spaces** in System Settings > Wallpaper first. macOS shows the wallpaper
of the Space you lock from, and a Space still set to the EmberPeak picture looks just like a paused video.

After changing how the scene looks: `EmberPeak --lockscreen record`, then `--lockscreen add` (also `remove`, `status`).

## Layout

- `EmberPeak.xcodeproj`: the Xcode project. The version number is in the target's build settings.
- `EmberPeak/Scene.swift`: terrain, ledge, rocks, logs, trees
- `EmberPeak/Snow.swift`: snow levels and the Auto cycle (4 minutes per level, 1 minute to change)
- `EmberPeak/Simulation.swift`: camera, wind, fire, snow, embers, input reactions
- `EmberPeak/Ending.swift`: what plays on quit
- `EmberPeak/Renderer.swift`, `EmberPeak/Shaders.metal`: drawing. Shaders compile at launch, so no Metal toolchain is needed;
  the project copies the file as text instead of compiling it.
- `EmberPeak/StillWallpaper.swift`: the matching system wallpaper
- `EmberPeak/LockScreen.swift`, `EmberPeak/Recorder.swift`: the lock screen entry and its video
- `EmberPeak/App.swift`: desktop window, menu, pausing
- `tools/make-icon.swift`: draws the app icon. After changing it, run `swift tools/make-icon.swift` to update `EmberPeak/Assets.xcassets`.

## Checking changes

    build/EmberPeak.app/Contents/MacOS/EmberPeak --snapshot out.png [--size 1728x1117] [--seconds 8]
        [--cursor x,y] [--click x,y] [--sweep] [--scale 1]      # coordinates run from -1 to 1
    build/EmberPeak.app/Contents/MacOS/EmberPeak --check-start  # still vs live scene, starting and quitting
    build/EmberPeak.app/Contents/MacOS/EmberPeak --diagnose     # live frame counts, never pauses when covered

## Sharing

`./package.sh` builds `dist/EmberPeak-<version>.zip` with the app and `docs/read-me-first.txt`. It is signed ad hoc, so macOS
blocks the first launch until the person clicks Open Anyway in Privacy & Security. Avoiding that needs a paid Apple Developer
account (Developer ID signing and notarization).

## License

[MIT](LICENSE)
