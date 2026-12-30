/// The practice partner: takes hits, reacts and recovers. Depending on the practice mode they also block or attack.
struct TrainingDummy {
    static let fullHealth = 150.0
    let who: Fighter
    var hurtHalfWidth: Double { who.hurtHalfWidth }
    /// How tall they are as a target. Lying down is lower, but still in reach of every attack.
    var hurtHeight: Double { state == .down ? 76 : (guarding == .low ? who.crouchHeight : who.standHeight) }

    init(_ who: Fighter = .fume, x: Double = 545, mode: PracticeMode = .stands) {
        self.who = who
        self.mode = mode
        let width = who == .hush ? 28.0 : (who == .fume ? 42 : (who == .snapdragon ? 30 : who.standingRoom + 3.5))
        obstacle = who.heavy ? Obstacle(x: x, halfWidth: width, height: 104, pushSpeed: 110) : Obstacle(x: x, halfWidth: width, height: 98, pushSpeed: 175)
    }

    var mode = PracticeMode.stands
    /// Which attacks he is blocking right now. He can't block while reacting to a hit, so real combos still work.
    var guarding: Level? {
        guard state == .standing || state == .blocking else { return nil }
        return mode == .blocksHigh ? .high : (mode == .blocksLow ? .low : nil)
    }
    private(set) var walking = false
    private(set) var attackTime = 0.0
    private var attackDone = false          // each attack connects at most once
    private var attackWait = 0.8
    private var attackCount = 0
    private var pushback = 0.0

    /// The attack that can connect right now, if any.
    var strike: PracticeAttack? {
        guard case .attacking(let kind) = state, !attackDone else { return nil }
        let a = kind.data(by: who)
        return attackTime >= a.startup && attackTime < a.startup + a.active ? kind : nil
    }

    /// The attack landed or was blocked. The attacker gets pushed back too, and further if the target can't slide away.
    mutating func confirmContact(_ a: Attack, blocked: Bool, targetAtWall: Bool, pushes: Bool = true) {
        attackDone = true
        guard pushes else { return }
        let base = blocked ? 170.0 : 130
        pushback = -facing * (targetAtWall ? (base * base + a.knockback * a.knockback).squareRoot() : base)
    }

    /// Has hold of the player. The same rules apply as for the player: hang on too long and they break out.
    private(set) var grabbing = false
    enum HoldEvent { case jab, toss(Double), lostGrip }
    private(set) var holdEvent: HoldEvent?      // what happened this step while holding on
    private(set) var hold: (lift: Double, back: Bool) = (0, false)
    private(set) var jabTime = 0.0              // since the last jab started
    private(set) var jabs = 0
    private(set) var shoving = 0.0              // counts down after breaking out of a grab
    private var gripLeft = 0.0
    private var grabCount = 0
    var grip: Double? { grabbing && hold.lift == 0 ? max(0, gripLeft / who.tuning.gripTime) : nil }

    mutating func startHold() {
        attackDone = true
        grabbing = true
        hold = (0, false)
        jabTime = 0
        jabs = 0
        gripLeft = who.tuning.gripTime
        grabCount += 1
    }
    /// The player got away early by pressing Grab.
    mutating func endHold() {
        grabbing = false
        attackTime = PracticeAttack.grab.data(by: who).startup + PracticeAttack.grab.data(by: who).active
        pushback = -facing * 260
    }

    /// Takes turns: throw right away, jab twice then throw, jab once then throw backward, or get greedy and lose the grip.
    private mutating func holdOn(_ dt: Double) {
        let plans: [(jabs: Int, back: Bool)] = [(0, false), (2, false), (1, true), (99, false)]
        let t = who.tuning, plan = plans[(grabCount - 1) % 4]
        if hold.lift > 0 {
            hold.lift += dt / t.throwTime
            guard hold.lift >= 1 else { return }
            if hold.back { facing = -facing }
            endHold()
            pushback = 0
            holdEvent = .toss(facing)
            return
        }
        let strike = who.holdJab.data.startup, before = jabTime
        gripLeft -= dt
        jabTime += dt
        if jabs > 0 && before < strike && jabTime >= strike { holdEvent = .jab }
        if jabs < plan.jabs && jabTime > 0.30 {
            jabs += 1
            jabTime = 0
            gripLeft -= t.jabGripCost
        } else if jabs == plan.jabs && jabTime > (jabs == 0 ? 0.42 : 0.30) {
            hold = (0.001, plan.back)
        }
        if gripLeft <= 0 {
            grabbing = false
            state = .reacting(.flinchHigh)
            timer = t.breakoutStun
            combo = 0
            floorHits = 0
            pushback = -facing * 150
            holdEvent = .lostGrip
        }
    }

