#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// Where Hush's body parts are. Knees and elbows are worked out from these.
struct HushPose {
    var pelvis, neck, head, frontHand, backHand, frontFoot, backFoot: Vec2
    var sword: Double       // degrees: 0 points ahead, -90 points up
    var blade = 1.0         // laser length, 0 = switched off
    var spin = 0.0          // degrees the whole body is turned, for rolls
    /// What the body is doing, so Snapdragon's vine can go somewhere sensible.
    enum Kind { case plain, running, low, guardHigh, guardLow, hurt, thrown, flat, tucked, lunging, cheering, airborne }
    var pose = Kind.plain
    var ownVine = false

    static func blend(_ a: HushPose, _ b: HushPose, _ t: Double) -> HushPose {
        HushPose(pelvis: lerp(a.pelvis, b.pelvis, t), neck: lerp(a.neck, b.neck, t), head: lerp(a.head, b.head, t),
                 frontHand: lerp(a.frontHand, b.frontHand, t), backHand: lerp(a.backHand, b.backHand, t),
                 frontFoot: lerp(a.frontFoot, b.frontFoot, t), backFoot: lerp(a.backFoot, b.backFoot, t),
                 sword: lerp(a.sword, b.sword, t), blade: lerp(a.blade, b.blade, t))
    }

    private func like(_ kind: Kind) -> HushPose { var p = self; p.pose = kind; return p }

    /// Turns the whole body around its middle.
    func spun(_ degrees: Double, around middle: Vec2 = Vec2(1, -23)) -> HushPose {
        func r(_ p: Vec2) -> Vec2 { (p - middle).rotated(degrees) + middle }
        return HushPose(pelvis: r(pelvis), neck: r(neck), head: r(head), frontHand: r(frontHand), backHand: r(backHand),
                        frontFoot: r(frontFoot), backFoot: r(backFoot), sword: sword + degrees, blade: blade, spin: degrees)
    }

