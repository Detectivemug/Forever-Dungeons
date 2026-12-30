#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// What Fight starts: a real match at one of three levels, or practice.
enum GameMode: Int, CaseIterable {
    case easy, normal, hard, practice
    var name: String { level?.name ?? "Practice" }
    var level: ComputerPlayer.Level? { ComputerPlayer.Level(rawValue: rawValue) }
}

/// Something to show in the middle of the screen between and during rounds.
enum Banner: Int { case none, round, fight, knockout, timeUp, youWin, computerWins, draw, youWinMatch, computerWinsMatch }

/// A real fight: two fighters under exactly the same rules, best of three rounds. Side 0 is the player, side 1 the computer.
struct Match {
    static let roundTime = 180.0
    static let winsNeeded = 2

    enum Phase { case intro, fighting, roundOver, matchOver }

    private(set) var bodies: [FighterBody]
    private(set) var phase = Phase.intro
    private(set) var round = 1
    private(set) var wins = [0, 0]
    private(set) var clockLeft = roundTime
    private(set) var roundWinner: Int?          // nil during a round, and after a draw
    private(set) var trailing = [FighterBody.fullHealth, FighterBody.fullHealth]
    private(set) var gas = [GasCloud(), GasCloud()]     // gas[0] was sprayed by side 0
    private(set) var shots: [Projectile?] = [nil, nil]
    private(set) var slicks = [Slick(), Slick()]
    let arena: Arena
    let stage: Stage
    let level: ComputerPlayer.Level

    /// The words in the middle of the screen.
    var message: String {
        switch banner {
        case .none: return ""
        case .round: return wins == [1, 1] ? "Final round" : "Round \(round)"
        case .fight: return "Fight!"
        case .knockout: return "Knockout!"
        case .timeUp: return "Time's up"
        case .youWin: return "You win the round"
        case .computerWins: return "Computer wins the round"
        case .draw: return "Draw"
        case .youWinMatch: return "You win!"
        case .computerWinsMatch: return "Computer wins"
        }
    }
    var secondsLeft: Int { Int(clockLeft.rounded(.up)) }
    var timerText: String { "\(secondsLeft / 60):" + (secondsLeft % 60 < 10 ? "0" : "") + "\(secondsLeft % 60)" }

    // What happened since the last frame, for haptics and tests
    private(set) var hits: [(side: Int, kind: AttackKind)] = []     // attacks that landed, by who threw them
    private(set) var blocks: [(side: Int, kind: AttackKind)] = []
    private(set) var dodges = 0
    private(set) var breakouts = 0
    private(set) var escapes = 0
    private(set) var pounded = false

    private var figures: [Puppet]
    private var mappers = [InputMapper(), InputMapper()]
    private var brains: [ComputerPlayer?]
    private var fx = Effects()
    private var before: [Vec2]
    private var shaking = [false, false]
    private var freeze = 0.0
    private var phaseTime = 0.0
    private var knockout = false
    private var pace = 1.0
    private var leftover = 0.0
    private var clock = 0.0
    private var flip = false            // who goes first each step, so neither side has an edge

    /// `watch` lets the computer play both sides, which is how the balance is tested.
    init(player: Fighter, opponent: Fighter, level: ComputerPlayer.Level = .normal, seed: UInt64, watch: ComputerPlayer.Level? = nil, arena: Arena = .vatWorks) {
        self.arena = arena
        stage = arena.stage
        self.level = level
        bodies = Self.starting(player, opponent)
        before = bodies.map { Vec2($0.x, 0) }
        figures = [Puppet(player, at: bodies[0].x), Puppet(opponent, alternate: player == opponent, at: bodies[1].x)]
        brains = [watch.map { ComputerPlayer(level: $0, seed: seed &* 31 &+ 7) }, ComputerPlayer(level: level, seed: seed)]
    }

    /// Two people, each with their own controls. Nothing here is random, so the same buttons always give the same fight.
    init(_ left: Fighter, _ right: Fighter, arena: Arena) {
        self.init(player: left, opponent: right, seed: 1, arena: arena)
        brains = [nil, nil]
    }

