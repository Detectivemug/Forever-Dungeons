#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

enum Ink {
    static let black: UInt32 = 0x0D0F14, red: UInt32 = 0xE02A3A, darkRed: UInt32 = 0xA81526
    static let wrap: UInt32 = 0x4A5060, laser: UInt32 = 0x12C8F5, ghost: UInt32 = 0x7FDFF7, white: UInt32 = 0xFFFFFF
    static let brass: UInt32 = 0xC98A35, leather: UInt32 = 0x8D5A22, boot: UInt32 = 0x5A3714, acid: UInt32 = 0xB9EE2F
}

struct HushColors {
    var cloth, shade, laser, eye: UInt32
    static let red = HushColors(cloth: Ink.red, shade: Ink.darkRed, laser: Ink.laser, eye: 0xAEF2FF)
    static let pink = HushColors(cloth: 0x8E5BFF, shade: 0x5E35C4, laser: 0xFF3FB4, eye: 0xFFC6EA)
}

struct FumeColors {
    var acid, glass, bubble: UInt32
    static let green = FumeColors(acid: Ink.acid, glass: 0x5B7D16, bubble: 0xF3FFC0)
    static let orange = FumeColors(acid: 0xFF9A2E, glass: 0x8A4310, bubble: 0xFFE3B8)
}

enum HushArt {
    static let scale = 1.3

    private struct Limbs { var arms: [[Vec2]]; var legs: [[Vec2]] }

    private static func limbs(_ p: HushPose) -> Limbs {
        func bend(_ root: Vec2, _ end: Vec2, _ a: Double, _ b: Double, _ knee: Bool) -> [Vec2] {
            let j = joint(from: root, to: end, a, b, forward: knee)
            return [root, j.joint, j.end]
        }
        return Limbs(arms: [bend(p.neck, p.backHand, 16, 15, false), bend(p.neck, p.frontHand, 16, 15, false)],
                     legs: [bend(p.pelvis, p.backFoot, 24, 24, true), bend(p.pelvis, p.frontFoot, 24, 24, true)])
    }

    private static func strokes(_ lines: [[Vec2]]) -> Path {
        var path = Path()
        for l in lines { path.steps += Path(l).steps }
        return path
    }

    private static func ribbon(_ pts: [Vec2], width: Double) -> Path {
        var top: [Vec2] = [], bottom: [Vec2] = []
        for i in pts.indices {
            let a = pts[max(0, i - 1)], b = pts[min(pts.count - 1, i + 1)]
            let d = b - a, len = max(d.length, 0.001)
            let w = width * (1 - 0.75 * Double(i) / Double(pts.count - 1))
            let side = Vec2(-d.y / len * w, d.x / len * w)
            top.append(pts[i] + side)
            bottom.append(pts[i] - side)
        }
        return Path(top + bottom.reversed(), closed: true)
    }

    /// Plain outline used for the glowing copies a dash leaves behind.
    static func silhouette(_ p: HushPose) -> [Shape] {
        let l = limbs(p)
        return [.line(strokes(l.arms + l.legs + [[p.neck, p.pelvis]]), Ink.ghost, 6.5),
                .fill(.circle(p.head, 10.5), Ink.ghost)]
    }