    private static func make(_ p: (Double, Double), _ n: (Double, Double), _ h: (Double, Double), _ hf: (Double, Double),
                             _ hb: (Double, Double), _ ff: (Double, Double), _ fb: (Double, Double), _ s: Double) -> HushPose {
        HushPose(pelvis: Vec2(p.0, p.1), neck: Vec2(n.0, n.1), head: Vec2(h.0, h.1), frontHand: Vec2(hf.0, hf.1),
                 backHand: Vec2(hb.0, hb.1), frontFoot: Vec2(ff.0, ff.1), backFoot: Vec2(fb.0, fb.1), sword: s)
    }
    //                       pelvis     neck       head       front hand  back hand   front foot back foot  sword
    static let idle     = make((-4, -38), (3, -66),  (7, -79),  (26, -62),  (-19, -46), (15, 0),   (-29, 0),  -80)
    static let run      = make((0, -40),  (13, -64), (20, -75), (-9, -50),  (24, -50),  (0, 0),    (0, 0),    -190).like(.running)
    static let back     = make((-6, -39), (0, -67),  (5, -80),  (24, -62),  (-17, -50), (0, 0),    (0, 0),    -72).like(.running)
    static let crouch   = make((-6, -21), (7, -43),  (13, -55), (29, -38),  (-12, -22), (17, 0),   (-25, 0),  -28).like(.low)
    static let rise     = make((-3, -42), (3, -69),  (7, -82),  (19, -86),  (-20, -54), (10, -15), (-15, -2), -62).like(.airborne)
    static let fall     = make((-2, -44), (4, -71),  (9, -84),  (25, -76),  (-22, -78), (13, -3),  (-16, -11), -105).like(.airborne)
    static let land     = make((-5, -28), (6, -52),  (12, -64), (29, -44),  (-22, -40), (18, 0),   (-27, 0),  -35).like(.low)
    static let dash     = make((-2, -34), (18, -50), (28, -57), (-8, -40),  (-10, -58), (18, 0),   (-39, -7), -184).like(.lunging)
    static let backDash = make((-9, -35), (4, -58),  (10, -70), (28, -56),  (-20, -44), (31, -5),  (-20, 0),  -60).like(.low)
    static let windup   = make((-5, -27), (5, -51),  (11, -63), (25, -44),  (-24, -36), (16, 0),   (-26, 0),  -40).like(.low)
    // Attacks: each has a wind-up and a strike
    static let jabReady      = make((-5, -37), (1, -65),   (6, -78),   (22, -56),  (-16, -58), (16, 0),   (-28, 0),  -88)
    static let jabHit        = make((2, -37),  (13, -63),  (20, -75),  (12, -46),  (43, -64),  (22, 0),   (-28, 0),  -118)
    static let crossReady    = make((-2, -37), (4, -64),   (11, -76),  (-4, -46),  (22, -56),  (18, 0),   (-28, 0),  -130)
    static let crossHit      = make((6, -36),  (16, -60),  (24, -71),  (45, -56),  (-6, -48),  (26, 0),   (-29, 0),  -128)
    static let slashReady    = make((-8, -38), (-3, -66),  (3, -79),   (-10, -95), (12, -56),  (14, 0),   (-28, 0),  -150)
    static let slashHit      = make((8, -33),  (20, -56),  (29, -66),  (44, -43),  (-8, -44),  (32, 0),   (-32, 0),  22)
    static let kickReady     = make((-2, -41), (-5, -68),  (-2, -81),  (16, -58),  (-24, -56), (14, -28), (-8, 0),   -95)
    static let kickHit       = make((5, -43),  (-13, -62), (-17, -74), (2, -42),   (-38, -52), (36, -84), (-3, 0),   -100)
    static let uppercutReady = make((-4, -22), (8, -43),   (15, -54),  (22, -34),  (4, -18),   (18, 0),   (-24, 0),  -50)
    static let uppercutHit   = make((5, -41),  (10, -69),  (9, -82),   (2, -46),   (30, -92),  (17, 0),   (-18, 0),  -160)
    static let sweepReady    = make((-6, -21), (2, -45),   (8, -57),   (20, -34),  (-20, -24), (10, -8),  (-16, 0),  -60)
    static let sweepHit      = make((-7, -20), (-18, -42), (-17, -55), (4, -44),   (-36, -18), (40, -3),  (-15, 0),  -75)
    static let airSlashReady = make((-3, -44), (0, -71),   (5, -84),   (-6, -100), (18, -62),  (8, -16),  (-18, -8), -145)
    static let airSlashHit   = make((-2, -44), (10, -69),  (18, -79),  (32, -47),  (-18, -62), (10, -14), (-24, -14), 52)
    static let airKickReady  = make((-2, -44), (-1, -71),  (2, -84),   (16, -62),  (-22, -62), (12, -28), (-8, -18), -95)
    static let airKickHit    = make((0, -44),  (-9, -69),  (-9, -82),  (6, -52),   (-30, -72), (42, -25), (-2, -24), -110)

    static let risingReady   = make((-1, -44), (-1, -71),  (2, -84),   (16, -60),  (-22, -62), (12, -26), (-8, -18), -95)
    static let risingHit     = make((2, -46),  (-14, -67), (-18, -79), (2, -48),   (-38, -62), (40, -78), (-6, -14), -100)
    static let flipReady     = make((-2, -42), (4, -68),   (10, -80),  (18, -52),  (-14, -48), (16, -12), (-4, -14), -70)
    static let flipHit       = make((0, -44),  (-10, -69), (-15, -81), (6, -84),   (-28, -86), (42, -22), (14, -10), -80)

    // Blocking and getting hit
    static let blockHigh  = make((-9, -31), (-5, -57), (-3, -70),  (10, -86),  (20, -62),  (15, 0),   (-32, 0),  38).like(.guardHigh)
    static let blockLow   = make((-10, -20), (-1, -41), (4, -53),  (14, -46),  (22, -28),  (16, 0),   (-28, 0),  44).like(.guardLow)
    static let hurtHigh   = make((-3, -37), (-13, -62), (-22, -73), (14, -46), (-34, -46), (16, 0),   (-24, 0),  -30).like(.hurt)
    static let hurtLow    = make((-12, -34), (4, -56), (15, -63),  (22, -36),  (6, -34),   (13, 0),   (-28, 0),  10).like(.hurt)
    static let thrown     = make((0, -34),  (-20, -48), (-31, -55), (4, -66),  (-36, -66), (26, -36), (22, -20), -60).like(.thrown)
    static let lying: HushPose = {
        var p = make((0, -6), (-27, -6), (-40, -8), (-8, -4), (-44, -3), (34, -2), (22, -1), 0)
        p.blade = 0
        p.pose = .flat
        return p
    }()

