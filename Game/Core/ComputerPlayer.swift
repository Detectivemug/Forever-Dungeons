/// Plays a fighter by pressing the same buttons a person would. It sees the other fighter with a delay, like a
/// person's reaction time, and only knows what's on screen: never which buttons are being pressed.
struct ComputerPlayer {
    enum Level: Int, CaseIterable {
        case easy, normal, hard
        var name: String { ["Easy", "Normal", "Hard"][rawValue] }
    }

    /// Everything that separates the levels.
    private struct Skill {
        var reaction: Double                    // seconds behind what's really happening
        var pause: ClosedRange<Double>          // hesitation between moves
        var block: Double                       // chance of answering an attack it sees coming
        var combo: Double                       // chance of continuing after each hit
        var punish: Double                      // chance of hitting back at a missed or blocked attack
        var escape: Double                      // chance of slipping out of a grab
        var guess: Double                       // how often it blocks without having seen anything
        var learn: Double                       // how well it reads habits, like someone who keeps kicking
    }
    private static let skills: [Skill] = [
        Skill(reaction: 0.40, pause: 0.40...0.9, block: 0.36, combo: 0.32, punish: 0.28, escape: 0.12, guess: 0.12, learn: 0.06),
        Skill(reaction: 0.29, pause: 0.16...0.5, block: 0.62, combo: 0.60, punish: 0.60, escape: 0.30, guess: 0.25, learn: 0.65),
        Skill(reaction: 0.23, pause: 0.06...0.28, block: 0.80, combo: 0.82, punish: 0.82, escape: 0.50, guess: 0.32, learn: 0.95),
    ]

    /// How close a fighter likes to be, and how long to wait in a jump before attacking.
    private func style(_ who: Fighter) -> (near: Double, far: Double, fall: Double) {
        switch who {
        case .hush: return (56, 95, 0.20)
        case .fume: return (72, 110, 0.24)
        case .snapdragon: return (84, 115, 0.21)
        case .piston: return (72, 112, 0.24)
        case .drip: return (80, 113, 0.21)
        case .cryo: return (82, 116, 0.24)
        case .ohm, .flashpoint: return (57, 98, 0.20)
        case .muzzle: return (54, 96, 0.19)
        }
    }

    private struct Seen {
        var x, y, vx: Double
        var grounded: Bool
        var state: MoveState
        var guarding: AttackLevel?
        var attack: (kind: AttackKind, time: Double)?
        var attackCount: Int
        var connected: Bool
    }

    /// One thing to hold for a while. The stick is relative: positive x is toward the opponent.
    private struct Press {
        var c = Controls()
        var time: Double
        init(_ time: Double, x: Double = 0, y: Double = 0, _ change: (inout Controls) -> Void = { _ in }) {
            self.time = time
            c.stick = Vec2(x, y)
            change(&c)
        }
    }
    private enum Move { case punch, kick, lowPunch, lowKick, grab, special, upSpecial, downSpecial }

    private let skill: Skill
    private var random: UInt64
    private var memory: [Seen] = []
    private var script: [Press] = []
    private var approach: (range: Double, then: [Press], giveUp: Double)?
    private var pause = 0.4
    private var answered = -1           // attacks already dealt with, by the opponent's attack count
    private var punished = -1
    private var followed = -1           // own attack already continued from
    private var wasHeld = false
    private var wasHolding = false
    private var wasReeling = false
    private var wasBracing = false
    private var sawCrouch = false
    // What the opponent has been doing up close lately. Fades over a few seconds.
    private var habits = (high: 0.0, low: 0.0, grab: 0.0)
    private var noticed = -1
    private var ruts: [(kind: AttackKind, count: Double)] = []          // how often each special has been used lately
    private var rut: (kind: AttackKind?, count: Double) { ruts.max { $0.count < $1.count }.map { ($0.kind, $0.count) } ?? (nil, 0) }
    private var counted = -1
    private var inRut: Bool { rut.count * skill.learn > 1.0 }
    private var pressure: Double { habits.high + habits.low + habits.grab }

    init(level: Level, seed: UInt64) {
        skill = Self.skills[level.rawValue]
        random = seed &* 0x9E3779B97F4A7C15 &+ 0xD1B54A32D192ED03
    }

    mutating func newRound() {
        memory = []; script = []; approach = nil
        pause = 0.4
        answered = -1; punished = -1; followed = -1; noticed = -1; counted = -1
    }