    static func draw(_ p: HushPose, scarf: [[Vec2]], _ colors: HushColors = .red) -> [Shape] {
        let l = limbs(p), n = p.neck, h = p.head, k = Ink.black
        var out: [Shape] = [
            .fill(ribbon(scarf[0], width: 5), colors.cloth),
            .fill(ribbon(scarf[1], width: 4.2), colors.shade),
            .line(Path(n.x - 9, n.y - 6).l(p.pelvis.x - 9, p.pelvis.y + 3), 0x3A3F4B, 4.5),
            .line(strokes(l.arms + l.legs), k, 5.6),
            .line(Path([n, p.pelvis]), k, 7),
            .line(Path(p.pelvis.x - 4, p.pelvis.y - 3).l(p.pelvis.x + 5, p.pelvis.y - 2), colors.cloth, 3.5),
            .fill(Path(p.pelvis.x - 3, p.pelvis.y - 2).l(p.pelvis.x - 12, p.pelvis.y + 7).l(p.pelvis.x - 9, p.pelvis.y + 11)
                .l(p.pelvis.x, p.pelvis.y + 1).z(), colors.cloth),
        ]
        let wraps = (l.arms + l.legs).map { [lerp($0[1], $0[2], 0.45), lerp($0[1], $0[2], 0.8)] }
        out.append(.line(strokes(wraps), Ink.wrap, 6.4))
        // Head: hood with a pointed knot, glowing eye slit
        func face(_ path: Path) -> Path { path.placed(at: h, rotated: p.spin) }
        out += [
            .fill(.circle(h, 10.5), k),
            .fill(face(Path(-9, -5).q(-13, -13, -18, -13).q(-13, -8, -10, 3).z()), k),
            .fill(face(Path(-1, -5).l(10.5, -3).l(10.5, 1.5).l(1, 1).z()), colors.eye),
            .line(face(Path(4, -3.5).l(8, -1)), k, 2),
            .fill(Path(n.x - 5, n.y - 6).q(n.x + 2, n.y - 1, n.x + 7, n.y - 6).l(n.x + 6, n.y).q(n.x, n.y + 4, n.x - 5, n.y + 1).z(), colors.cloth),
        ]
        // Laser sword
        let hand = l.arms[1][2]
        func held(_ path: Path) -> Path { path.placed(at: hand, rotated: p.sword) }
        let reach = p.blade, lit = p.blade > 0.04 ? 1.0 : 0
        let blade = held(Path(8, 0).q(8 + 26 * reach, -5 * reach, 8 + 52 * reach, 3 * reach))
        out += [
            .line(blade, colors.laser, 11, alpha: 0.28 * lit), .line(blade, colors.laser, 6, alpha: lit), .line(blade, Ink.white, 2.4, alpha: lit),
            .line(held(Path(-7, 0).l(6, 0)), k, 4.5), .line(held(Path(7, -5).l(7, 5)), 0xC9CED6, 3),
            .fill(.circle(hand, 3.6), k),
        ]
        return out
    }
}

/// Where Fume's body parts are.
struct FumePose: Equatable {
    // head, neck, pelvis, back elbow, back hand, front elbow, front hand, back knee, back foot, front knee, front foot
    var points: [Vec2]
    var fall = 0.0      // 0 standing, 1 flat on the tank, negative = tipping forward
    var spin = 0.0      // degrees the whole body is turned, for rolls
    var nozzle = false  // holding out the gas hose
    var tool = -78.0    // the way Cryo's hammer points: 0 ahead, -90 up

    private static func make(_ p: [(Double, Double)], fall: Double = 0, nozzle: Bool = false) -> FumePose {
        FumePose(points: p.map { Vec2($0.0, $0.1) }, fall: fall, nozzle: nozzle)
    }
    static let idle = make([(10, -87), (4, -72), (-1, -35), (-15, -56), (-7, -38), (25, -60), (30, -40), (-14, -19), (-18, 0), (13, -19), (15, 0)])
    static let flinchHigh = make([(-23, -79), (-12, -69), (3, -35), (-28, -58), (-34, -40), (8, -60), (24, -74), (-11, -17), (-20, 0), (17, -20), (17, 0)])
    static let flinchLow = make([(25, -70), (14, -62), (-9, -35), (4, -44), (15, -38), (27, -46), (12, -34), (-19, -18), (-22, 0), (7, -21), (13, 0)])
    static let stagger = make([(-19, -80), (-14, -67), (-1, -34), (-31, -68), (-41, -80), (2, -76), (17, -88), (-12, -17), (-15, 0), (14, -23), (28, -7)])
    /// Feet knocked out from under him, sitting down backward.
    static let swept = make([(16, -72), (6, -60), (-4, -26), (-12, -74), (-26, -80), (24, -58), (36, -70), (14, -20), (24, -4), (18, -26), (34, -14)], fall: 0.3)
    static let down = make([(5, -86), (0, -72), (0, -35), (-13, -82), (-29, -92), (15, -60), (20, -42), (6, -16), (-13, -6), (14, -18), (-6, 0)], fall: 1)
    static let airborne = make([(-4, -84), (0, -70), (0, -35), (-14, -86), (-24, -98), (18, -80), (30, -94), (16, -30), (14, -10), (22, -34), (36, -22)], fall: 0.62)
    static let gettingUp = make([(20, -58), (11, -48), (-6, -26), (8, -30), (20, -8), (26, -36), (32, -14), (-18, -12), (-26, 0), (12, -20), (10, 0)])

