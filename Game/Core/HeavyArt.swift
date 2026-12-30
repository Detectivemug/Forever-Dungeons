struct PistonColors {
    var trim: UInt32
    static let orange = PistonColors(trim: 0xFF7A2F), blue = PistonColors(trim: 0x2F8FFF)
}
struct CryoColors {
    var suit, coolant, ice, light, dark: UInt32
    static let blue = CryoColors(suit: 0x2F6F9F, coolant: 0x3AA6D8, ice: 0x8FE3FF, light: 0xE6FBFF, dark: 0x4DBBE6)
    static let violet = CryoColors(suit: 0x5A3A92, coolant: 0xB46BFF, ice: 0xC79BFF, light: 0xF0E2FF, dark: 0x8A4DE0)
}

/// Piston and Cryo move like Fume. These are the poses that are theirs alone.
extension FumePose {
    private func aim(_ angle: Double) -> FumePose { var p = self; p.tool = angle; return p }
    private func hand(_ x: Double, _ y: Double, elbow: Vec2? = nil) -> FumePose {
        var p = self
        p.points[6] = Vec2(x, y)
        p.points[5] = elbow ?? lerp(p.points[1], p.points[6], 0.5) + Vec2(-2, 6)
        return p
    }
    private static func pose(_ p: [(Double, Double)]) -> FumePose { FumePose(points: p.map { Vec2($0.0, $0.1) }) }

    static let strokeReady = barrelReady.hand(18, -60)
    static let strokeHit = pose([(22, -80), (14, -67), (-1, -34), (-6, -50), (8, -44), (50, -66), (98, -66), (-18, -17), (-31, 0), (16, -20), (22, 0)])
    static let hammerDown = pose([(24, -62), (14, -53), (-6, -30), (0, -40), (12, -34), (36, -36), (44, -13), (-20, -16), (-28, 0), (16, -18), (18, 0)])
    static let freezeHit = pose([(18, -70), (11, -57), (-5, -32), (18, -40), (30, -30), (26, -44), (38, -28), (-17, -17), (-26, 0), (14, -20), (14, 0)])
    static let frostReach = pose([(18, -76), (11, -63), (-1, -34), (32, -54), (52, -46), (-4, -46), (-14, -34), (-17, -17), (-28, 0), (16, -19), (22, 0)])
    static let curl = pose([(4, -78), (0, -66), (-4, -33), (16, -56), (18, -72), (20, -50), (24, -60), (-15, -18), (-20, 0), (12, -19), (15, 0)])
    static let burst = pose([(4, -90), (0, -74), (-1, -36), (-20, -74), (-34, -84), (22, -72), (36, -76), (-15, -19), (-22, 0), (14, -19), (19, 0)])

    static func move(_ who: Fighter, _ role: Role, _ striking: Bool) -> FumePose {
        func a(_ ready: FumePose, _ hit: FumePose) -> FumePose { striking ? hit : ready }
        if who == .piston {
            switch role {
            case .one: return a(guardHigh, crossHit.hand(20, -58))                  // the ordinary fist
            case .two: return a(hugReady.hand(6, -58), straightHit)
            case .three: return a(hayReady.hand(-16, -72), hayHit.hand(60, -44))
            case .up: return a(upReady.hand(4, -22), upHit.hand(34, -108))
            case .special: return a(strokeReady, strokeHit)
            case .down: return a(poundReady.hand(22, -104), hammerDown)
            default: break
            }
        } else {
            switch role {
            case .one: return a(straightReady.aim(-110), straightHit.hand(44, -58).aim(-68))    // shoves the hammer forward
            case .two: return a(hugReady.aim(-120), crossHit.aim(-115))
            case .three: return a(hayReady.aim(-160), hayHit.hand(34, -46).aim(8))
            case .rise: return a(upReady.aim(40), upHit.hand(28, -84).aim(-58))
            case .sweep: return a(lowReady.aim(-60), lowHit.aim(-80))
            case .air: return a(hammerReady.hand(-2, -92).aim(-130), hammerHit.hand(28, -48).aim(42))
            case .airForward: return a(flopReady.aim(-120), flopHit.aim(-60))
            case .special: return a(hugReady.aim(-130), frostReach.aim(-150))
            case .up: return a(curl.aim(-85), burst.aim(-70))
            case .down: return a(poundReady.hand(8, -96).aim(-125), freezeHit.aim(20))
            default: break
            }
        }
        let same: AttackKind = [Role.one: .straight, .two: .hook, .three: .haymaker, .kick: .boot, .rise: .liftPunch, .sweep: .lowBoot, .air: .hammer,
                                .airForward: .bellyFlop, .airKick: .stomp, .grab: .bearHug][role] ?? .straight
        return attack(same, striking: striking)
    }
}

private func shoes(_ q: [Vec2], _ heel: Double, _ toe: Double) -> [Path] {
    [q[8], q[10]].map { f in Path(f.x - heel, f.y + 5).l(f.x - heel, f.y - 8).l(f.x + 5, f.y - 8).q(f.x + toe, f.y - 6, f.x + toe, f.y + 5).z() }
}