    // Throw and specials
    static let grabReady  = make((-3, -36), (5, -62),  (11, -74),  (8, -48),   (24, -54),  (18, 0),   (-27, 0),  -150)
    static let grabReach  = make((5, -35),  (15, -59), (23, -70),  (38, -60),  (42, -68),  (26, 0),   (-28, 0),  -150)
    static let holdReady  = make((-3, -36), (6, -62),  (12, -75),  (-4, -50),  (42, -68),  (22, 0),   (-28, 0),  -170)
    static let holdHit    = make((7, -35),  (18, -59), (27, -69),  (48, -52),  (38, -70),  (27, 0),   (-28, 0),  -165)
    static let lift       = make((-2, -36), (2, -64),  (6, -77),   (18, -94),  (26, -90),  (17, 0),   (-24, 0),  -170)
    static let flashReady = make((-10, -27), (4, -48), (13, -57),  (-18, -40), (2, -36),   (18, 0),   (-32, 0),  -178)
    static let flashHit   = make((-6, -30), (16, -45), (26, -53),  (48, -42),  (-10, -56), (22, 0),   (-42, -3), 2)
    static let arcReady   = make((-4, -22), (8, -43),  (15, -54),  (24, -20),  (-6, -26),  (18, 0),   (-24, 0),  62)
    static let arcHit     = make((0, -44),  (4, -72),  (6, -85),   (24, -94),  (-20, -54), (12, -18), (-14, -4), -78)
    static let victory    = make((-1, -39), (1, -67),  (5, -80),   (16, -96),  (-15, -44), (13, 0),   (-17, 0),  -88).like(.cheering)
    static let fade       = make((-6, -34), (0, -61),  (4, -74),   (12, -52),  (16, -56),  (13, 0),   (-26, 0),  -90)

    static func attack(_ kind: AttackKind, striking: Bool) -> HushPose {
        switch kind {
        case .jab: return striking ? jabHit : jabReady
        case .cross: return striking ? crossHit : crossReady
        case .slash: return striking ? slashHit : slashReady
        case .highKick: return striking ? kickHit : kickReady
        case .uppercut: return striking ? uppercutHit : uppercutReady
        case .sweep: return striking ? sweepHit : sweepReady
        case .airSlash: return striking ? airSlashHit : airSlashReady
        case .flyingKick: return striking ? airKickHit : airKickReady
        case .risingKick: return striking ? risingHit : risingReady
        case .flipKick: return striking ? flipHit : flipReady
        case .grab: return striking ? grabReach : grabReady
        case .flashCut: return striking ? flashHit : flashReady
        case .risingArc: return striking ? arcHit : arcReady
        case .move(let who, let role): return move(who, role, striking)
        default: return vine(kind, striking) ?? idle
        }
    }

    static let tuck: HushPose = {
        var p = make((-9, -18), (6, -32), (12, -25), (13, -13), (9, -14), (7, -7), (0, -6), -120)
        p.blade = 0         // the laser switches off so it doesn't cut the floor
        p.pose = .tucked
        return p
    }()
}

struct HushAnimator {
    var who = Fighter.hush
    private var base = HushPose.idle
    private(set) var pose = HushPose.idle
    private var stride = 0.0
    private var clock = 0.0

    // Holding on to someone
    private var reach: HushPose { who == .snapdragon ? .vineHold : .grabReach }
    private var lift: HushPose { who == .snapdragon ? .vineLift : .lift }
    private var chew: (ready: HushPose, hit: HushPose) { who == .snapdragon ? (.vineChewReady, .vineChew) : (.holdReady, .holdHit) }