    // head, neck, pelvis, back elbow, back hand, front elbow, front hand, back knee, back foot, front knee, front foot
    static let guardHigh = make([(3, -84), (0, -70), (-3, -35), (20, -66), (25, -88), (22, -58), (29, -78), (-15, -19), (-21, 0), (12, -19), (15, 0)])
    static let guardLow = make([(12, -62), (5, -50), (-6, -22), (22, -40), (32, -22), (24, -34), (35, -12), (-22, -14), (-24, 0), (14, -20), (17, 0)])
    static let hookReady = make([(0, -85), (-4, -70), (-4, -34), (-2, -52), (14, -56), (-26, -78), (-34, -96), (-17, -18), (-24, 0), (11, -20), (15, 0)])
    static let hookHit = make([(22, -80), (14, -66), (3, -33), (-4, -54), (-14, -40), (36, -72), (57, -70), (-13, -17), (-25, 0), (20, -20), (24, 0)])
    static let lowReady = make([(2, -72), (-3, -58), (-8, -27), (-20, -48), (-30, -34), (14, -46), (22, -34), (-18, -15), (-20, 0), (8, -30), (-4, -14)])
    static let lowHit = make([(-10, -68), (-10, -55), (-7, -26), (-28, -46), (-38, -30), (8, -46), (18, -58), (-17, -14), (-18, 0), (17, -18), (46, -6)])

    static let grabReady = make([(0, -82), (-4, -68), (-7, -33), (20, -46), (42, -34), (20, -82), (44, -100), (-17, -18), (-24, 0), (11, -20), (15, 0)])
    static let grabHold = make([(10, -82), (5, -68), (0, -34), (22, -72), (42, -80), (28, -64), (46, -72), (-14, -18), (-24, 0), (16, -20), (20, 0)])
    static let holdReady = make([(6, -84), (1, -70), (-2, -34), (22, -72), (42, -80), (-14, -60), (-2, -68), (-14, -18), (-24, 0), (15, -20), (19, 0)])
    static let holdHit = make([(17, -79), (11, -66), (2, -34), (24, -72), (42, -80), (36, -58), (58, -58), (-15, -18), (-25, 0), (18, -20), (23, 0)])
    static let victory = make([(2, -88), (0, -73), (-1, -35), (-22, -84), (-26, -106), (24, -84), (28, -106), (-14, -19), (-19, 0), (14, -19), (17, 0)])
    static let carried = make([(-10, -86), (-8, -71), (0, -36), (-28, -80), (-38, -94), (6, -86), (14, -104), (-10, -18), (-20, 2), (12, -22), (14, 0)])