    private static func starting(_ a: Fighter, _ b: Fighter) -> [FighterBody] {
        var both = [FighterBody(a, x: 280, facing: 1), FighterBody(b, x: 564, facing: -1)]
        for i in 0..<2 { both[i].inMatch = true }
        return both
    }

    var stickDirection: Int? { mappers[0].stick.direction }
    var opponentColor: UInt32 { bodies[0].who == bodies[1].who ? bodies[1].who.alternateColor : bodies[1].who.color }
    /// Hits in a row landed by this side, or 0 when there's nothing to show.
    func shownCombo(_ side: Int) -> Int {
        let victim = bodies[1 - side]
        return victim.combo > 1 && victim.sinceHurt < 1.1 ? victim.combo : 0
    }
    var banner: Banner {
        switch phase {
        case .intro: return phaseTime < 1.0 ? .round : .fight
        case .fighting: return clockLeft > Self.roundTime - 0.5 ? .fight : .none
        case .roundOver:
            if phaseTime < 1.2 { return knockout ? .knockout : .timeUp }
            return roundWinner == nil ? .draw : (roundWinner == 0 ? .youWin : .computerWins)
        case .matchOver: return wins[0] > wins[1] ? .youWinMatch : .computerWinsMatch
        }
    }

    /// Runs the match in small fixed steps, so it plays the same on every iPhone.
    mutating func advance(_ seconds: Double, _ controls: Controls, pace: Double = 1) { advance(seconds, [controls, Controls()], pace: pace) }

    mutating func advance(_ seconds: Double, _ controls: [Controls], pace: Double) {
        self.pace = pace
        hits = []; blocks = []; dodges = 0; breakouts = 0; escapes = 0; pounded = false
        // The finishing blow plays in slow motion.
        let speed = phase == .roundOver && knockout && phaseTime < 0.35 ? 0.35 : 1
        leftover += min(seconds, 0.1) * speed * pace
        while leftover >= World.tick - 1e-9 {
            leftover = max(0, leftover - World.tick)
            step(controls)
        }
    }

    private mutating func step(_ controls: [Controls]) {
        let dt = World.tick
        for i in 0..<2 { before[i] = Vec2(bodies[i].x, bodies[i].y) }
        fx.stepSparks(dt)

        var inputs = [MoveInput(), MoveInput()]
        for i in 0..<2 {
            var c = Controls()
            if phase == .fighting {
                c = brains[i]?.play(me: bodies[i], foe: bodies[1 - i], gas: gas[1 - i], shot: shots[1 - i], slick: slicks[1 - i], stage: stage, dt: dt) ?? controls[i]
            } else if i == 0 {
                c.stick = controls[0].stick      // the joystick still shows, but nobody moves
            }
            inputs[i] = mappers[i].step(c, dt: dt)
            if phase != .fighting { inputs[i] = MoveInput() }
        }
        if freeze > 0 {
            freeze -= dt
            for i in 0..<2 {
                bodies[i].remember(inputs[i], 0)    // presses made during the pause wait for it to end
                if shaking[i] { figures[i].pose(bodies[i], dt: dt) }    // the flinch starts during the freeze
            }
            return
        }
        clock += dt
        flip.toggle()
        var events = [MoveEvents(), MoveEvents()]
        for i in flip ? [0, 1] : [1, 0] {
            bodies[i].slipping = slicks[1 - i].under(x: bodies[i].x, y: bodies[i].y)
            var other: Obstacle? = obstacle(1 - i, for: i)
            events[i] = bodies[i].step(inputs[i], dt: dt, stage: stage, obstacle: &other)
            if let x = other?.x { bodies[1 - i].x = x }
        }
        for i in 0..<2 { runHolds(i, events[i]) }
        land()
        for i in 0..<2 {
            let foe = 1 - i, e = events[i]
            if e.sprayed { gas[i] = GasCloud(x: clamp(bodies[i].x + bodies[i].facing * 98, stage.left + 40, stage.right - 40), orange: i == 1 && bodies[0].who == .fume) }
            if gas[i].step(dt, targetX: bodies[foe].x, targetY: bodies[foe].y, targetHalfWidth: bodies[foe].who.hurtHalfWidth), phase == .fighting {
                bodies[foe].breatheGas(GasCloud.damage)
            }
            if let kind = e.launched { shots[i] = Projectile(kind, bodies[i].power(kind), from: bodies[i].x, bodies[i].y, facing: bodies[i].facing) }
            if e.painted { slicks[i] = Slick(x: clamp(bodies[i].x + bodies[i].facing * 96, stage.left + 50, stage.right - 50)) }
            if slicks[i].step(dt, x: bodies[foe].x, y: bodies[foe].y), phase == .fighting { bodies[foe].breatheGas(Slick.damage) }
            shots[i]?.step(dt, stage)
            pounded = pounded || e.pounded
            figures[i].pose(bodies[i], dt: dt)
            fx.follow(bodies[i], figures[i], e, side: i, dt: dt)
            figures[i].moveScarf(at: Vec2(bodies[i].x, bodies[i].y), facing: bodies[i].facing, clock: clock + Double(i) * 1.3, dt: dt)
            if bodies[i].sinceHurt > 0.7 { trailing[i] = approach(trailing[i], bodies[i].health, 70 * dt) }
        }
        fx.step(dt)
        keepScore(dt)
    }