    // MARK: Chance

    private mutating func roll() -> Double {
        random ^= random << 13; random ^= random >> 7; random ^= random << 17
        return Double(random >> 11) / 9_007_199_254_740_992
    }
    private mutating func chance(_ p: Double) -> Bool { roll() < p }
    private mutating func between(_ r: ClosedRange<Double>) -> Double { r.lowerBound + roll() * (r.upperBound - r.lowerBound) }
    private mutating func pick<T>(_ options: [(Double, T)]) -> T {
        var left = roll() * options.reduce(0) { $0 + $1.0 }
        for (weight, value) in options { left -= weight; if left <= 0 { return value } }
        return options.last!.1
    }

    // MARK: Buttons

    private func press(_ m: Move) -> [Press] {
        let rest = Press(0.04)
        switch m {
        case .punch: return [Press(0.05) { $0.punch = true }, rest]
        case .kick: return [Press(0.05) { $0.kick = true }, rest]
        case .lowPunch: return [Press(0.03, y: -1), Press(0.05, y: -1) { $0.punch = true }, Press(0.06, y: -1)]
        case .lowKick: return [Press(0.03, y: -1), Press(0.05, y: -1) { $0.kick = true }, Press(0.06, y: -1)]
        case .grab: return [Press(0.05) { $0.grab = true }, rest]
        case .special: return [Press(0.05) { $0.special = true }, rest]
        case .upSpecial: return [Press(0.05, y: 1) { $0.special = true }, rest]
        case .downSpecial: return [Press(0.05, y: -1) { $0.special = true }, rest]
        }
    }
    private func block(_ level: AttackLevel, _ time: Double) -> [Press] { [Press(time, y: level == .low ? -1 : 0) { $0.block = true }] }
    private func walk(_ way: Double, _ time: Double) -> [Press] { [Press(time, x: way)] }
    private func jump(_ way: Double) -> [Press] { [Press(0.08, x: way, y: 1), Press(0.10, x: way)] }
    /// Jump in and attack on the way down.
    private mutating func jumpIn(_ who: Fighter) -> [Press] {
        jump(1) + [Press(style(who).fall)] + press(chance(0.5) ? .punch : .kick) + [Press(0.25)]
    }

    // MARK: Thinking

    private var puddle: Double?             // paint it's standing in
    private var flying: Double?             // seconds since something was thrown at it
    private var dodged = false

    /// Something is flying or sliding this way. It takes as long to notice as anything else.
    private mutating func watch(_ shot: Projectile?, _ me: FighterBody, _ dt: Double) -> Bool {
        guard let s = shot, s.burst == nil, (me.x - s.spot.x) * s.facing > -10 else { flying = nil; dodged = false; return false }
        flying = (flying ?? 0) + dt
        let distance = abs(me.x - s.spot.x) - me.who.hurtHalfWidth, left = Projectile.flight(s.style, over: distance)
        guard !dodged, flying! >= skill.reaction, left < 0.3, me.grounded, me.attack == nil else { return false }
        dodged = true
        guard chance(skill.block) else { return false }
        let low = s.attack.level == .low
        // Fume's charge shrugs off anything thrown high, except paint
        if me.who == .fume && !low && s.attack.slow == 0 && chance(0.45) { script = [Press(0.05, x: 1) { $0.dash = true }, Press(0.12, x: 1)] + press(.punch); return true }
        script = low && left > 0.12 && chance(0.45) ? jump(1) : block(low ? .low : .high, left + 0.2)
        return true
    }


    mutating func play(me: FighterBody, foe: FighterBody, gas: GasCloud, shot: Projectile? = nil, slick: Slick = Slick(), stage: Stage, dt: Double) -> Controls {
        memory.append(Seen(x: foe.x, y: foe.y, vx: foe.vx, grounded: foe.grounded, state: foe.state, guarding: foe.guarding,
                           attack: foe.attack.map { ($0.kind, $0.time) }, attackCount: foe.attackCount, connected: foe.contact != .none))
        if Double(memory.count) * dt > skill.reaction { memory.removeFirst() }
        let seen = memory[0]
        let side = seen.x >= me.x ? 1.0 : -1
        // Distance measured the way attacks measure it: to the near edge of the opponent.
        let gap = abs(seen.x - me.x) - foe.who.hurtHalfWidth
        if watch(shot, me, dt) { approach = nil }
        if slick.under(x: me.x, y: me.y) { puddle = slick.x } else { puddle = nil }
        think(me, foe.who, seen, gap: gap, gas: gas, stage: stage, dt: dt)

        if !script.isEmpty {
            var c = script[0].c
            c.stick.x *= side
            script[0].time -= dt
            if script[0].time <= 0 { script.removeFirst() }
            return c
        }
        if let plan = approach {
            if gap <= plan.range { script = plan.then; approach = nil; return Controls() }
            approach?.giveUp -= dt
            if plan.giveUp <= 0 { approach = nil }
            return Controls(stick: Vec2(side, 0))
        }
        return Controls()
    }