    // The rest are only used when he's being played
    // head, neck, pelvis, back elbow, back hand, front elbow, front hand, back knee, back foot, front knee, front foot
    static let jog = make([(18, -83), (10, -69), (-1, -35), (-8, -50), (4, -40), (28, -56), (36, -42), (-14, -19), (-18, 0), (13, -19), (15, 0)])
    static let crouch = make([(17, -62), (10, -50), (-5, -23), (-10, -40), (2, -26), (28, -40), (36, -26), (-19, -14), (-21, 0), (16, -16), (17, 0)])
    static let rise = make([(8, -90), (3, -75), (-1, -38), (-14, -88), (-20, -104), (22, -86), (32, -100), (-12, -20), (-20, -4), (15, -30), (14, -12)])
    static let fall = make([(12, -86), (6, -72), (-1, -38), (-18, -74), (-30, -86), (26, -72), (40, -80), (-12, -22), (-14, -4), (16, -26), (20, -8)])
    static let charge = make([(26, -72), (17, -61), (-4, -34), (2, -46), (14, -38), (32, -54), (24, -38), (-18, -20), (-32, -2), (16, -22), (24, 0)])
    static let tuck = make([(16, -52), (8, -47), (-6, -26), (12, -30), (18, -20), (20, -34), (22, -20), (6, -20), (-2, -8), (10, -22), (8, -8)])
    static let lift = make([(2, -86), (0, -71), (-2, -35), (10, -92), (24, -106), (20, -90), (38, -104), (-15, -18), (-21, 0), (13, -19), (18, 0)])
    static let straightReady = make([(6, -86), (0, -71), (-3, -35), (18, -58), (28, -66), (-8, -56), (6, -62), (-16, -18), (-22, 0), (12, -19), (15, 0)])
    static let straightHit = make([(16, -83), (9, -69), (-1, -35), (-6, -52), (8, -58), (32, -68), (55, -72), (-16, -18), (-25, 0), (14, -19), (19, 0)])
    static let crossHit = make([(19, -78), (12, -65), (0, -34), (34, -58), (56, -56), (2, -50), (14, -62), (-17, -17), (-27, 0), (16, -19), (22, 0)])
    static let hayReady = make([(-2, -86), (-5, -71), (-5, -35), (14, -64), (26, -72), (-26, -78), (-34, -96), (-16, -18), (-22, 0), (11, -19), (14, 0)])
    static let hayHit = make([(26, -70), (17, -60), (1, -32), (-10, -56), (-22, -62), (38, -52), (56, -38), (-18, -16), (-30, 0), (20, -18), (27, 0)])
    static let bootReady = make([(0, -87), (-3, -72), (-3, -37), (-18, -60), (-8, -46), (16, -62), (26, -54), (-6, -19), (-8, 0), (16, -40), (10, -20)])
    static let bootHit = make([(-15, -82), (-11, -68), (0, -37), (-28, -60), (-38, -50), (6, -56), (20, -62), (-7, -19), (-12, 0), (24, -50), (46, -66)])
    static let upReady = make([(17, -64), (10, -52), (-6, -25), (14, -42), (26, -52), (2, -30), (12, -14), (-19, -14), (-23, 0), (14, -17), (17, 0)])
    static let upHit = make([(6, -92), (4, -76), (2, -39), (-12, -58), (-4, -44), (26, -88), (32, -112), (-10, -20), (-16, 0), (15, -20), (19, 0)])
    static let hammerReady = make([(0, -90), (-2, -75), (0, -39), (-12, -98), (-14, -116), (4, -98), (-4, -118), (-10, -24), (-20, -10), (16, -30), (14, -12)])
    static let hammerHit = make([(24, -76), (15, -66), (-1, -38), (32, -56), (44, -38), (36, -52), (48, -32), (-14, -26), (-26, -14), (16, -28), (14, -10)])
    static let flopReady = make([(8, -88), (3, -74), (-1, -38), (-14, -84), (-22, -98), (20, -84), (30, -98), (-12, -22), (-18, -8), (12, -26), (8, -10)], fall: -0.25)
    static let flopHit = make([(6, -90), (2, -75), (0, -38), (-20, -84), (-32, -98), (22, -86), (32, -102), (-8, -18), (-16, 0), (8, -18), (6, 2)], fall: -0.9)
    static let stompReady = make([(8, -88), (3, -74), (-1, -40), (-18, -80), (-30, -90), (22, -80), (34, -90), (4, -38), (-2, -22), (18, -44), (12, -26)])
    static let stompHit = make([(0, -90), (-1, -75), (-1, -40), (-20, -84), (-32, -96), (18, -84), (30, -96), (-2, -20), (4, 2), (13, -20), (16, 2)])
    static let hugReady = make([(8, -85), (3, -70), (-3, -34), (18, -76), (34, -88), (-2, -52), (12, -40), (-15, -18), (-21, 0), (12, -19), (16, 0)])
    static let barrelReady = make([(-6, -83), (-9, -69), (-7, -34), (14, -62), (24, -74), (-30, -62), (-42, -66), (-18, -17), (-27, 0), (10, -20), (15, 0)])
    static let barrelHit = make([(27, -76), (18, -64), (2, -33), (-8, -48), (4, -40), (42, -63), (66, -64), (-18, -16), (-32, 0), (20, -19), (28, 0)])
    static let poundReady = make([(4, -92), (1, -76), (-1, -38), (-6, -98), (4, -116), (14, -98), (14, -118), (-13, -20), (-18, 0), (13, -20), (16, 0)])
    static let poundHit = make([(24, -62), (14, -52), (-8, -30), (24, -32), (24, -7), (34, -36), (37, -8), (-20, -17), (-27, 0), (9, -18), (4, 0)])
    static let sprayReady = make([(0, -84), (-3, -70), (-5, -34), (-14, -54), (0, -46), (12, -52), (18, -44), (-17, -18), (-23, 0), (11, -19), (14, 0)], nozzle: true)
    static let sprayHit = make([(6, -85), (1, -70), (-3, -35), (-12, -54), (8, -48), (20, -59), (38, -62), (-15, -18), (-22, 0), (12, -19), (16, 0)], nozzle: true)