    /// A short number that differs if two copies of this match have drifted apart.
    var checksum: UInt32 {
        var sum: UInt32 = 2_166_136_261
        func add(_ v: Double) {
            let bits = v.bitPattern
            sum = (sum ^ UInt32(truncatingIfNeeded: bits)) &* 16_777_619
            sum = (sum ^ UInt32(truncatingIfNeeded: bits >> 32)) &* 16_777_619
        }
        for i in 0..<2 {
            let b = bodies[i]
            for v in [b.x, b.y, b.facing, b.health, b.sinceHurt, Double(b.combo), Double(wins[i])] { add(v) }
        }
        for v in [clock, clockLeft, freeze, phaseTime, leftover, Double(round)] { add(v) }
        return sum
    }

    // MARK: Rounds

    private mutating func keepScore(_ dt: Double) {
        phaseTime += dt
        switch phase {
        case .intro:
            if phaseTime >= 1.0 { begin(.fighting) }
        case .fighting:
            clockLeft = max(0, clockLeft - dt / pace)     // real seconds
            let out = bodies.map { $0.health == 0 }
            guard out[0] || out[1] || clockLeft == 0 else { return }
            knockout = out[0] || out[1]
            let a = bodies[0].health, b = bodies[1].health
            roundWinner = abs(a - b) < 0.01 ? nil : (a > b ? 0 : 1)     // equal health or a double knockout is a draw: play it again
            if let w = roundWinner { wins[w] += 1 }
            begin(.roundOver)
        case .roundOver:
            if phaseTime > 1.0, let w = roundWinner { bodies[w].celebrating = true }
            guard phaseTime > 2.8 else { return }
            if wins.max()! >= Self.winsNeeded { begin(.matchOver); return }
            round += 1
            nextRound()
        case .matchOver: break
        }
    }

    private mutating func begin(_ p: Phase) { phase = p; phaseTime = 0 }

    private mutating func nextRound() {
        bodies = Self.starting(bodies[0].who, bodies[1].who)
        for i in 0..<2 {
            figures[i] = Puppet(bodies[i].who, alternate: figures[i].alternate, at: bodies[i].x)
            before[i] = Vec2(bodies[i].x, 0)
            brains[i]?.newRound()
        }
        trailing = bodies.map(\.health)
        gas = [GasCloud(), GasCloud()]
        shots = [nil, nil]
        slicks = [Slick(), Slick()]
        fx = Effects()
        clockLeft = Self.roundTime
        roundWinner = nil
        freeze = 0
        begin(.intro)
    }

    // MARK: Contact

    /// The other fighter as something to bump into.
    private func obstacle(_ other: Int, for me: Int) -> Obstacle {
        let o = bodies[other], m = bodies[me]
        let gap = o.who.standingRoom + m.who.standingRoom
        var solid = !o.passing && o.hold == nil && m.hold == nil && o.state != .held && m.state != .held
        if o.state == .knocked && !o.grounded || m.state == .knocked && !m.grounded { solid = false }
        if m.grounded && !o.grounded { solid = false }                  // the one in the air is the one who moves
        if o.y > m.y + 104 { solid = false }
        return Obstacle(x: o.x, halfWidth: gap - m.tuning.halfWidth, height: o.y + (o.state == .down ? 60 : 102),
                        pushSpeed: o.who.heavy ? 110 : 175, solid: solid)
    }