    /// Throws work on a fighter who is standing, blocking or attacking, but never out of a combo.
    var canBeGrabbed: Bool {
        switch state {
        case .standing, .blocking, .attacking: return true
        default: return false
        }
    }
    /// The player has grabbed them and moves them around.
    mutating func carry(to spot: Vec2, stage: Stage) {
        if state != .held { combo = 0 }
        state = .held
        walking = false
        slide = 0
        pushback = 0
        x = clamp(spot.x, stage.left + obstacle.halfWidth, stage.right - obstacle.halfWidth)
        y = spot.y
        obstacle.solid = false
    }
    /// A jab while being held. It never finishes anyone off.
    mutating func takeHeldJab(_ damage: Double) {
        health = max(min(health, 1), health - damage)
        sinceHit = 0
        combo += 1
    }
    /// The player held on for too long.
    mutating func breakOut() {
        state = .standing
        y = 0
        combo = 0
        shoving = 0.2
        attackWait = 0.25
        slide = -facing * 160
    }
    mutating func toss(_ a: Attack, direction: Double) {
        health = max(0, health - a.damage)
        sinceHit = 0
        combo += 1
        floorHits = Self.maxFloorHits - 1   // one pick-up hit at most after a throw
        airHits = Self.maxAirHits           // can't be hit until he lands
        facing = -direction
        slide = direction * a.knockback
        vy = 260
        state = .airborne
    }

    /// Gas wears them down without interrupting anything, and never finishes them off.
    mutating func breatheGas(_ damage: Double) {
        health = max(min(health, 1), health - damage)
        sinceGas = 0
    }

    static let gravity = 1750.0
    static let ceiling = 135.0      // never knocked higher than this, so he stays on screen and in reach
    /// Limits that keep every combo finite: hits in the air per launch, and hits in total before he is knocked down.
    static let maxAirHits = 4
    static let maxCombo = 9
    static let fallTime = 0.45          // from losing his feet to lying on the floor
    static let maxFloorHits = 3         // hits while he is lying down, per combo

    enum State: Equatable { case standing, reacting(Reaction), airborne, down, gettingUp, blocking, attacking(PracticeAttack), held }

    private(set) var obstacle: Obstacle
    private(set) var facing = -1.0
    private(set) var health = fullHealth
    private(set) var state = State.standing
    private(set) var combo = 0              // hits landed without a chance to recover
    private(set) var sinceHit = 100.0
    private var sinceGas = 100.0
    private(set) var slowed = 0.0
    private(set) var y = 0.0
    private var vy = 0.0
    private var airHits = 0
    private var floorHits = 0
    private var slide = 0.0
    private var timer = 0.0

    var x: Double { get { obstacle.x } set { obstacle.x = newValue } }
    var canBeHit: Bool {
        switch state {
        case .standing, .blocking, .attacking: return true
        case .reacting(.knockdown): return health > 0 && combo < Self.maxCombo
        case .reacting: return true
        case .airborne: return airHits < Self.maxAirHits
        case .down: return health > 0 && floorHits < Self.maxFloorHits && combo < Self.maxCombo
        case .held: return false
        case .gettingUp: return false       // a moment of safety, so he can't be trapped on the floor
        }
    }

    func touches(_ a: Attack, from x: Double, y: Double, facing: Double) -> Bool {
        let near = (self.x - x) * facing - hurtHalfWidth, far = near + hurtHalfWidth * 2
        return canBeHit && far >= a.reach.lowerBound && near <= a.reach.upperBound
            && y + a.height.upperBound >= self.y && y + a.height.lowerBound <= self.y + hurtHeight
    }