    private mutating func think(_ me: FighterBody, _ foeWho: Fighter, _ seen: Seen, gap: Double, gas: GasCloud, stage: Stage, dt: Double) {
        let fade = 1 - dt / 4
        habits = (habits.high * fade, habits.low * fade, habits.grab * fade)
        if let (kind, _) = seen.attack, noticed != seen.attackCount, gap < 160 {
            noticed = seen.attackCount
            switch kind.data.level {
            case .high: habits.high += 1
            case .low: habits.low += 1
            case .unblockable: habits.grab += 1
            }
        }

        // The same special again and again: count it, and start expecting it.
        if let (kind, _) = seen.attack, counted != seen.attackCount {
            counted = seen.attackCount
            for i in ruts.indices where ruts[i].kind != kind { ruts[i].count = max(0, ruts[i].count - (kind.isSpecial ? 0.1 : 0.3)) }
            if kind.isSpecial {
                if let i = ruts.firstIndex(where: { $0.kind == kind }) { ruts[i].count += 1 } else { ruts.append((kind, 1)) }
            }
        }
        for i in ruts.indices { ruts[i].count = max(0, ruts[i].count - dt / 8) }

        // Grabbed: maybe slip out in time.
        if me.state == .held {
            if !wasHeld { drop(); script = chance(skill.escape) ? [Press(between(0.08...0.22))] + press(.grab) : [] }
            wasHeld = true
            return
        }
        wasHeld = false

        // Holding on: a few jabs, then a throw, toward the corner if there is one behind.
        if me.grip != nil {
            if !wasHolding {
                let jabs = pick([(3, 0), (3, 1), (3, 2), (1.2, 3), (1.4 - skill.combo, 6)])
                let beat = me.who.holdJab.data.total + me.who.holdJab.data.freeze
                let behind = me.facing > 0 ? me.x - stage.left : stage.right - me.x
                let back = behind < 200 ? chance(0.75) : chance(0.3)
                drop()
                script = [Press(between(0.08...0.2))]
                for _ in 0..<jabs { script += [Press(0.05) { $0.punch = true }, Press(beat)] }
                script += walk(back ? -1 : 1, 0.3)
            }
            wasHolding = true
            return
        }
        wasHolding = false

        // Being hit: nothing to do but get ready for what comes next.
        switch me.state {
        case .hurt, .knocked, .down, .gettingUp:
            if !wasReeling { drop() }
            wasReeling = true
            return
        default: break
        }
        if wasReeling {
            wasReeling = false
            punished = seen.attackCount         // any opening from before is long gone
            if pressure > 1 && chance(skill.learn) { script = expect(); return }
            pause = between(skill.pause) * 0.5
            if chance(skill.block) { script = expect() }
        }

        // Blocked something: they're still recovering, so hit back right away.
        if me.bracing { wasBracing = true; return }
        if wasBracing {
            wasBracing = false
            drop()
            punished = seen.attackCount; answered = seen.attackCount
            if gap > style(me.who).far && inRut && gap < 230 {
                // It's still recovering: close the distance
                script = [Press(0.05, x: 1) { $0.dash = true }, Press(gap > 160 ? 0.2 : 0.1, x: 1)] + press(.punch)
                return
            }
            if gap > style(me.who).far { script = expect(); return }
            if chance(skill.punish) {
                approach = (style(me.who).near + 13, press(me.crouch > 0.5 ? .lowPunch : pick([(6, .punch), (1, .kick)])), 0.2)     // from the stance it blocked in
                return
            }
        }

        // One of its own hits landed: carry on.
        if let (kind, _) = me.attack {
            if me.contact == .hit && followed != me.attackCount {
                followed = me.attackCount
                approach = nil
                script = chance(skill.combo) ? followUp(kind) : []
            }
            return
        }
        guard me.grounded, me.state != .roll, me.state != .afterimage else { return }

        if let (kind, time) = seen.attack {
            let a = kind.data
            // Something is coming: answer it, once. Anything thrown is dealt with as it flies in.
            if answered != seen.attackCount && time < a.startup + a.active && !seen.connected && !kind.throwsSomething && !kind.isBoost {
                let step = kind == .flashCut || kind == .pounceLeap ? 260.0 : (kind == .barrelFist ? 70 : 35)
                if gap < a.reach.upperBound + step {
                    answered = seen.attackCount
                    if chance(skill.block) { approach = nil; script = answer(kind, me.who, gap: gap, left: a.startup - time - skill.reaction) }
                }
            } else if punished != seen.attackCount && time >= a.startup + a.active && me.state != .blockHigh || me.guarding != nil && seen.connected {
                // It missed or was blocked: hit back.
                if punished != seen.attackCount, gap < 120, seen.grounded, pressure < 2 || !chance(skill.learn) {
                    punished = seen.attackCount
                    if chance(skill.punish) {
                        script = []
                        approach = (style(me.who).near + 2, press(me.crouch > 0.5 ? .lowPunch : pick([(3, .punch), (2, .kick), (0.5, .lowPunch)])), 0.3)
                    }
                }
            }
        }
        // They're going down: only low attacks can come from there.
        let ducking = seen.state == .crouch || seen.state == .blockLow
        // Someone who keeps attacking from down there gets watched the whole time.
        let wary = !sawCrouch || habits.low > 0.8 && script.isEmpty && approach == nil && chance(skill.learn * 12 * dt)
        if ducking && wary && seen.attack == nil && gap < 125 && chance(skill.block) {
            approach = nil
            script = block(.low, between(0.3...0.5))
        }
        sawCrouch = ducking
        guard script.isEmpty, approach == nil else { return }

        // Get out of gas.
        if gas.active && abs(me.x - gas.x) < GasCloud.halfWidth + 25 {
            let toward = (gas.x - me.x) * (seen.x - me.x) > 0
            script = toward ? walk(-1, 0.25) : jump(1)
            return
        }

        if inRut, let kind = rut.kind, gap < 330, seen.state != .down, seen.state != .knocked, seen.state != .hurt || me.contact == .none {
            script = outsmart(kind, me, seen, gap: gap)
            if !script.isEmpty || approach != nil { return }
        }

        // Against someone who never stops attacking, block first and wait for the opening.
        if gap < 125 && pressure > 1.6 && seen.state != .down && seen.state != .gettingUp {
            if chance(skill.learn) { script = counter(me.who, gap: gap); return }
        }

        pause -= dt
        guard pause <= 0 else { return }
        pause = between(skill.pause)
        choose(me, foeWho, seen, gap: gap, stage: stage)
    }