    private func touches(_ a: Attack, from i: Int) -> Bool {
        let me = bodies[i], foe = bodies[1 - i], half = foe.who.hurtHalfWidth
        let near = (foe.x - me.x) * me.facing - half
        return foe.canBeHit && near + half * 2 >= a.reach.lowerBound && near <= a.reach.upperBound
            && me.y + a.height.upperBound >= foe.y && me.y + a.height.lowerBound <= foe.y + foe.hurtHeight
    }

    /// Both sides' attacks are checked before either takes effect, so two hits at once trade evenly.
    private mutating func land() {
        guard phase == .fighting else { return }
        for i in 0..<2 { landShot(i) }
        var landing: [(side: Int, kind: AttackKind)] = []
        for i in 0..<2 { if let kind = bodies[i].strike, touches(kind.data, from: i) { landing.append((i, kind)) } }
        let grabs = landing.filter(\.kind.isThrow), strikes = landing.filter { !$0.kind.isThrow }
        for s in strikes { strike(s.side, s.kind) }
        if grabs.count == 2 {
            // Both reached at once: they push each other away.
            for i in 0..<2 { bodies[i].releaseHold() }
            escapes += 1
            fx.spark(at: (bodies[0].x + bodies[1].x) / 2, low: 60, high: 80, freeze: 0, blocked: true)
            freeze = 0.08
        } else if let g = grabs.first, strikes.isEmpty, bodies[1 - g.side].canBeGrabbed {
            bodies[g.side].confirmGrab()
            bodies[1 - g.side].beGrabbed(direction: bodies[g.side].facing)
            carry(g.side)
            shaking = [g.side == 1, g.side == 0]
            freeze = g.kind.data.freeze
        }
    }

    /// Something thrown reaches the other fighter. Afterimage lets it pass.
    private mutating func landShot(_ i: Int) {
        let foe = 1 - i, target = bodies[foe]
        guard let s = shots[i], target.canBeHit, s.touches(x: target.x, y: target.y, halfWidth: target.who.hurtHalfWidth, height: target.hurtHeight) else { return }
        let outcome = bodies[foe].take(s.attack, kind: s.kind, direction: s.facing), blocked = outcome == .blocked
        guard outcome != .dodged else { return }
        shots[i]?.hit()
        shaking = [foe == 0, foe == 1]
        if blocked { blocks.append((i, s.kind)) } else { hits.append((i, s.kind)) }
        freeze = max(freeze, blocked ? 0.05 : s.attack.freeze)
        fx.spark(at: target.x - s.facing * target.who.hurtHalfWidth * 0.65, low: max(12, s.spot.y - 10), high: max(24, s.spot.y + 10), freeze: s.attack.freeze, blocked: blocked)
    }

    private mutating func strike(_ i: Int, _ kind: AttackKind) {
        let foe = 1 - i, a = bodies[i].power(kind, targetDown: bodies[1 - i].state == .down), facing = bodies[i].facing
        if kind.passesOverFallen && bodies[foe].grounded && [.down, .knocked].contains(bodies[foe].state) { return }
        let low = max(bodies[foe].y + 12, bodies[i].y + a.height.lowerBound)
        let high = min(bodies[foe].y + bodies[foe].hurtHeight, bodies[i].y + a.height.upperBound)
        let outcome = bodies[foe].take(a, kind: kind, direction: facing)
        shaking[foe] = true
        shaking[i] = false
        switch outcome {
        case .dodged: return fool(i)
        case .blocked:
            bodies[i].confirmBlocked()
            blocks.append((i, kind))
        case .absorbed:
            bodies[i].confirmBlocked()
            hits.append((i, kind))
        case .hit:
            let half = bodies[foe].tuning.halfWidth + 2
            let wall = bodies[foe].x < stage.left + half || bodies[foe].x > stage.right - half
            if bodies[i].attack != nil { bodies[i].confirmHit(knockback: a.knockback * bodies[foe].tuning.weight, opponentAtWall: wall) }
            hits.append((i, kind))
        }
        let blocked = outcome == .blocked
        freeze = max(freeze, blocked ? 0.05 : a.freeze)
        let half = bodies[foe].who.hurtHalfWidth
        fx.spark(at: bodies[foe].x - facing * (half + (blocked ? 4 : -half * 0.35)), low: low, high: high, freeze: a.freeze, blocked: blocked)
    }