    /// Takes an incoming attack. Returns true if it was blocked.
    mutating func take(_ a: Attack, direction: Double) -> Bool {
        walking = false
        var fresh = state == .standing || state == .blocking
        if case .attacking = state { fresh = true }
        if guarding == a.level {
            state = .blocking
            timer = Attack.blockStun
            slide = direction * 110
            combo = 0
            return true
        }
        if fresh { combo = 0; floorHits = 0 }
        combo += 1
        // Long combos do less and less, so no single opening can end a match.
        health = max(0, health - a.damage * max(0.4, 1 - 0.1 * Double(combo - 1)))
        sinceHit = 0
        slowed = max(slowed, a.slow)
        grabbing = false
        slide = direction * a.knockback * (who == .hush ? 1.15 : 1)
        facing = -direction
        let fallen = state == .down || state == .reacting(.knockdown)
        if state == .airborne {
            airHits += 1
            let highest = (2 * Self.gravity * max(12, Self.ceiling - y)).squareRoot()
            vy = min(airHits == Self.maxAirHits ? 260 : highest, a.juggle)
        } else if a.reaction == .launch && !fallen {
            state = .airborne
            airHits = 0
            vy = a.lift
        } else {
            // Any hit while he is falling or on the floor puts him back into a flinch, so the combo carries on.
            // That includes the uppercut and the sweep: players are often still holding down from the last sweep.
            if state == .down { floorHits += 1 }
            var reaction = a.reaction
            if fallen && reaction == .launch { reaction = .flinchHigh }
            if fallen && reaction == .knockdown { reaction = .flinchLow }
            let falls = health == 0 || reaction == .knockdown || combo >= Self.maxCombo
            state = .reacting(falls ? .knockdown : reaction)
            timer = falls ? Self.fallTime : (a.stun > 0 ? a.stun : 0.5)
        }
        return false
    }

    mutating func update(player target: FighterBody, dt: Double, stage: Stage) {
        let player = target.x
        sinceHit += dt
        sinceGas += dt
        slowed = max(0, slowed - dt)
        timer -= dt
        shoving = max(0, shoving - dt)
        holdEvent = nil
        walking = false
        x = clamp(x + (slide + pushback) * dt, stage.left + obstacle.halfWidth, stage.right - obstacle.halfWidth)
        pushback = approach(pushback, 0, 950 * dt)
        slide = approach(slide, 0, (state == .airborne ? 300 : 950) * dt)

        switch state {
        case .standing:
            if abs(player - x) > 4 { facing = player < x ? -1 : 1 }
            if mode == .attacks { fight(target, dt: dt, stage: stage) }
            if min(sinceHit, sinceGas) > 2.5 { health = min(Self.fullHealth, health + 180 * dt) }  // practice never runs out
        case .blocking where timer <= 0:
            state = .standing
        case .attacking(let kind):
            if grabbing { holdOn(dt); break }
            attackTime += dt
            if attackTime >= kind.data(by: who).total {
                state = .standing
                attackWait = 0.5 + Double(attackCount % 3) * 0.3     // uneven, so the rhythm can't be memorized
            }
        case .reacting(let r) where timer <= 0:
            if r == .knockdown { state = .down; timer = health == 0 ? 1.5 : 0.7 } else { state = .standing }
        case .airborne:
            y += vy * dt
            vy -= Self.gravity * dt
            if y <= 0 && vy < 0 {
                y = 0
                vy = 0
                airHits = 0
                state = .down
                timer = health == 0 ? 1.5 : 0.7
            }
        case .down where timer <= 0:
            state = .gettingUp
            timer = 0.35
            if health == 0 { health = Self.fullHealth }
        case .gettingUp where timer <= 0:
            state = .standing
        default: break
        }
        obstacle.solid = state != .airborne && state != .held && !grabbing
        obstacle.height = state == .down ? 60 : (who.heavy ? 104 : 98)
    }

    /// Walks up to the player and attacks, mixing high, low and throws.
    private mutating func fight(_ target: FighterBody, dt: Double, stage: Stage) {
        attackWait -= dt
        let distance = abs(target.x - x)
        let stop = who.rawValue < 3 ? [50.0, 76, 66][who.rawValue] : (who.heavy ? 72 : 52)
        let pace = (who.rawValue < 3 ? [190.0, 135, 165][who.rawValue] : who.tuning.forwardSpeed * 0.57) * (slowed > 0 ? 0.55 : 1)
        if distance > target.who.hurtHalfWidth + stop {
            walking = true
            x = clamp(x + facing * pace * dt, stage.left + obstacle.halfWidth, stage.right - obstacle.halfWidth)
        } else if attackWait <= 0 && target.canBeHit && target.grounded {
            let pattern: [PracticeAttack] = [.high, .low, .high, .grab, .low, .high, .low, .grab]
            state = .attacking(pattern[attackCount % pattern.count])
            attackCount += 1
            attackTime = 0
            attackDone = false
        }
    }

    func isAgainstWall(_ stage: Stage) -> Bool {
        x <= stage.left + obstacle.halfWidth + 2 || x >= stage.right - obstacle.halfWidth - 2
    }
}