    static func attack(_ kind: AttackKind, striking: Bool) -> FumePose {
        switch kind {
        case .straight: return striking ? straightHit : straightReady
        case .hook: return striking ? crossHit : hugReady
        case .haymaker: return striking ? hayHit : hayReady
        case .boot: return striking ? bootHit : bootReady
        case .liftPunch: return striking ? upHit : upReady
        case .lowBoot: return striking ? lowHit : lowReady
        case .hammer: return striking ? hammerHit : hammerReady
        case .bellyFlop: return striking ? flopHit : flopReady
        case .stomp: return striking ? stompHit : stompReady
        case .bearHug: return striking ? grabHold : hugReady
        case .barrelFist: return striking ? barrelHit : barrelReady
        case .groundPound: return striking ? poundHit : poundReady
        case .gasLeak: return striking ? sprayHit : sprayReady
        case .move(let who, let role): return move(who, role, striking)
        default: return idle        // Hush's attacks
        }
    }

    /// Shifts the legs for a step. `phase` runs from 0 to 2 pi per stride.
    func stepping(_ phase: Double, reach: Double = 9) -> FumePose {
        var p = self
        let swing = sin(phase) * reach, lift = cos(phase)
        p.points[8] = p.points[8] + Vec2(swing, -max(0, lift) * 6)
        p.points[7] = p.points[7] + Vec2(swing * 0.6, -max(0, lift) * 4)
        p.points[10] = p.points[10] + Vec2(-swing, -max(0, -lift) * 6)
        p.points[9] = p.points[9] + Vec2(-swing * 0.6, -max(0, -lift) * 4)
        return p
    }

    static func blend(_ a: FumePose, _ b: FumePose, _ t: Double) -> FumePose {
        let mixed = FumePose(points: zip(a.points, b.points).map { lerp($0, $1, t) }, fall: lerp(a.fall, b.fall, t), tool: lerp(a.tool, b.tool, t))
        // Settle exactly, so a resting Fume costs nothing to draw.
        let close = zip(mixed.points, b.points).allSatisfy { ($0 - $1).length < 0.05 } && abs(mixed.fall - b.fall) < 0.002 && abs(mixed.tool - b.tool) < 0.1
        return close ? b : mixed
    }
}

enum FumeArt {
    static let scale = 1.36
    static let boots = 5.0      // the soles sit this far below the ankles

