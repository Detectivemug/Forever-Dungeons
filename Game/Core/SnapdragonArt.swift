#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

struct SnapdragonColors {
    var petal, light, jaw, mouth, spot: UInt32
    static let pink = SnapdragonColors(petal: 0xFF4F9A, light: 0xFF8FC0, jaw: 0xFF4F9A, mouth: 0x8A1450, spot: 0xFFD0E4)
    static let violet = SnapdragonColors(petal: 0x8A5BFF, light: 0xB99AFF, jaw: 0x8A5BFF, mouth: 0x3A1A8A, spot: 0xDCCBFF)
}

/// Snapdragon uses Hush's skeleton. `frontHand` is where the vine meets the plant's head, `sword` is the way it points,
/// and `blade` is how wide the jaws are open: 0 shut, 1 wide, -1 not showing (it's underground).
extension HushPose {
    private static func vine(_ p: (Double, Double), _ n: (Double, Double), _ h: (Double, Double), _ jaw: (Double, Double), _ hb: (Double, Double),
                             _ ff: (Double, Double), _ fb: (Double, Double), _ angle: Double, _ open: Double) -> HushPose {
        HushPose(pelvis: Vec2(p.0, p.1), neck: Vec2(n.0, n.1), head: Vec2(h.0, h.1), frontHand: Vec2(jaw.0, jaw.1), backHand: Vec2(hb.0, hb.1),
                 frontFoot: Vec2(ff.0, ff.1), backFoot: Vec2(fb.0, fb.1), sword: angle, blade: open, ownVine: true)
    }
    //                             pelvis     neck       head       jaws        back hand   front foot back foot  angle open
    static let snapReady      = vine((-4, -38), (0, -66),  (4, -80),  (20, -72),  (-18, -50), (14, 0),   (-27, 0),  -30, 1)
    static let snapHit        = vine((1, -37),  (9, -65),  (15, -78), (52, -62),  (-14, -58), (20, 0),   (-28, 0),  0, 0.15)
    static let chompReady     = vine((-2, -37), (4, -64),  (10, -77), (22, -36),  (-16, -56), (18, 0),   (-28, 0),  30, 1)
    static let chompHit       = vine((5, -36),  (14, -61), (21, -73), (56, -52),  (-14, -64), (25, 0),   (-29, 0),  -8, 0.1)
    static let thrashReady    = vine((-7, -38), (-4, -66), (-1, -80), (-26, -96), (14, -56),  (13, 0),   (-28, 0),  -140, 0.8)
    static let thrashHit      = vine((7, -34),  (18, -58), (27, -69), (80, -44),  (-16, -56), (31, 0),   (-32, 0),  12, 0.7)
    static let thornKickReady = vine((-2, -41), (-5, -68), (-3, -82), (-22, -78), (-22, -52), (14, -28), (-8, 0),   -150, 0.4)
    static let thornKickHit   = vine((5, -43),  (-12, -62), (-17, -75), (-40, -70), (6, -44), (42, -78), (-3, 0),   -165, 0.9)
    static let upBiteReady    = vine((-4, -22), (7, -44),  (14, -56), (26, -16),  (-8, -26),  (18, 0),   (-24, 0),  10, 0.9)
    static let upBiteHit      = vine((4, -41),  (8, -68),  (12, -82), (42, -86),  (-14, -52), (17, 0),   (-20, 0),  -62, 0.3)
    static let vineSweepReady = vine((-6, -21), (0, -45),  (5, -58),  (-26, -14), (12, -30),  (14, 0),   (-22, 0),  170, 0.4)
    static let vineSweepHit   = vine((-4, -20), (10, -42), (18, -53), (64, -17),  (-12, -46), (24, 0),   (-28, 0),  2, 0.25)
    static let diveBiteReady  = vine((-3, -44), (0, -71),  (4, -85),  (-10, -108), (-18, -62), (8, -16), (-18, -8), -110, 1)
    static let diveBiteHit    = vine((-2, -44), (9, -69),  (17, -80), (44, -30),  (-18, -76), (6, -16),  (-24, -16), 48, 0.15)
    static let pounceReady    = vine((-2, -44), (-1, -71), (2, -85),  (-24, -80), (-14, -54), (12, -28), (-8, -18), -160, 0.4)
    static let pounceHit      = vine((0, -44),  (-9, -69), (-9, -83), (-36, -84), (10, -56),  (42, -25), (-2, -24), -170, 0.8)
    static let pinwheelReady  = vine((-1, -42), (2, -66),  (6, -78),  (22, -58),  (-16, -46), (14, -14), (-10, -12), -10, 0.6)
    static let pinwheelHit    = vine((0, -44),  (2, -70),  (4, -83),  (52, -60),  (-24, -74), (12, -16), (-14, -10), 0, 1)
    static let vineGrabReady  = vine((-3, -36), (4, -62),  (10, -75), (14, -88),  (-14, -48), (18, 0),   (-27, 0),  -70, 1)
    static let vineHold       = vine((-2, -36), (6, -63),  (12, -76), (36, -70),  (-15, -50), (20, 0),   (-28, 0),  6, 0.45)
    static let vineChewReady  = vine((-4, -36), (4, -63),  (10, -76), (32, -78),  (-15, -50), (20, 0),   (-28, 0),  0, 1)
    static let vineChew       = vine((2, -36),  (11, -61), (18, -74), (42, -66),  (-15, -54), (23, 0),   (-28, 0),  10, 0.15)
    static let vineLift       = vine((-2, -37), (1, -65),  (5, -79),  (24, -98),  (-16, -48), (17, 0),   (-24, 0),  -50, 0.4)
    static let lashReady      = vine((-9, -35), (-7, -62), (-4, -76), (-30, -80), (14, -58),  (14, 0),   (-30, 0),  -165, 0.5)
    static let lashHit        = vine((4, -36),  (13, -63), (20, -76), (116, -66), (-20, -68), (24, 0),   (-32, 0),  0, 0.95)
    static let skyReady       = vine((-4, -24), (3, -48),  (8, -61),  (22, -44),  (-14, -30), (15, 0),   (-24, 0),  -70, 0.5)
    static let skyHit         = vine((-2, -39), (-2, -68), (-3, -82), (28, -130), (-22, -48), (13, 0),   (-22, 0),  -74, 0.8)
    static let rootReady      = vine((-4, -34), (2, -60),  (7, -73),  (24, -84),  (-18, -46), (14, 0),   (-26, 0),  60, 0.3)
    static let rootHit        = vine((-6, -25), (11, -46), (20, -57), (27, 2),    (-14, -48), (12, 0),   (-28, 0),  90, -1)