/// A retired boxer with one factory arm, which slides out like a piston.
enum PistonArt {
    static func draw(_ pose: FumePose, _ c: PistonColors) -> [Shape] {
        let k = Ink.black, q = pose.points, h = q[0], n = q[1], p = q[2], steel: UInt32 = 0xC3CCD8, dark: UInt32 = 0x7D8798
        let turn = Bones.angle(n, p) - 90
        func body(_ x: Path) -> Path { x.placed(at: n, rotated: turn) }
        func face(_ x: Path) -> Path { x.placed(at: h, rotated: 0) }
        let s = n + Vec2(8, 4).rotated(turn), hand = q[6], aim = Bones.angle(s, hand), far = max(18, (hand - s).length)
        func arm(_ x: Path) -> Path { x.placed(at: s, rotated: aim) }
        let boots = shoes(q, 7, 14)
        return [
            .line(Path([n, q[3], q[4]]), 0x23252D, 9), .fill(.circle(q[4], 7.5), c.trim),
            .line(Bones.join([p, q[7], q[8]], [p, q[9], q[10]]), k, 9.5), .fill(boots[0], dark), .fill(boots[1], dark),
            .fill(body(Path(-15, -3).q(0, -9, 15, -2).l(10, 40).q(0, 45, -10, 40).z()), k),
            .fill(body(Path(-11, 32).l(11, 32).l(13, 47).l(1, 41).l(-13, 47).z()), c.trim), .line(body(Path(-9, -2).l(-7, 31).m(9, -1).l(8, 31)), c.trim, 3),
            .fill(.circle(h, 11.5), k), .fill(face(Path(-3, 1).q(10, 1, 13, 4).q(11, 12, 1, 11).z()), steel), .line(face(Path(3, 4).l(3, 9).m(7, 4).l(7, 9)), k, 1.5),
            .fill(face(Path(3, -5).l(11, -3.5).l(10, 0).l(3, -1).z()), c.trim), .fill(face(Path(-11, -6).q(-6, -21, 7, -13).l(3, -8).z()), c.trim),
            // The arm: sleeve, rods and fist
            .line(arm(Path(20, -5).l(far - 8, -5).m(20, 5).l(far - 8, 5)), dark, 3), .line(arm(Path(16, 0).l(far - 6, 0)), steel, 8),
            .fill(arm(.box(-4, -10, min(32, far), 20, 6)), dark), .fill(arm(.box(3, -10, 7, 20, 1)), c.trim), .fill(arm(.circle(.zero, 10)), steel), .fill(arm(.circle(.zero, 4)), dark),
            .fill(arm(.box(far - 14, -15, 30, 30, 8)), steel), .line(arm(Path(far + 15, -8).l(far + 5, -8).m(far + 17, 0).l(far + 5, 0).m(far + 15, 8).l(far + 5, 8)), dark, 3),
            .fill(arm(.box(far - 14, -15, 7, 30, 3)), c.trim), .fill(arm(Path(far - 6, -15).l(far + 6, -15).l(far + 4, -20).l(far - 4, -20).z()), dark),
        ]
    }
}

/// A reactor diver: brass helmet, coolant tank and an ice hammer. `tool` is the way the hammer points.
enum CryoArt {
    static func hammer(at hand: Vec2, _ angle: Double, _ c: CryoColors) -> [Shape] {
        // Drawn pointing up, a little smaller than in the design so the picture matches its reach
        func f(_ points: [(Double, Double)]) -> Path { Path(points.map { Vec2($0.0, $0.1) * 0.88 }, closed: true).placed(at: hand, rotated: angle + 90) }
        return [.line(Path(0, 8).l(0, -40).placed(at: hand, rotated: angle + 90), 0x54606E, 5),
                .fill(f([(-20, -66), (-15, -44), (14, -42), (24, -52), (20, -68), (4, -74)]), c.ice), .fill(f([(-20, -66), (4, -74), (20, -68), (0, -61)]), c.light),
                .fill(f([(0, -61), (14, -42), (24, -52), (20, -68)]), c.dark), .fill(f([(-15, -44), (-12, -36), (-8, -44)]), c.ice), .fill(f([(-4, -46), (4, -46), (4, -39), (-4, -39)]), Ink.brass)]
    }

    static func draw(_ pose: FumePose, _ c: CryoColors) -> [Shape] {
        let k = Ink.black, q = pose.points, h = q[0], n = q[1], p = q[2], brass = Ink.brass, turn = Bones.angle(n, p) - 90
        func body(_ x: Path) -> Path { x.placed(at: n, rotated: turn) }
        func face(_ x: Path) -> Path { x.placed(at: h, rotated: 0) }
        let boots = shoes(q, 7, 14)
        return [
            .fill(body(.box(-24, 0, 14, 32, 6)), 0xDFF6FF), .fill(body(.box(-24, 13, 14, 6, 1)), c.coolant), .fill(body(.box(-20, -5, 7, 6, 1)), brass),
            .line(Path([n, q[3], q[4]]), 0x23252D, 8.5), .fill(.circle(q[4], 6.5), brass),
            .line(Bones.join([p, q[7], q[8]], [p, q[9], q[10]]), k, 9), .fill(boots[0], brass), .fill(boots[1], brass),
            .fill(body(Path(-13, -1).q(0, -6, 13, 0).l(12, 40).q(0, 45, -12, 40).z()), c.suit), .line(body(Path(-11, 35).l(12, 35)), k, 5), .fill(body(.box(-3, 31, 7, 7, 1)), brass),
        ] + hammer(at: q[6], pose.tool, c) + [
            .line(Path([n, q[5], q[6]]), k, 9), .fill(.circle(q[6], 6.5), brass),
            .fill(.circle(h, 16), brass), .fill(face(.circle(Vec2(1, 0), 13.5)), 0xBFF0FF), .fill(face(.circle(Vec2(2, 1), 8.8)), k), .fill(face(.box(4, -3, 7, 4, 2)), 0x5FDCFF),
            .line(face(Path(-7, -6).q(-4, -11, 2, -11)), Ink.white, 2.6), .line(face(Path(-13, 12).q(0, 19, 13, 12)), brass, 5),
        ]
    }
}