    static func draw(_ pose: FumePose, _ colors: FumeColors = .green) -> [Shape] {
        let k = Ink.black, q = pose.points
        let h = q[0], neck = q[1], pelvis = q[2]
        let mid = lerp(neck, pelvis, 0.5), spine = pelvis - neck
        let tilt = atan2(spine.y, spine.x) * 180 / .pi - 90
        func t(_ p: Path) -> Path { p.placed(at: mid, rotated: tilt) }
        func c(_ x: Double, _ y: Double, _ r: Double) -> Path { .circle(Vec2(x, y), r) }
        let hose = Path(h.x + 8, h.y + 9).q(h.x - 2, h.y + 25, mid.x - 22, mid.y - 30)
        var legs = Path([pelvis, q[7], q[8]])
        legs.steps += Path([pelvis, q[9], q[10]]).steps
        func boot(_ f: Vec2) -> Path {
            Path(f.x - 6, f.y + 5).l(f.x - 6, f.y - 7).l(f.x + 5, f.y - 7).q(f.x + 13, f.y - 5, f.x + 13, f.y + 5).z()
        }
        let hand = q[6]
        var shapes: [Shape] = [
            // Far arm
            .line(Path([neck, q[3], q[4]]), 0x23252D, 9.5), .fill(.circle(q[4], 7), 0x23252D),
            // Chem tank
            .line(t(Path(-22, -30).l(-22, -37).l(-12, -37)), Ink.leather, 4),
            .fill(t(.box(-37, -31, 27, 54, 9)), k), .fill(t(.box(-34, -26, 21, 44, 6)), colors.glass),
            .fill(t(Path(-34, -13).q(-29, -17, -23, -13).q(-17, -9, -13, -13).l(-13, 12).q(-13, 18, -19, 18).l(-28, 18).q(-34, 18, -34, 12).z()), colors.acid),
            .fill(t(c(-28, -4, 2.2)), colors.bubble), .fill(t(c(-20, 4, 3)), colors.bubble), .fill(t(c(-27, 10, 1.7)), colors.bubble),
            .line(t(Path(-31, -20).l(-31, 10)), Ink.white, 2, alpha: 0.6),
            .fill(t(.box(-39, -31, 31, 6, 2)), Ink.brass), .fill(t(.box(-39, 17, 31, 6, 2)), Ink.brass),
            .fill(t(c(-22, -38, 4.5)), 0xD9382C), .fill(t(c(-22, -38, 1.7)), k),
            // Belly, strap and belt
            .fill(t(Path(-10, -22).q(2, -29, 13, -20).q(24, -4, 19, 11).q(12, 24, 0, 23).q(-12, 23, -13, 10).z()), k),
            .line(t(Path(-11, -17).l(15, 13)), Ink.leather, 5), .line(t(Path(-12, 13).q(3, 20, 19, 12)), Ink.brass, 5),
            .fill(t(.box(0, 12, 9, 8, 1.5)), 0xFFD84A),
            // Legs and boots
            .line(legs, k, 10), .fill(boot(q[8]), Ink.boot), .fill(boot(q[10]), Ink.boot),
            // Head, hose and gas mask
            .fill(.circle(h, 12.5), k), .line(Path(h.x - 12, h.y - 3).l(h.x + 8, h.y - 7), Ink.leather, 3),
            .line(hose, k, 6.5), .line(hose, 0x8B9099, 3),
            .fill(Path(h.x + 3, h.y).q(h.x + 15, h.y - 1, h.x + 17, h.y + 6).q(h.x + 14, h.y + 13, h.x + 4, h.y + 10).z(), 0x6D727C),
            .fill(Path.box(-5, -4.5, 10, 9, 2).placed(at: Vec2(h.x + 16, h.y + 8.5), rotated: 20), Ink.brass),
            .fill(c(h.x + 7, h.y - 3, 5.6), Ink.brass), .fill(c(h.x + 7, h.y - 3, 3.9), colors.acid), .fill(c(h.x + 8.3, h.y - 4.3, 1.2), Ink.white),
            // Near arm
            .line(Path([neck, q[5], hand]), k, 10.5), .fill(.circle(hand, 9), Ink.boot),
            .line(Path(hand.x + 4, hand.y - 5).l(hand.x + 4, hand.y + 5), Ink.brass, 3.5),
        ]
        if pose.nozzle {
            shapes += [.line(Path(hand.x + 4, hand.y).l(hand.x + 18, hand.y), 0x8B9099, 6), .line(Path(hand.x + 18, hand.y - 5).l(hand.x + 18, hand.y + 5), k, 4)]
        }
        return tipped(shapes, pose, back: 37)
    }

    /// Falling over and rolling, the same way for every heavy fighter. `back` is how far they stick out behind.
    static func tipped(_ shapes: [Shape], _ pose: FumePose, back: Double) -> [Shape] {
        guard pose.fall != 0 || pose.spin != 0 else { return shapes }
        let q = pose.points, h = q[0], mid = lerp(q[1], q[2], 0.5), spine = q[2] - q[1]
        let tilt = atan2(spine.y, spine.x) * 180 / .pi - 90
        // Tips over, or turns in a roll. Whichever part is lowest rests on the floor, so he never floats as he falls.
        let angle = -82 * pose.fall + pose.spin
        var corners = [Vec2(-back, -31), Vec2(-back, 23), Vec2(-10, 23)].map { $0.rotated(tilt) + mid }
        for f in [q[8], q[10]] { corners += [Vec2(f.x - 6, f.y + 5), Vec2(f.x + 13, f.y + 5)] }
        if pose.spin != 0 || pose.fall < 0 { corners += [h + Vec2(0, -12.5).rotated(-angle + 180), mid + Vec2(0, -28).rotated(-angle + 180)] }
        let lowest = corners.map { $0.rotated(angle).y }.max() ?? 0
        // A roll turns around the belly, so he travels in a straight line.
        let middle = Vec2(0, -34), sideways = pose.spin == 0 ? 34 * pose.fall : middle.x - middle.rotated(angle).x
        let move = Vec2(sideways, boots - lowest)
        return shapes.map {
            var s = $0
            s.path = s.path.placed(at: move, rotated: angle)
            return s
        }
    }
}
