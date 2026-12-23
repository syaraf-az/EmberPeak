import AppKit

let shaderURL = Bundle.main.url(forResource: "Shaders", withExtension: "metal")
    ?? URL(fileURLWithPath: "Resources/Shaders.metal")

if CommandLine.arguments.contains("--snapshot") {
    exit(Snapshot.runCommandLine(CommandLine.arguments, shaderURL: shaderURL))
}

if CommandLine.arguments.contains("--lockscreen") { exit(LockScreen.runCommandLine(CommandLine.arguments)) }
if CommandLine.arguments.contains("--record") { exit(Recorder.runCommandLine(CommandLine.arguments, shaderURL: shaderURL)) }
if CommandLine.arguments.contains("--check-start") { exit(Snapshot.checkStart(shaderURL: shaderURL)) }

let app = NSApplication.shared
let delegate = AppDelegate(shaderURL: shaderURL)
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
