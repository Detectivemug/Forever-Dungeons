struct MuzzleColors {
    var spikes, collar, eye: UInt32
    static let orange = MuzzleColors(spikes: 0xFF5722, collar: 0xD9382C, eye: 0xFF5722)
    static let green = MuzzleColors(spikes: 0x38D66B, collar: 0x7A3FE0, eye: 0xB6FF3A)
}

/// Muzzle is a hound that fights hunched over and runs on all fours. Uses Hush's skeleton bent forward; `sword` is the way the snout points.
extension HushPose {
    private static func hound(_ p: (Double, Double), _ n: (Double, Double), _ h: (Double, Double), _ hf: (Double, Double), _ hb: (Double, Double),
                              _ ff: (Double, Double), _ fb: (Double, Double), _ snout: Double) -> HushPose {
        HushPose(pelvis: Vec2(p.0, p.1), neck: Vec2(n.0, n.1), head: Vec2(h.0, h.1), frontHand: Vec2(hf.0, hf.1), backHand: Vec2(hb.0, hb.1),
                 frontFoot: Vec2(ff.0, ff.1), backFoot: Vec2(fb.0, fb.1), sword: snout, ownVine: true)
    }
    //                             pelvis      neck       head       front hand  back hand  front foot back foot  snout
    static let ripReady    = hound((-10, -32), (6, -52),  (18, -60), (-12, -72), (24, -38), (8, 0),    (-28, 0),  6)
    static let ripHit      = hound((-4, -32),  (15, -49), (28, -55), (50, -34),  (4, -30),  (18, 0),   (-32, 0),  8)
    static let ripTwoHit   = hound((-1, -32),  (18, -50), (31, -57), (8, -28),   (54, -42), (22, 0),   (-32, 0),  4)
    static let ripThreeHit = hound((3, -34),   (22, -56), (35, -65), (56, -70),  (50, -40), (28, 0),   (-32, 0),  -14)
    static let leapReady   = hound((-18, -24), (4, -34),  (18, -38), (26, -11),  (12, -9),  (-6, 0),   (-34, 0),  -10)
    static let leapHit     = hound((-14, -46), (18, -58), (32, -66), (54, -54),  (46, -36), (-40, -26), (-52, -40), 0)
    static let howlReady   = hound((-12, -30), (6, -44),  (18, -44), (24, -11),  (8, -11),  (8, 0),    (-26, 0),  30)
    static let howlHit     = hound((-6, -38),  (6, -64),  (14, -76), (26, -42),  (-22, -46), (10, 0),  (-24, 0),  -62)
    static let houndSweep  = hound((-8, -24),  (12, -34), (26, -39), (52, -9),   (4, -6),   (10, 0),   (-32, 0),  10)
    static let houndLying  = hound((0, -19),   (-26, -20), (-39, -17), (-10, -34), (-20, -36), (24, -12), (14, -18), 180)

    static func hound(_ role: Role, _ striking: Bool) -> HushPose? {
        switch role {
        case .down: return striking ? ripHit : ripReady
        case .ripTwo: return striking ? ripTwoHit : ripHit
        case .ripThree: return striking ? ripThreeHit : ripTwoHit
        case .special: return striking ? leapHit : leapReady
        case .up: return striking ? howlHit : howlReady
        case .sweep: return striking ? houndSweep : nil
        default: return nil
        }
    }

    /// Bends one of Hush's poses into a hound's.
    func asHound() -> HushPose {
        if ownVine { return self }
        var p = self
        p.sword = 4
        switch pose {
        case .flat: return .houndLying
        case .tucked: p.sword = 40; return p
        case .running where neck.x > 9:
            // Hands and feet take turns on the ground
            let bob = neck.y + 64
            p.pelvis = Vec2(-15, -40 + bob); p.neck = Vec2(15, -42 + bob); p.head = Vec2(30, -49 + bob * 0.6)
            p.frontFoot.x = frontFoot.x * 0.8 - 14; p.backFoot.x = backFoot.x * 0.8 - 14
            p.frontHand = Vec2(18 + backFoot.x * 0.75, min(-11, -11 + backFoot.y))
            p.backHand = Vec2(18 + frontFoot.x * 0.75, min(-11, -11 + frontFoot.y))
            return p
        default: break
        }
        let low = pose == .low || pose == .guardLow || pose == .lunging, bend = pose == .hurt || pose == .thrown ? 8.0 : (low ? 14 : 27)
        func turned(_ v: Vec2) -> Vec2 { (v - pelvis).rotated(bend) + pelvis + Vec2(-4, 0) }
        p.pelvis = pelvis + Vec2(-4, 0)
        p.neck = turned(neck); p.frontHand = turned(frontHand); p.backHand = turned(backHand)
        let ahead = (head - neck)
        p.head = p.neck + (pose == .hurt || pose == .thrown ? ahead * 1.05 : Vec2(13, -7))
        p.sword = pose == .hurt ? -35 : (pose == .thrown ? -100 : 4)
        p.frontHand.y = min(p.frontHand.y, -9); p.backHand.y = min(p.backHand.y, -9)
        return p
    }
}