    /// A run or a backward step. `speed` is positive toward the opponent.
    private mutating func running(_ speed: Double, _ dt: Double) -> HushPose {
        let ahead = speed > 0
        var goal = ahead ? HushPose.run : .back
        let pace = clamp(abs(speed) / who.tuning.forwardSpeed, 0.3, 1)
        let reach = (ahead ? 29.0 : 20.0) * lerp(0.6, 1, pace)
        let lift = ahead ? 17.0 : 8.0
        stride += speed * dt / (reach * 1.3) * 0.62
        func foot(_ phase: Double) -> Vec2 { Vec2(cos(phase) * reach - 2, -max(0, -sin(phase)) * lift) }
        goal.frontFoot = foot(stride)
        goal.backFoot = foot(stride + .pi)
        let bounce = abs(cos(stride)) * (ahead ? 3 : 1.5)
        goal.pelvis.y += bounce
        goal.neck.y += bounce
        goal.head.y += bounce
        if ahead { goal.backHand.x += cos(stride) * 11; goal.backHand.y += sin(stride) * 3 }
        return goal
    }

    private func breathing() -> HushPose {
        var goal = HushPose.idle
        let breath = sin(clock * 3) * 1.1
        goal.neck.y += breath
        goal.head.y += breath * 1.2
        goal.frontHand.y += breath * 1.4
        goal.backHand.y += breath * 1.4
        return goal
    }

    /// The same figure as the practice partner.
    mutating func update(_ dummy: TrainingDummy, dt: Double) {
        clock += dt
        let goal: HushPose, rate: Double
        switch dummy.state {
        case .standing, .blocking:
            switch dummy.guarding {
            case .high: (goal, rate) = (.blockHigh, 30)
            case .low: (goal, rate) = (.blockLow, 30)
            case .unblockable, nil: (goal, rate) = dummy.walking ? (running(190, dt), 26) : (dummy.shoving > 0 ? (reach, 45) : (breathing(), 14))
            }
        case .held: (goal, rate) = dummy.y > 12 ? (.thrown, 25) : (dummy.sinceHit < 0.14 ? .hurtLow : .hurtHigh, 30)
        case .attacking(let kind):
            let a = kind.data(by: who), t = dummy.attackTime
            let ready: HushPose, hit: HushPose
            switch kind {
            case .high: (ready, hit) = who == .hush ? (.slashReady, .slashHit) : (who == .snapdragon ? (.thrashReady, .thrashHit) : (.move(who, .three, false), .move(who, .three, true)))
            case .low: (ready, hit) = who == .hush ? (.sweepReady, .sweepHit) : (who == .snapdragon ? (.vineSweepReady, .vineSweepHit) : (.move(who, .sweep, false), .move(who, .sweep, true)))
            case .grab: (ready, hit) = (who == .snapdragon ? .vineGrabReady : .grabReady, reach)
            }
            if dummy.grabbing {
                let j = dummy.jabTime, strike = who.holdJab.data.startup - 0.02
                (goal, rate) = dummy.hold.lift > 0 ? (lift, 30) : (dummy.jabs == 0 || j > 0.18 ? (reach, 30) : (j < strike ? chew.ready : chew.hit, 60))
            } else if t < a.startup - 0.05 { (goal, rate) = (ready, 14) }
            else if t < a.startup + a.active + 0.16 { (goal, rate) = (hit, 50) }
            else { (goal, rate) = (.idle, 11) }
        case .reacting(.flinchLow): (goal, rate) = (.hurtLow, 42)
        case .reacting(.flinchHigh), .reacting(.stagger): (goal, rate) = (.hurtHigh, 42)
        case .reacting(.knockdown): (goal, rate) = (.lying, 13)
        case .airborne, .reacting(.launch): (goal, rate) = (.thrown, 18)
        case .down: (goal, rate) = (.lying, 22)
        case .gettingUp: (goal, rate) = (.crouch, 13)
        }
        ease(to: goal, rate, dt)
    }

    /// The same pose, the way this fighter's body does it.
    private func fitted(_ goal: HushPose) -> HushPose {
        var p = goal
        switch who {
        case .snapdragon: return goal.withVine(clock)
        case .muzzle: return goal.asHound()
        case .drip: return goal.withRoller()
        case .flashpoint:
            if goal.pose == .flat { p = goal.lifted(5) }
            p.blade = 1 + 0.12 * sin(clock * 9) + 0.06 * sin(clock * 23); return p
        default: return goal
        }
    }

    private mutating func ease(to goal: HushPose, _ rate: Double, _ dt: Double) {
        base = HushPose.blend(base, fitted(goal), smoothing(rate, dt))
        pose = base
    }