    static func vine(_ kind: AttackKind, _ striking: Bool) -> HushPose? {
        switch kind {
        case .snap: return striking ? snapHit : snapReady
        case .chomp: return striking ? chompHit : chompReady
        case .thrash: return striking ? thrashHit : thrashReady
        case .thornKick: return striking ? thornKickHit : thornKickReady
        case .upBite: return striking ? upBiteHit : upBiteReady
        case .vineSweep: return striking ? vineSweepHit : vineSweepReady
        case .diveBite: return striking ? diveBiteHit : diveBiteReady
        case .pounce: return striking ? pounceHit : pounceReady
        case .pinwheel: return striking ? pinwheelHit : pinwheelReady
        case .vineGrab: return striking ? vineHold : vineGrabReady
        case .vineLash: return striking ? lashHit : lashReady
        case .skyBite: return striking ? skyHit : skyReady
        case .rootTrap: return striking ? rootHit : rootReady
        default: return nil
        }
    }

    /// Gives one of Hush's poses a vine arm. The plant has a mind of its own, so it sways and snaps while standing around.
    func withVine(_ clock: Double) -> HushPose {
        if ownVine { return self }
        func with(_ x: Double, _ y: Double, _ angle: Double, _ open: Double) -> HushPose {
            var p = self
            p.frontHand = neck + Vec2(x, y)
            p.sword = angle
            p.blade = open
            return p
        }
        switch pose {
        case .plain:
            let nibble = max(0, sin(clock * 2.1)) * max(0, sin(clock * 13))
            return with(40 + sin(clock * 1.7) * 2.5, -1 + sin(clock * 2.6) * 3, -20 + sin(clock * 1.9) * 7, 0.5 + 0.5 * nibble)
        case .running: return with(36, 5, 0, 0.6)
        case .low: return with(34, -2, -12, 0.4)
        case .guardHigh: return with(33, 10, -84, 0)
        case .guardLow: return with(31, 24, -80, 0)
        case .hurt: return with(18, -34, -65, 1)
        case .thrown: return with(6, -34, -100, 1)
        case .flat: return with(38, -4, 8, 0.1)
        case .tucked: return with(8, 16, 80, 0)
        case .lunging: return with(42, 6, 4, 1)
        case .cheering: return with(20, -46, -75, 1)
        case .airborne: return with(34, -18, -38, 0.7)
        }
    }
}