enum MuzzleArt {
    static func draw(_ p: HushPose, _ c: MuzzleColors) -> [Shape] {
        let k = Ink.black, steel: UInt32 = 0xC9CED6, b = Bones(p, arm: 19, leg: 24), n = p.neck, h = p.head
        let along = Bones.angle(p.pelvis, n)
        func face(_ x: Path) -> Path { x.placed(at: h, rotated: p.sword) }
        /// Measured from the hips toward the shoulders, back side up.
        func back(_ x: Path) -> Path { x.placed(at: p.pelvis, rotated: along) }
        let long = (n - p.pelvis).length
        var out: [Shape] = [
            .line(back(Path(0, -3).q(-14, -8, -20, -24)), k, 7), .line(back(Path(-3, -5).q(-13, -10, -19, -22)), c.spikes, 2),
            .line(Bones.join(b.backArm, b.backLeg, b.frontLeg), k, 8), .fill(.circle(b.backArm[2], 5.5), k),
        ]
        var spikes = Path()
        for i in 0..<5 {
            let t = Double(i) / 4
            spikes.steps += back(Path(long * t - 7, -9).l(long * t - 12, -24 + 3 * abs(t - 0.6)).l(long * t + 4, -9).z()).steps
        }
        out += [.fill(spikes, c.spikes),
                .fill(back(Path(-9, -3).q(-6, -13, long * 0.5, -13).q(long + 4, -17, long + 9, -4).q(long + 9, 9, long - 2, 11).q(long * 0.4, 9, 2, 9).q(-9, 9, -9, -3).z()), k)]
        for l in [b.backLeg, b.frontLeg] {
            let turn = l[2].y > -4 ? 0 : clamp(Bones.angle(l[1], l[2]) - 90, -100, 100)
            out += [.line(Bones.part(l, 0.4, 0.82), steel, 8), .fill(Path.box(-4, -4, 14, 6, 3).placed(at: l[2], rotated: turn), k),
                    .fill(Path(9, -4).l(15, 1).l(8, 1).z().placed(at: l[2], rotated: turn), Ink.white)]
        }
        func paw(_ a: [Vec2]) -> [Shape] {
            let turn = Bones.angle(a[1], a[2])
            var claws = Path()
            for y in [-4.0, 0, 4] { claws.steps += Path(3, y - 1.8).l(17, y * 1.7).l(3, y + 1.8).z().placed(at: a[2], rotated: turn).steps }
            return [.line(Bones.part(a, 0.2, 0.6), c.spikes, 8.4), .fill(claws, Ink.white), .fill(.circle(a[2], 6), k)]
        }
        out += paw(b.backArm)
        out += [.line(Path(b.frontArm), k, 8)]
        out += paw(b.frontArm)
        out += [
            .fill(face(Path(-8, -5).l(-17, -21).l(-1, -10).z().m(-1, -9).l(-4, -25).l(7, -8).z()), k), .fill(face(Path(-9, -8).l(-13, -16).l(-6, -11).z()), c.spikes),
            .line(Path([n, h]), k, 12), .fill(.circle(h, 11), k),
            .fill(face(Path(4, -6).l(23, -1).q(27, 3, 23, 9).l(3, 11).z()), k), .line(face(Path(8, 5).l(11, 8).l(14, 5).l(17, 8).l(20, 5).l(23, 8)), Ink.white, 1.8),
            .line(face(Path(9, -7).l(9, 12).m(17, -5).l(17, 12).m(-3, 2).l(27, 2).m(9, 12).l(22, 12).q(29, 4, 22, -4).l(9, -7)), steel, 2),
            .fill(face(Path(1, -6).l(8, -4).l(2, -1.5).z()), c.eye),
            .line(back(Path(long - 1, -13).l(long + 2, 8)), c.collar, 5), .line(back(.circle(Vec2(long + 4, 12), 3)), steel, 2),
        ]
        return out
    }
}