    /// Something that beats what the opponent keeps doing: jump over sweeps, strike from outside their reach, or block.
    private mutating func counter(_ who: Fighter, gap: Double) -> [Press] {
        let sweeps = habits.low > habits.high * 0.4, r = roll()
        if sweeps && r < 0.3 { return jumpIn(who) }
        if who == .hush {
            if gap > 66 && r < 0.42 { return press(.special) }                       // through them while they miss
            if gap <= 66 && r < 0.40 { return press(chance(0.3) ? .upSpecial : .punch) }
        } else if who == .snapdragon {
            if gap > 90 && r < 0.45 { return press(gap > 125 && chance(0.4) ? .downSpecial : .special) }
            if gap <= 90 && r < 0.42 { return press(.punch) }
        } else if who.rawValue >= Fighter.ohm.rawValue {
            if gap <= style(who).near && r < 0.38 { return press(.punch) }
            if r < 0.62, let move = own(who, gap: gap, shell: 0, charge: 0.5) { return move }
        } else {
            if gap > 80 && r < 0.4 { return [Press(0.05, x: 1) { $0.dash = true }, Press(0.12, x: 1)] + press(.punch) }    // charge through one hit
            if gap > 60 && r < 0.55 { return press(!sweeps && chance(0.2) ? .special : .kick) }     // the wind-up shrugs off a high hit
            if gap <= 60 && r < 0.45 { return press(.punch) }
        }
        return expect()
    }