enum SnapdragonArt {
    static func draw(_ p: HushPose, _ colors: SnapdragonColors) -> [Shape] {
        let k = Ink.black, n = p.neck, h = p.head, w = p.pelvis, spin = p.spin
        func limb(_ root: Vec2, _ end: Vec2, _ a: Double, _ b: Double, _ knee: Bool) -> [Vec2] {
            let j = joint(from: root, to: end, a, b, forward: knee)
            return [root, j.joint, j.end]
        }
        let arm = limb(n, p.backHand, 16, 15, false), back = limb(w, p.backFoot, 24, 24, true), front = limb(w, p.frontFoot, 24, 24, true)
        func path(_ lines: [[Vec2]]) -> Path {
            var out = Path()
            for l in lines { out.steps += Path(l).steps }
            return out
        }
        var out: [Shape] = []
        for i in 0..<8 {
            out.append(.fill(petal.placed(at: h, rotated: Double(i) * 45 + 10 + spin), i % 2 == 1 ? colors.petal : colors.light))
        }
        out += [.line(path([arm, back, front]), k, 5.8), .line(Path([n, w]), k, 7.5)]
        // Coat tails, hanging away from the chest
        let spine = n - w, lean = atan2(spine.y, spine.x) * 180 / .pi + 90
        out.append(.fill(Path(-5, -6).q(-16, 6, -17, 19).l(-8, 15).l(-1, 20).l(4, -5).z().placed(at: w, rotated: lean * 0.6), 0x1D7A63))
        // A vine winds around the front leg
        var winds = Path()
        for t in [0.12, 0.45, 0.8] {
            let c = lerp(front[1], front[2], t)
            winds.steps += Path(c.x - 5, c.y + 1).q(c.x + 1, c.y - 1, c.x + 4, c.y - 5).steps
        }
        out.append(.line(winds, 0x57C86A, 2.8))
        // Serum bulb on the chest
        let bulb = lerp(n, w, 0.4)
        out += [.fill(.circle(bulb, 6.5), 0x0A3B33), .fill(.circle(bulb, 4.7), 0x6FF0C0), .fill(.circle(bulb + Vec2(1.4, -1.6), 1.3), Ink.white)]
        func face(_ x: Path) -> Path { x.placed(at: h, rotated: spin) }
        var eye = Path.circle(.zero, 1)
        eye.steps = eye.steps.map { Self.stretch($0, 3, 4, Vec2(5, -1)) }
        out += [.fill(.circle(h, 10.5), k), .fill(face(eye), 0xB8FFD9), .line(face(Path(1, -7).l(9, -5)), k, 2.5)]

        // The vine: leaves the shoulder, sags when it's slack, and enters the head from behind
        let jaw = p.frontHand, aim = Vec2(1, 0).rotated(p.sword), length = (jaw - n).length
        let slack = clamp((75 - length) / 45, 0, 1)
        let a = n + (jaw - n) * 0.3 + Vec2(0, 14 + 20 * slack).rotated(spin), b = jaw - aim * (14 + length * 0.22)
        var vine = Path(n.x, n.y)
        vine.steps.append(.cubic(a, b, jaw))
        out += [.line(vine, 0x14532F, 9), .line(vine, 0x2F9E4F, 6), .line(vine, 0x8BE07A, 1.6)]
        for (i, t) in [0.3, 0.55, 0.78].enumerated() {
            let s = 1 - t
            let spot = n * (s * s * s) + a * (3 * s * s * t) + b * (3 * s * t * t) + jaw * (t * t * t)
            let way = (a - n) * (s * s) + (b - a) * (2 * s * t) + (jaw - b) * (t * t)
            let angle = atan2(way.y, way.x) * 180 / .pi
            out.append(.fill(leaf.placed(at: spot, rotated: angle + (i % 2 == 0 ? 55 : -55)), 0x57C86A))
        }

        // The head at the end of it. Shrinks away when it dives underground.
        let size = clamp(1 + p.blade, 0, 1) * 1.05, open = 4 + 28 * clamp(p.blade, 0, 1)
        func put(_ x: Path, _ turn: Double = 0) -> Path {
            var y = x
            y.steps = y.steps.map { Self.stretch($0, size, size, .zero) }
            return y.placed(at: jaw, rotated: p.sword + turn)
        }
        out.append(.fill(put(collar), 0x2F9E4F))
        for side in [-1.0, 1] {
            let turn = -open * side
            func f(_ x: Path) -> Path {
                var y = x
                y.steps = y.steps.map { Self.stretch($0, 1, side, .zero) }
                return put(y, turn)
            }
            out += [.fill(f(lip), colors.jaw), .fill(f(gums), colors.mouth), .fill(f(teeth), Ink.white)]
            if side == 1 { out.append(.fill(f(spots), colors.spot)) }
        }
        out.append(.fill(put(.circle(Vec2(-2, 0), 5)), 0x2F9E4F))
        return out
    }

