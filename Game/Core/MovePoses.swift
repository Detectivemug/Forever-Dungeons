/// How the newer slim fighters do each attack. Most borrow one of Hush's poses; Drip swings a paint roller and gets their own.
extension HushPose {
    private static func make(_ p: (Double, Double), _ n: (Double, Double), _ h: (Double, Double), _ hf: (Double, Double), _ hb: (Double, Double),
                             _ ff: (Double, Double), _ fb: (Double, Double), _ angle: Double) -> HushPose {
        HushPose(pelvis: Vec2(p.0, p.1), neck: Vec2(n.0, n.1), head: Vec2(h.0, h.1), frontHand: Vec2(hf.0, hf.1), backHand: Vec2(hb.0, hb.1),
                 frontFoot: Vec2(ff.0, ff.1), backFoot: Vec2(fb.0, fb.1), sword: angle)
    }
    //                             pelvis     neck       head       front hand  back hand   front foot back foot  pole
    static let bigReady    = make((-8, -37), (-5, -64), (0, -77),  (-20, -80), (16, -58),  (13, 0),   (-29, 0),  -120)
    static let bigHit      = make((9, -34),  (22, -58), (31, -69), (52, -58),  (-6, -46),  (31, 0),   (-32, 0),  0)
    static let riseReady   = arcReady
    static let riseHit     = make((-1, -44), (3, -72),  (6, -85),  (20, -102), (-16, -56), (10, -18), (-16, -4), -80)
    static let shockReady  = make((-3, -30), (4, -56),  (9, -69),  (14, -88),  (-4, -82),  (15, 0),   (-26, 0),  -90)
    static let shockHit    = make((-4, -22), (14, -42), (24, -52), (32, -13),  (18, -12),  (18, 0),   (-28, 0),  20)
    static let throwReady  = make((-7, -37), (-5, -64), (-1, -77), (20, -60),  (-26, -84), (14, 0),   (-28, 0),  -70)
    static let throwHit    = make((4, -36),  (13, -62), (20, -74), (2, -44),   (42, -72),  (22, 0),   (-28, 0),  -110)
    static let steamReady  = make((-3, -28), (4, -50),  (8, -62),  (14, -40),  (-6, -38),  (16, 0),   (-22, 0),  -60)
    static let steamHit    = make((-1, -38), (0, -67),  (2, -81),  (28, -78),  (-28, -80), (17, 0),   (-20, 0),  -80)
    // The roller
    static let pokeReady   = make((-5, -37), (0, -65),  (5, -78),  (2, -52),   (18, -50),  (15, 0),   (-28, 0),  -14)
    static let pokeHit     = make((3, -36),  (13, -62), (20, -74), (34, -60),  (12, -52),  (22, 0),   (-29, 0),  -6)
    static let swipeReady  = make((-3, -37), (3, -64),  (9, -77),  (18, -80),  (-8, -56),  (17, 0),   (-28, 0),  -95)
    static let swipeHit    = make((5, -36),  (14, -61), (21, -73), (38, -52),  (-10, -54), (25, 0),   (-29, 0),  -2)
    static let smashHit    = make((8, -33),  (19, -56), (28, -67), (44, -44),  (-6, -44),  (32, 0),   (-32, 0),  6)
    static let flickReady  = make((-4, -22), (7, -44),  (14, -56), (20, -26),  (4, -20),   (18, 0),   (-24, 0),  24)
    static let flickHit    = make((3, -40),  (8, -68),  (12, -81), (30, -84),  (-14, -54), (17, 0),   (-20, 0),  -66)
    static let mopReady    = make((-6, -21), (1, -45),  (6, -58),  (-10, -26), (12, -30),  (14, 0),   (-22, 0),  150)
    static let mopHit      = make((-3, -21), (11, -43), (19, -54), (32, -22),  (-10, -44), (24, 0),   (-28, 0),  14)
    static let chopReady   = make((-3, -44), (0, -71),  (5, -84),  (-2, -96),  (14, -64),  (8, -16),  (-18, -8), -125)
    static let chopHit     = make((-2, -44), (9, -69),  (17, -80), (28, -54),  (-18, -74), (8, -14),  (-24, -14), 40)
    static let rollReady   = make((-5, -34), (4, -60),  (10, -72), (22, -48),  (-14, -44), (15, 0),   (-26, 0),  40)
    static let rollHit     = make((-4, -31), (15, -51), (24, -61), (40, -36),  (22, -32),  (14, 0),   (-28, 0),  37)
    static let sprayReady  = make((-5, -37), (0, -65),  (5, -78),  (-4, -48),  (-24, -72), (15, 0),   (-28, 0),  -100)
    static let sprayHit    = make((2, -37),  (10, -64), (17, -77), (-8, -46),  (39, -78),  (20, 0),   (-28, 0),  -115)

    static func move(_ who: Fighter, _ role: Role, _ striking: Bool) -> HushPose {
        func a(_ ready: HushPose, _ hit: HushPose) -> HushPose { striking ? hit : ready }
        switch (who, role) {
        case (.ohm, .special): return a(bigReady, bigHit)
        case (.ohm, .up), (.flashpoint, .up): return a(riseReady, riseHit)
        case (.ohm, .down): return a(shockReady, shockHit)
        case (.flashpoint, .special): return a(throwReady, throwHit)
        case (.flashpoint, .down): return a(steamReady, steamHit)
        case (.muzzle, _):
            if let own = hound(role, striking) { return own }
        case (.drip, .one): return a(pokeReady, pokeHit)
        case (.drip, .two): return a(swipeReady, swipeHit)
        case (.drip, .three): return a(slashReady, smashHit)
        case (.drip, .rise): return a(flickReady, flickHit)
        case (.drip, .sweep): return a(mopReady, mopHit)
        case (.drip, .air): return a(chopReady, chopHit)
        case (.drip, .special), (.drip, .up): return a(sprayReady, sprayHit)
        case (.drip, .down): return a(rollReady, rollHit)
        default: break
        }
        switch role {
        case .one: return a(jabReady, jabHit)
        case .two: return a(crossReady, crossHit)
        case .kick: return a(kickReady, kickHit)
        case .rise: return a(uppercutReady, uppercutHit)
        case .sweep: return a(sweepReady, sweepHit)
        case .air: return a(airSlashReady, airSlashHit)
        case .airForward: return a(airKickReady, airKickHit)
        case .airKick: return a(risingReady, risingHit)
        case .grab: return a(grabReady, grabReach)
        default: return a(bigReady, bigHit)
        }
    }

    /// Lies a little higher, for anyone with something on their back.
    func lifted(_ by: Double) -> HushPose {
        var p = self
        p.pelvis.y -= by; p.neck.y -= by; p.head.y -= by; p.backHand.y -= by
        return p
    }

    /// Keeps the roller off the floor and out of the way in poses made for a short sword.
    func withRoller() -> HushPose {
        var p = self
        switch pose {
        case .flat: p = lifted(10); p.frontHand = Vec2(-2, -13); p.sword = 0
        case .tucked: p.sword = sword
        case .running where neck.x > 9: p.sword = -165; p.frontHand = Vec2(-4, -48)     // carried over the shoulder
        case .lunging: p.sword = -170
        case .low: p.sword = -60
        case .guardHigh: p.sword = 62; p.frontHand = Vec2(12, -84)
        case .guardLow: p.sword = 40; p.frontHand = Vec2(12, -42)
        case .hurt, .thrown: p.sword = -60
        default: break
        }
        return p
    }
}