    /// A special worth using from this far away, for the newer fighters.
    private mutating func own(_ who: Fighter, gap: Double, shell: Double, charge: Double) -> [Press]? {
        switch who {
        case .ohm:
            if gap < 78 { return chance(0.3 + 0.6 * charge) ? press(.special) : nil }
            return gap < 205 ? press(.downSpecial) : nil
        case .piston:
            if gap < 66 { return [Press(chance(0.5) ? 0.05 : between(0.3...0.9), y: 1) { $0.special = true }, Press(0.04)] }
            return gap < 130 ? press(.special) : nil
        case .drip:
            if gap < 95 { return press(chance(0.5) ? .special : .downSpecial) }
            return gap < 125 && chance(0.6) ? press(.downSpecial) : (gap < 330 ? press(.upSpecial) : nil)
        case .flashpoint:
            if gap < 62 { return press(.downSpecial) }
            return gap > 85 && gap < 215 ? press(.special) : nil
        case .cryo:
            if gap < 58 { return press(.special) }
            if shell <= 0 && gap > 190 && chance(0.6) { return press(.upSpecial) }
            return gap > 90 && gap < 260 ? press(.downSpecial) : nil
        case .muzzle:
            if gap < 62 { return press(.downSpecial) }
            if gap > 230 && chance(0.5) { return press(.upSpecial) }
            return gap > 90 && gap < 280 ? press(.special) : nil
        default: return nil
        }
    }

    /// Cold shell or Howl, while the opponent is on the floor.
    private func boost(_ me: FighterBody) -> [Press]? {
        (me.who == .cryo && me.shell <= 0) || (me.who == .muzzle && me.howling <= 0) ? press(.upSpecial) : nil
    }

    /// The answer to one special used over and over.
    private mutating func outsmart(_ kind: AttackKind, _ me: FighterBody, _ seen: Seen, gap: Double) -> [Press] {
        let a = kind.data, near = style(me.who).near
        if kind.isBoost { return [] }
        if kind == .gasLeak {       // blocking doesn't stop gas, so don't let it be sprayed in peace
            if gap < near + 6 { return press(.punch) }
            return gap > 260 ? walk(1, 0.12) : pick([(2, [Press(0.05, x: 1) { $0.dash = true }, Press(0.12, x: 1)] + press(.punch)), (2, jumpIn(me.who))])
        }
        if kind.leap != nil {
            // Let it whiff or bounce off a block, then hit the landing
            if !seen.grounded {
                if seen.y > 75 { return gap < 45 ? walk(-1, 0.06) : (gap > 110 ? walk(1, 0.06) : []) }
                approach = (near + 10, press(.punch), 0.25)
                return []
            }
            if seen.attack != nil && seen.attack!.time > a.startup + a.active { approach = (near + 10, press(.punch), 0.3); return [] }
            return gap < a.reach.upperBound + 40 || kind == .pounceLeap ? pick([(9, block(a.level == .low ? .low : .high, 0.35)), (1, walk(-1, 0.2))]) : []
        }
        // Mid-recovery: go and get them
        if let (k, time) = seen.attack, k == kind, time > a.startup + a.active, gap < 200 { approach = (near + 8, press(.punch), 0.35); return [] }
        if a.level == .unblockable { return pick([(2, jump(-1)), (2, press(.punch)), (1, press(.kick))]) }
        if a.reach.upperBound > 110 {
            if gap < near + 6 { return press(chance(0.7) ? .punch : .kick) }
            if a.level == .low { return gap < 190 ? jumpIn(me.who) : pick([(2, jump(1)), (1, block(.low, 0.4))]) }
            return pick([(3, block(.high, 0.32)), (gap < 200 ? 2 : 0.5, jumpIn(me.who)), (1.5, walk(1, 0.12))])
        }
        return gap < a.reach.upperBound + 45 ? block(a.level == .low ? .low : .high, 0.4) : []
    }

    /// Block whatever the opponent has been using the most.
    private mutating func expect() -> [Press] {
        if habits.grab > habits.high + habits.low && chance(skill.learn) { return pick([(2, press(.punch)), (1, jump(-1))]) }
        let odds = (habits.high * habits.high + 0.3) / (habits.high * habits.high + habits.low * habits.low + 0.5)
        return block(chance(odds) ? .high : .low, between(0.3...0.6))
    }