    private static func stretch(_ s: PathStep, _ x: Double, _ y: Double, _ o: Vec2) -> PathStep {
        func f(_ p: Vec2) -> Vec2 { Vec2(p.x * x + o.x, p.y * y + o.y) }
        switch s {
        case .move(let a): return .move(f(a))
        case .line(let a): return .line(f(a))
        case .quad(let a, let b): return .quad(f(a), f(b))
        case .cubic(let a, let b, let c): return .cubic(f(a), f(b), f(c))
        case .close: return .close
        }
    }

    private static let petal = Path(0, -5).q(9, -10, 22, -5).q(26, 0, 22, 5).q(9, 10, 0, 5).z()
    private static let leaf = Path(0, 0).q(6, -8, 16, -1).q(8, 6, 0, 0).z()
    private static let collar = Path(-5, 0).q(-16, -14, -12, -20).q(-2, -14, 2, -4).z().m(-5, 0).q(-16, 14, -12, 20).q(-2, 14, 2, 4).z()
    private static let lip = Path(-3, 0).q(2, -19, 20, -15).q(31, -11, 33, -1).q(16, -4, -3, 0).z()
    private static let gums = Path(2, -1).q(16, -5, 32, -1).q(18, -9, 4, -4).z()
    private static let teeth: Path = {
        var p = Path()
        for a in [11.0, 17, 23, 28] { p.steps += Path(a, -2.5).l(a + 2.4, 4).l(a + 4.8, -2.5).z().steps }
        return p
    }()
    private static let spots: Path = {
        var p = Path.circle(Vec2(12, -10), 2.4)
        p.steps += Path.circle(Vec2(20, -10.5), 1.9).steps
        return p
    }()

    /// Root trap's thorns. `age` is seconds since they burst out; before that the floor only bulges, as a warning.
    static func thorns(age: Double) -> [Shape] {
        let up = clamp(age / 0.06, 0, 1) * (1 - clamp((age - 0.24) / 0.2, 0, 1)), mound = clamp((age + 0.3) / 0.2, 0, 1) * (1 - clamp((age - 0.3) / 0.2, 0, 1))
        var shapes: [Shape] = [.fill(Path(-72, 3).q(-52, 3 - 16 * mound, -30, 3 - 8 * mound).q(0, 3 - 20 * mound, 30, 3 - 8 * mound).q(52, 3 - 16 * mound, 72, 3).z(), 0x14532F)]
        for (x, height, lean) in [(-52.0, 44.0, -14.0), (-28, 66, -6), (0, 84, 2), (27, 62, 7), (52, 42, 15)] {
            let t = height * up
            func put(_ p: Path) -> Path { p.placed(at: Vec2(x, 0), rotated: lean) }
            shapes += [.fill(put(Path(-8, 3).q(-3, -t / 2, 0, -t).q(5, -t / 2, 8, 3).z()), 0x2F9E4F),
                       .fill(put(Path(1, 3).q(4, -t / 2, 0, -t).q(6, -t / 2, 8, 3).z()), 0x14532F),
                       .line(put(Path(-4, -t * 0.3).l(-4 - 7 * up, -t * 0.3 - 5 * up).m(4, -t * 0.5).l(4 + 7 * up, -t * 0.5 - 5 * up)), 0x57C86A, 2.6 * up)]
        }
        return shapes
    }
}