    /// The attack hits a copy, and Hush appears behind the attacker.
    private mutating func fool(_ i: Int) {
        let foe = 1 - i, from = bodies[foe].x, side = bodies[i].facing
        for n in 0..<3 { fx.ghost(at: Vec2(from + side * Double(n) * 7, bodies[foe].y), bodies[foe].facing, figures[foe]) }
        let half = bodies[foe].tuning.halfWidth
        let behind = bodies[i].x - side * 72
        let fits = behind > stage.left + half && behind < stage.right - half
        bodies[i].confirmDodged()
        bodies[foe].reappear(at: fits ? behind : from, facing: fits ? side : -side)
        before[foe] = Vec2(bodies[foe].x, bodies[foe].y)       // jump there, don't slide
        figures[foe].resetScarf(at: before[foe])
        fx.puff(count: 4, push: 0, at: bodies[foe].x)
        dodges += 1
        freeze = 0.07
    }

    /// Holding someone: moving them around, jabs, throws and getting away.
    private mutating func runHolds(_ i: Int, _ e: MoveEvents) {
        let foe = 1 - i
        if bodies[i].hold != nil { carry(i) }
        if e.heldJab {
            let kind = bodies[i].who.holdJab
            bodies[foe].takeHeldJab(kind.data.damage)
            hits.append((i, kind))
            shaking = [i == 1, i == 0]
            freeze = kind.data.freeze
            fx.spark(at: bodies[foe].x - bodies[i].facing * 12, low: 60, high: 80, freeze: 0.03, blocked: false)
        }
        if let direction = e.tossed {
            let kind = bodies[i].who.grab
            bodies[foe].beTossed(kind.data, direction: direction)
            hits.append((i, kind))
            fx.spark(at: bodies[foe].x, low: bodies[foe].y + 40, high: bodies[foe].y + 60, freeze: 0.08, blocked: false)
        }
        if e.lostGrip {
            bodies[foe].breakFree()
            breakouts += 1
            shaking = [i == 0, i == 1]
            freeze = 0.09
            fx.spark(at: (bodies[0].x + bodies[1].x) / 2, low: 70, high: 90, freeze: 0.05, blocked: false)
        }
        if e.escaped {
            bodies[foe].releaseHold()
            escapes += 1
            freeze = 0.08
            fx.spark(at: (bodies[0].x + bodies[1].x) / 2, low: 60, high: 80, freeze: 0, blocked: true)
        }
    }

    private mutating func carry(_ i: Int) {
        guard let (lift, back) = bodies[i].hold else { return }
        let offset = Fighter.holdOffset(bodies[i].who, bodies[1 - i].who, facing: bodies[i].facing, lift: lift, back: back)
        bodies[1 - i].carry(to: Vec2(bodies[i].x + offset.x, offset.y), stage: stage)
    }

    // MARK: Picture

    func layers() -> [Layer] {
        let t = clamp(leftover / World.tick, 0, 1), shake = freeze > 0 ? sin(freeze * 260) * 3 : 0
        let views = (0..<2).map { i -> Effects.Shot in
            let b = bodies[i], real = Vec2(b.x, b.y)
            return Effects.Shot(figure: figures[i], at: lerp(before[i], real, t), real: real, facing: b.facing,
                                shudder: (shaking[i] ? shake : 0) + Effects.struggle(bodies[1 - i].grip, clock),
                                breathing: b.state == .idle, alpha: b.fading ? 0.55 : 1, status: Status(b, foe: bodies[1 - i].who))
        }
        let grip = (bodies[0].grip ?? bodies[1].grip).map { ($0, (views[0].at.x + views[1].at.x) / 2) }
        return fx.picture(back: views[1], front: views[0], gas: gas, shots: shots, slicks: slicks, grip: grip, clock: clock)
    }
}