    private mutating func drop() { script = []; approach = nil }

    /// The next hit of a combo.
    private mutating func followUp(_ kind: AttackKind) -> [Press] {
        switch kind {
        case .jab: return press(pick([(4, .punch), (1, .kick), (1, .lowPunch)]))
        case .cross: return press(pick([(3, .punch), (1.5, .special), (1.5, .lowPunch), (1, .kick)]))
        case .highKick: return press(pick([(2, .punch), (2, .lowPunch), (1, .special)]))
        case .uppercut:
            return pick([(1.5, [Press(0.1)] + press(.kick)), (1, [Press(0.06, y: 1), Press(0.16)] + press(.kick) + press(.punch))])
        case .risingKick: return press(.punch)
        case .snap: return press(pick([(4, .punch), (1.2, .kick), (1, .lowPunch)]))
        case .chomp: return press(pick([(3, .punch), (1.5, .lowPunch), (1, .kick), (1, .special)]))
        case .thornKick: return press(pick([(2, .punch), (2, .lowPunch), (1, .special)]))
        case .upBite: return [Press(0.1)] + press(pick([(2, .kick), (1, .punch)]))
        case .straight: return press(pick([(4, .punch), (1.5, .kick), (1, .lowPunch)]))
        case .hook: return press(pick([(3, .punch), (1.5, .kick), (1.5, .lowPunch)]))
        case .boot: return press(pick([(2, .punch), (2, .lowPunch), (1, .special)]))
        case .liftPunch: return [Press(0.1)] + press(pick([(2, .kick), (1, .punch)]))
        case .move(let who, let role):
            // Only specials that come out quickly enough belong in a combo
            let quick: Move? = [Fighter.ohm: .special, .flashpoint: .downSpecial, .muzzle: .downSpecial, .drip: .special][who]
            func ending(_ m: [(Double, Move)]) -> [Press] { press(pick(m + (quick.map { [(1.2, $0)] } ?? []))) }
            switch role {
            case .one: return press(pick([(4, .punch), (1.2, .kick), (1, .lowPunch)]))
            case .two: return ending([(3, .punch), (1, .kick), (1.5, .lowPunch)])
            case .kick: return ending([(2, .punch), (2, .lowPunch)])
            case .rise: return [Press(0.1)] + press(pick([(2, .kick), (1, .punch)]))
            default: return []
            }
        default: return []
        }
    }

    /// What to do about an attack it can see coming. `left` is about how long there is before it lands.
    private mutating func answer(_ kind: AttackKind, _ who: Fighter, gap: Double, left: Double) -> [Press] {
        let a = kind.data, hold = max(0.22, left + a.active + 0.12)
        if kind.isThrow { return pick([(2, jump(-1)), (1, press(.punch))]) }
        if who == .hush && a.startup > 0.15 && left > 0.02 && chance(0.2) { return press(.downSpecial) }
        switch kind {
        case .groundPound, .jackhammer: return left > 0.1 && chance(0.5) ? jumpIn(who) : block(.low, hold)
        case .barrelFist:
            if left > 0.2 && gap < 60 && chance(0.5) { return press(chance(0.5) ? .grab : .lowKick) }
            return block(.high, hold)
        case .rootTrap: return left > 0.08 && chance(0.55) ? jumpIn(who) : block(.low, hold)
        case .pounceLeap: return left > 0.1 && chance(0.25) ? press(.lowPunch) : block(.high, hold + 0.2)
        case .overload, .fullStroke, .aerosol:
            if kind == .aerosol && chance(0.5) { return press(.lowKick) }       // duck under the cloud
            return block(.high, hold)
        case .diveBite, .pounce, .pinwheel, .airSlash, .flyingKick, .risingKick, .flipKick, .hammer, .bellyFlop, .stomp: return block(.high, hold + 0.1)
        default: return block(a.level, hold)
        }
    }