    mutating func update(_ body: FighterBody, dt: Double) {
        clock += dt
        var goal: HushPose
        var rate = 24.0

        switch body.state {
        case .idle:
            goal = body.sinceLanding < 0.09 ? .land : (body.celebrating ? .victory : breathing())
            rate = body.sinceLanding < 0.09 ? 34 : 16
        case .forward, .backward:
            goal = running(body.vx * body.facing, dt)
            rate = 30
        case .crouch: goal = .crouch; rate = 15
        case .blockHigh: goal = .blockHigh; rate = 40
        case .blockLow: goal = .blockLow; rate = 26
        case .hurt: goal = body.reaction == .flinchLow ? .hurtLow : .hurtHigh; rate = 40
        case .knocked: goal = body.grounded ? .lying : .thrown; rate = body.grounded ? 13 : 20
        case .down: goal = .lying; rate = 22
        case .gettingUp: goal = .crouch; rate = 15
        case .holding: 
            if let time = body.holdJabTime, time < who.holdJab.data.total * 0.75 {
                goal = time < who.holdJab.data.startup - 0.02 ? chew.ready : chew.hit
                rate = 60
            } else { goal = (body.hold?.lift ?? 0) > 0 ? lift : reach; rate = 30 }
        case .held: goal = body.y > 12 ? .thrown : (body.sinceHurt < 0.14 ? .hurtLow : .hurtHigh); rate = 30
        case .afterimage: goal = body.fading ? .fade : .crouch; rate = 35
        case .windup: goal = .windup; rate = 40
        case .roll: goal = .tuck; rate = 38
        case .attack:
            guard let (kind, time) = body.attack else { return }
            let a = kind.data
            // Swing slightly before the hit counts, so the limb is there when it lands.
            let swing = a.startup - 0.03, follow = a.startup + a.active + a.recovery * 0.45
            if time < swing { goal = .attack(kind, striking: false); rate = 42 }
            else if time < follow { goal = .attack(kind, striking: true); rate = 62 }
            else { goal = body.grounded ? (kind.isSweep || kind.isCrouching ? .crouch : .idle) : .fall; rate = 16 }
        case .rise: goal = .rise; rate = 26
        case .fall: goal = .fall; rate = 13
        case .dash:
            goal = body.moveDirection * body.facing > 0 ? .dash : .backDash
            rate = 45
        }
        ease(to: goal, rate, dt)
        if let (kind, time) = body.attack, kind == .pinwheel {
            pose = base.spun(360 * clamp(time / (kind.data.startup + kind.data.active), 0, 1), around: Vec2(0, -44))
        }
        if let (kind, time) = body.attack, kind == .flipKick {
            // One full backflip, with the leading leg whipping up through the front.
            pose = base.spun(-360 * clamp(time / kind.data.total, 0, 1), around: Vec2(0, -44))
        }
        if let progress = body.rollProgress { pose = base.spun(360 * progress * body.moveDirection * body.facing) }
    }
}

/// One tail of the scarf: a chain of points that trails behind the neck.
struct ScarfTail {
    private(set) var points: [Vec2]
    private var previous: [Vec2]
    private let link: Double
    private let lift: Double

    init(at p: Vec2, links: Int, link: Double, lift: Double) {
        points = (0...links).map { Vec2(p.x - Double($0) * link, p.y) }
        previous = points
        self.link = link
        self.lift = lift
    }

    mutating func update(anchor: Vec2, facing: Double, clock: Double, dt: Double) {
        for i in 1..<points.count {
            let v = (points[i] - previous[i]) * 0.955
            previous[i] = points[i]
            let flutter = sin(clock * 7 + Double(i) * 0.9 + lift) * 260
            points[i] = points[i] + v + Vec2(-facing * 620, lift + flutter - 520) * (dt * dt)
        }
        points[0] = anchor
        for _ in 0..<4 {
            for i in 1..<points.count {
                let d = points[i] - points[i - 1]
                let gap = max(d.length, 0.001)
                let fix = d * ((gap - link) / gap)
                if i == 1 { points[i] = points[i] - fix } else {
                    points[i] = points[i] - fix * 0.5
                    points[i - 1] = points[i - 1] + fix * 0.5
                }
            }
        }
        for i in 1..<points.count where points[i].y < 3 { points[i].y = 3 }
    }
}
