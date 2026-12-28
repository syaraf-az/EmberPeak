import Foundation
import simd

struct Peak { var x, z, h, r: Float; var round = false }

/// The scenes to choose from. Each has its own camera and landscape here, its own ground in Scene.swift and props in
/// Props.swift, and its own colours and sky in Shaders.metal, where SCENE is the number below.
enum SceneKind: Int, CaseIterable {
    case dusk, sunrise, cave, starlight, morning

    /// Stored in the settings and in file names, so never change one.
    var id: String { String(describing: self) }

    var title: String {
        switch self {
        case .dusk: "Dusk on the Ledge"
        case .sunrise: "Sunrise Valley"
        case .cave: "Cave Above the Clouds"
        case .starlight: "Cabin Under the Stars"
        case .morning: "Snowy Morning"
        }
    }

    /// The scene picked in the menu.
    static var chosen: SceneKind {
        get { find(UserDefaults.standard.string(forKey: "scene")) ?? .dusk }
        set { UserDefaults.standard.set(newValue.id, forKey: "scene") }
    }

    /// The scene after --scene on the command line, or the first one.
    static func named(_ args: [String]) -> SceneKind {
        guard let i = args.firstIndex(of: "--scene"), i + 1 < args.count else { return .dusk }
        guard let kind = find(args[i + 1]) else {
            print("There is no scene \(args[i + 1]). Choose from: \(allCases.map(\.id).joined(separator: ", "))"); exit(2)
        }
        return kind
    }

    private static func find(_ id: String?) -> SceneKind? { allCases.first { $0.id == id } }

    /// Towards the light that falls on the landscape.
    var sunDir: F3 {
        switch self {
        case .dusk: simd_normalize(F3(-0.80, 0.40, 0.30))
        case .sunrise: simd_normalize(F3(-0.17, 0.125, -1))
        case .cave: simd_normalize(F3(0.86, 0.36, 0.34))
        case .starlight: simd_normalize(F3(-0.10, 0.10, -1))
        case .morning: simd_normalize(F3(0.80, 0.42, 0.10))
        }
    }

    /// Where the camera stands and how it looks: the main thing that sets the scenes apart. The fire is always at the
    /// same place in the world, so this also decides where it is in the picture and how large.
    struct View {
        var pos = F3(0.10, 2.35, 6.3)
        /// Turned to the right and up, in radians.
        var yaw: Float = 0, pitch: Float = -0.040
        /// Half the height of the picture, in degrees.
        var angle: Float = 20.5
        /// How far the camera moves with the cursor. More where the fire is further away, so near and far still shift apart.
        var sway: Float = 1
        /// On a narrow screen: the step to the left and the turn to the right that keep both the fire and the view in it.
        var slide: Float = 1.1, turn: Float = 0.026
        /// Raises the box of falling snow.
        var snow: Float = 0
    }

    var view: View {
        switch self {
        case .dusk: View()
        // from up the slope: a small camp, and the ground falling away behind it
        case .sunrise: View(pos: F3(2.3, 3.9, 13.6), pitch: -0.055, angle: 22, sway: 2.2, slide: 2.6, turn: 0.02)
        // from the back of the cave
        case .cave: View(pos: F3(1.7, 3.5, 15.5), pitch: 0.015, angle: 22, sway: 2.2, slide: 2.0, turn: 0)
        // nearly lying in the snow, looking up
        case .starlight: View(pos: F3(-3.5, 0.85, 5.6), pitch: 0.215, angle: 26, sway: 0.9, slide: -1.0, turn: 0.10, snow: 3)
        // from the hillside, looking down
        case .morning: View(pos: F3(-5.0, 7.6, 16.5), pitch: -0.175, angle: 22, sway: 2.6, slide: -2.4, turn: 0, snow: -3)
        }
    }

    /// The patch of ground around the camp, and how finely it is modelled.
    var plot: (x: ClosedRange<Float>, z: ClosedRange<Float>, cols: Int, rows: Int) {
        switch self {
        case .dusk: (-17...17, -9...6, 560, 330)
        case .sunrise: (-36...34, -21...15.5, 1100, 600)
        case .cave: (-26...28, -10...17.5, 860, 460)
        case .starlight: (-44...40, -17...7.5, 1200, 420)
        case .morning: (-36...30, -16...18.5, 1100, 620)
        }
    }

    /// Wooded ridges in the middle distance, sloping down into the valley. `r` is how broad the crest is, `h` how high.
    var spurs: [Peak] {
        self == .sunrise ? [Peak(x: -34, z: -140, h: 414, r: 58), Peak(x: 26, z: -165, h: 405, r: 42), Peak(x: 88, z: -150, h: 396, r: 46), Peak(x: 74, z: -260, h: 388, r: 60),
                            Peak(x: 165, z: -205, h: 402, r: 50), Peak(x: 250, z: -230, h: 392, r: 56), Peak(x: 190, z: -330, h: 384, r: 60)] : []
    }