    /// Nothing urgent: pick something to do, depending on the distance and what the opponent is up to.
    private mutating func choose(_ me: FighterBody, _ foeWho: Fighter, _ seen: Seen, gap: Double, stage: Stage) {
        let fresh = me.who.rawValue >= Fighter.ohm.rawValue, hush = me.who == .hush, snap = me.who == .snapdragon, near = style(me.who).near
        let cornered = min(me.x - stage.left, stage.right - me.x) < 90 && (seen.x > me.x) == (me.x < 400)

        // Someone jumping in
        if !seen.grounded && seen.state != .knocked && gap < 150 {
            if chance(skill.block) { script = pick([(2, press(.lowPunch)), (hush || snap || me.who == .ohm || me.who == .flashpoint ? 2 : (fresh ? 0 : 0.2), press(.upSpecial)), (2, block(.high, 0.4))]) }
            return
        }
        // Can't be hit yet: move up and wait.
        if seen.state == .gettingUp || seen.state == .knocked && !seen.grounded {
            if gap > near { script = walk(1, 0.12) } else { script = chance(skill.guess) ? block(.high, 0.25) : [] }
            return
        }
        if seen.state == .down || seen.state == .knocked {
            if me.who == .piston && gap <= 80 && chance(skill.combo * 0.6) { script = press(.downSpecial); return }
            if gap > near && gap < 400, chance(0.5), let move = boost(me) { script = move; return }
            if gap <= near + 10 && chance(skill.combo) { script = press(pick([(2, .punch), (1, .kick)])) } else if gap > near { script = walk(1, 0.12) }
            return
        }

        // In the paint: hop out rather than slide around.
        if puddle != nil && gap > 40 && chance(0.5) { script = jump(chance(0.7) || cornered ? 1 : -1); return }

        // Someone who keeps blocking invites the other level, or a grab.
        let high = seen.guarding == .low ? 2.5 : (seen.guarding == .high ? 0.4 : 1)
        let low = seen.guarding == .high ? 2.5 : (seen.guarding == .low ? 0.4 : 1)
        let grab = seen.guarding != nil ? 2.5 : 1

        if gap <= near {
            script = pick([(3 * high, press(.punch)), (2 * high, press(.kick)), (1.8 * low, press(.lowKick)), (1.3 * low, press(.lowPunch)),
                           (1.6 * grab, press(.grab)), (6 * skill.guess, block(chance(0.6) ? .high : .low, between(0.2...0.5))),
                           (cornered ? 0 : 1, walk(-1, 0.25)), (0.5, jump(cornered ? 1 : -1)), (fresh ? 0 : (snap ? 0 : (hush ? 0.3 : 0.5)), press(.downSpecial)),
                           (fresh ? 0 : (hush || snap ? 0.3 : 0.5), press(.special)), (fresh ? 1.2 : 0, own(me.who, gap: gap, shell: me.shell, charge: me.charge) ?? press(.punch))])
        } else if gap < 210 {
            let opener: [Press] = pick([(3 * high, press(.punch)), (2 * high, press(.kick)), (1.8 * low, press(.lowKick)), (1.8 * grab, press(.grab))])
            let choice: Int = pick([(4, 0), (1.5, 1), (hush ? 1.5 : (foeWho == .snapdragon ? 2.2 : 1.8), 2), (snap ? 1.8 : 1.2, 3), (cornered ? 0 : 0.8, 4), (4 * skill.guess, 5)])
            switch choice {
            case 0: approach = (near, opener, 0.9)
            case 1: script = jumpIn(me.who)
            case 2: script = [Press(0.05, x: 1) { $0.dash = true }, Press(0.12, x: 1)] + opener
            case 3:
                if fresh { script = own(me.who, gap: gap, shell: me.shell, charge: me.charge) ?? walk(1, 0.15) } else if hush { script = press(.special) } else if snap {
                    script = press(gap > 115 && chance(0.4) ? .downSpecial : .special)
                } else {
                    script = press(gap < 90 && chance(0.5) ? .special : (gap < 170 && chance(0.6) ? .downSpecial : .upSpecial))
                }
            case 4: script = walk(-1, between(0.15...0.35))
            default: script = block(chance(0.6) ? .high : .low, between(0.2...0.5))
            }
        } else {
            if fresh && chance(0.35), let move = own(me.who, gap: gap, shell: me.shell, charge: me.charge) { script = move; return }
            script = pick([(4, walk(1, between(0.2...0.5))), (hush ? 2 : 1.5, [Press(0.05, x: 1) { $0.dash = true }, Press(0.15, x: 1)]), (1, jump(1)),
                           (hush && gap < 280 ? 0.8 : 0, press(.special)), (hush || snap || fresh ? 0 : 1, press(.upSpecial)), (snap && gap < 250 ? 2 : 0, press(.downSpecial)), (0.8, walk(-1, 0.2))])
        }
    }
}