    /// Height of the valley floor.
    var valley: Float { self == .starlight ? -150 : self == .morning ? -235 : -430 }
    /// How craggy the landscape is.
    var roughness: Float { self == .starlight ? 0.34 : self == .morning ? 0.8 : 1 }
    /// The same, for the slopes just below the ledge.
    var nearRoughness: Float { self == .starlight ? 0.34 : self == .morning ? 0.26 : self == .sunrise ? 0.62 : 1 }
    /// Trees only grow above this height, and there are at most this many.
    var treeLine: Float { self == .starlight || self == .morning ? -400 : -215 }
    var trees: Int { self == .starlight ? 3000 : self == .morning ? 5600 : self == .sunrise ? 1500 : 1100 }
    var treeSize: Float { self == .starlight ? 1.7 : self == .morning ? 1.35 : 1 }

    var peaks: [Peak] {
        switch self {
        case .dusk: [
            Peak(x: 700, z: -3400, h: 1180, r: 880),            // the hero peak
            Peak(x: 1330, z: -3750, h: 830, r: 640),
            Peak(x: 160, z: -3800, h: 740, r: 560),
            Peak(x: -2350, z: -5200, h: 1040, r: 900),
            Peak(x: -1500, z: -5900, h: 860, r: 800),
            Peak(x: -700, z: -8600, h: 1230, r: 1200),
            Peak(x: 2900, z: -6900, h: 1120, r: 1000),
            Peak(x: 4400, z: -6000, h: 1120, r: 900),
            Peak(x: -5200, z: -7800, h: 1400, r: 1250),
            Peak(x: 6900, z: -4800, h: 1150, r: 1000),
            Peak(x: -6500, z: -4300, h: 1050, r: 950),
            // wooded spurs close to the ledge
            Peak(x: -88, z: -150, h: 442, r: 92, round: true),
            Peak(x: 122, z: -250, h: 402, r: 135, round: true),
            Peak(x: 190, z: -680, h: 352, r: 230, round: true),
            Peak(x: -330, z: -900, h: 345, r: 260, round: true),
        ]
        case .sunrise: [
            Peak(x: 60, z: -3700, h: 980, r: 640),              // the pair right of the sun
            Peak(x: 800, z: -4500, h: 1220, r: 860),
            Peak(x: 1700, z: -5200, h: 1000, r: 800),
            Peak(x: -1950, z: -2500, h: 1750, r: 980),          // the slopes that close the valley on both sides
            Peak(x: 2500, z: -2500, h: 1620, r: 980),
            Peak(x: -1700, z: -7800, h: 720, r: 900),
            Peak(x: 3600, z: -7200, h: 1250, r: 1100),
            Peak(x: -5400, z: -5200, h: 1500, r: 1200),
            Peak(x: 6400, z: -4200, h: 1300, r: 1100),
            Peak(x: -120, z: -210, h: 436, r: 112, round: true),
            Peak(x: 210, z: -330, h: 385, r: 135, round: true),
            Peak(x: -420, z: -820, h: 420, r: 260, round: true),
        ]
        case .cave: [
            Peak(x: -330, z: -3600, h: 1090, r: 960),           // one great massif, islanded by cloud
            Peak(x: 330, z: -3450, h: 930, r: 560),
            Peak(x: -1150, z: -3900, h: 860, r: 640),
            Peak(x: 1080, z: -3300, h: 720, r: 480),
            Peak(x: -2900, z: -4600, h: 900, r: 640),
            Peak(x: 4700, z: -8800, h: 960, r: 900),
            Peak(x: 3500, z: -8300, h: 760, r: 700),
            Peak(x: -6000, z: -6200, h: 1050, r: 900),
            Peak(x: 7600, z: -6400, h: 900, r: 900),
        ]
        case .starlight: [
            Peak(x: -2300, z: -3300, h: 520, r: 1150, round: true),
            Peak(x: 1900, z: -4300, h: 500, r: 1500, round: true),
            Peak(x: -300, z: -6500, h: 420, r: 1700, round: true),
            Peak(x: 4600, z: -5000, h: 640, r: 1500, round: true),
            Peak(x: -5200, z: -4800, h: 760, r: 1700, round: true),
            Peak(x: -330, z: -420, h: 152, r: 190, round: true),
            Peak(x: 420, z: -520, h: 146, r: 230, round: true),
            Peak(x: 20, z: -950, h: 120, r: 380, round: true),
        ]
        case .morning: [
            Peak(x: -1500, z: -3300, h: 1010, r: 1050),         // falls away in one long slope to the right
            Peak(x: -250, z: -3900, h: 620, r: 640),
            Peak(x: 1000, z: -4300, h: 790, r: 700),
            Peak(x: 2300, z: -5000, h: 900, r: 900),
            Peak(x: -300, z: -7800, h: 1080, r: 1300),
            Peak(x: 1500, z: -8800, h: 1100, r: 1200),
            Peak(x: 4900, z: -4800, h: 1000, r: 900),
            Peak(x: -4600, z: -4200, h: 1300, r: 1000),
            Peak(x: -150, z: -260, h: 190, r: 120, round: true),
            Peak(x: 230, z: -420, h: 175, r: 170, round: true),
        ]
        }
    }
}
