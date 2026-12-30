enum MoveState { case idle, forward, backward, crouch, windup, rise, fall, dash, roll, attack, blockHigh, blockLow, hurt, knocked, down, gettingUp,
                      holding, held, afterimage }

/// What happened when an attack reached a fighter.
enum Outcome { case hit, blocked, dodged, absorbed }

struct MoveEvents {
    var jumped = false
    var landed = false
    var dashed = false
    var rolled = false
    var attacked: AttackKind?
    var tossed: Double?         // lets go of whoever was grabbed, in this direction
    var heldJab = false         // lands a jab on whoever is being held
    var lostGrip = false        // held on for too long: they break out
    var escaped = false         // breaks out of a grab
    var sprayed = false         // gas comes out
    var pounded = false         // fists hit the floor
    var launched: AttackKind?   // lets go of a projectile
    var painted = false         // rolls wet paint onto the floor
    var boosted: AttackKind?    // Cold shell or Howl takes effect
}

/// The movement rules for one fighter. `y` is height above the floor.
struct FighterBody {
    /// Moves that lock the player in until they finish.
    private enum Action {
        case none
        case windup(left: Double, direction: Double, fromDash: Bool)
        case dash(left: Double)
        case roll(left: Double)
        case recovery(left: Double)
        case shift(to: AttackKind)      // crouching down or standing up to throw this attack
        case attack(AttackKind, time: Double, contact: Contact)
        case blockStun(left: Double)
        case hurt(Reaction, left: Double)
        case knocked(left: Double)      // falling over, or thrown out of the air
        case down(left: Double)
        case gettingUp(left: Double)
        case holding(time: Double, grip: Double, jab: Double?)      // has grabbed the opponent; `jab` is how far into one
        case throwing(left: Double, back: Bool)
        case held(time: Double, direction: Double)  // is being grabbed
        case afterimage(time: Double)
    }

    enum Contact { case none, hit, blocked }
    static let fullHealth = 150.0

    let who: Fighter
    var tuning: MovementTuning
    private(set) var health = fullHealth
    private(set) var sinceHurt = 100.0
    /// In a match, both fighters can be juggled and hit on the floor, and health doesn't come back.
    /// In practice, the player only ever faces single attacks, so getting hit is simpler.
    var inMatch = false
    var celebrating = false                 // won the round
    private(set) var combo = 0              // hits taken without a chance to recover
    private(set) var attackCount = 0        // goes up with every attack started
    private var airHits = 0
    private var comboMoves: [AttackKind] = []   // what this combo has been made of
    private var floorHits = 0
    /// Which attacks are being blocked right now, if any.
    private(set) var guarding: Level?
    var x: Double
    var y = 0.0
    var vx = 0.0
    var vy = 0.0
    var facing: Double              // 1 = right, -1 = left
    private(set) var grounded = true
    private(set) var crouching = false
    /// How far down this fighter is: 0 standing, 1 fully crouched. Changing takes `crouchTime`.
    private(set) var crouch = 0.0
    private(set) var moveDirection = 0.0    // which way the current dash or roll goes
    private(set) var sinceLanding = 10.0

    private var action = Action.none
    private var dashWait = 0.0
    private var airDashesLeft = 0
    private var jumpBuffer = 0.0
    private var dashBuffer = 0.0
    private var rollBuffer = 0.0
    private var rollBufferSide = 0.0
    private var punchBuffer = 0.0
    private var kickBuffer = 0.0
    private var specialBuffer = 0.0
    private var grabBuffer = 0.0
    private var sinceTakeoff = 10.0
    private var grabStick = 0.0         // where the stick was when the grab started
    private var stickMoved = false      // only a new push throws, not one left over from walking in
    private var throwSide = 0.0
    private var airAttackUsed = false
    private var pushback = 0.0          // kept apart from vx so the next attack's step forward can't cancel it
    private var airDirection = 0.0      // which way this jump goes

    // Effects that last a while
    static let boostTime = 6.0
    private(set) var charge = 0.0       // Ohm: 0 to 1, built up by moving and spent by Overload
    private(set) var wound = 0.0        // Piston: how far Pressure up has been held, 0 to 1
    private(set) var shell = 0.0        // Cryo: seconds of ice left, which takes one hit
    private(set) var howling = 0.0      // Muzzle: seconds left to land a stronger hit
    private(set) var slowed = 0.0       // seconds left of moving slowly
    var slipping = false                // standing in the opponent's paint
    private var spentCharge = 0.0

    private var armorUsed = false       // Barrel fist and the shoulder charge shrug off one hit each

    init(_ who: Fighter = .hush, tuning: MovementTuning? = nil, x: Double, facing: Double) {
        self.who = who
        self.tuning = tuning ?? who.tuning
        self.x = x
        self.facing = facing
    }

    var dashing: Bool { if case .dash = action { return true } else { return false } }

    /// 0 to 1 through a roll, or nil when not rolling.
    var rollProgress: Double? {
        if case .roll(let left) = action { return 1 - left / tuning.rollTime } else { return nil }
    }

    /// The attack in progress and how far into it we are.
    var attack: (kind: AttackKind, time: Double)? {
        if case .attack(let kind, let time, _) = action { return (kind, time) } else { return nil }
    }

    /// Whether the attack in progress has connected yet, and how.
    var contact: Contact { if case .attack(_, _, let c) = action { return c } else { return .none } }
    /// Flash cut goes straight through people, unless it gets blocked.
    var passing: Bool {
        guard case .attack(.flashCut, let time, let contact) = action else { return false }
        return contact != .blocked && time >= AttackKind.flashCut.data.startup && abs(vx) > 100
    }

    /// The attack that can connect right now, if any.
    var strike: AttackKind? {
        guard case .attack(let kind, let time, .none) = action, !kind.throwsSomething, !kind.isBoost else { return nil }
        let a = kind.data
        return time >= a.startup && time < a.startup + a.active ? kind : nil
    }

    /// An attack as it is right now, with any charge, wind-up or howl added.
    func power(_ kind: AttackKind, targetDown: Bool = false) -> Attack {
        var a = kind.data
        if kind == .overload {
            a.damage += 10 * spentCharge
            a.freeze += 0.05 * spentCharge
            a.knockback += 160 * spentCharge
        }
        if kind == .pressureUp { a.damage += 12 * wound; a.freeze += 0.05 * wound }
        if kind == .jackhammer && targetDown { a.damage *= 1.6 }
        if howling > 0 && !kind.isThrow { a.damage *= 1.6; a.freeze += 0.03 }
        return a
    }

    /// Every hit nudges the attacker back, so repeated hits drift out of reach. If the opponent is against a wall and
    /// can't slide, the attacker takes that distance too, so a corner is no better for combos than open floor.
    mutating func confirmHit(knockback: Double, opponentAtWall: Bool) {
        if case .attack(let kind, let time, _) = action { action = .attack(kind, time: time, contact: .hit) }
        howling = 0
        let base = tuning.hitPushback
        if attack?.kind == .flashCut { return }     // carries straight on through
        pushback = -facing * (opponentAtWall && grounded ? (base * base + knockback * knockback).squareRoot() : base)
    }

    /// The attack was blocked: no follow-up, and a bigger push back.
    mutating func confirmBlocked() {
        if case .attack(let kind, let time, _) = action { action = .attack(kind, time: time, contact: .blocked) }
        pushback = -facing * tuning.blockedPushback
    }

    /// The attack met a decoy: it's spent, but nothing pushes back.
    mutating func confirmDodged() {
        if case .attack(let kind, let time, _) = action { action = .attack(kind, time: time, contact: .blocked) }
    }

    /// Just blocked something, and can't act yet.
    var bracing: Bool { if case .blockStun = action { return true } else { return false } }

    var canBeHit: Bool {
        if inMatch {
            switch action {
            case .knocked where !grounded: return airHits < TrainingDummy.maxAirHits
            case .knocked: return health > 0 && combo < TrainingDummy.maxCombo
            case .down: return health > 0 && floorHits < TrainingDummy.maxFloorHits && combo < TrainingDummy.maxCombo
            default: break
            }
        }
        switch action {
        case .knocked, .down, .gettingUp, .holding, .throwing, .held: return false
        case .attack(.risingArc, let time, _): return time > tuning.risingArcSafeTime
        case .attack(.pilotLight, let time, _): return time > tuning.pilotLightSafeTime
        default: return true
        }
    }

    /// How tall the fighter is as a target. High attacks still reach a crouch, but pass over a roll.
    var hurtHeight: Double {
        switch state {
        case .roll: return who.rollHeight
        case .crouch, .blockLow:
            if case .recovery = action { return who.crouchHeight }
            return crouch >= 0.5 ? who.crouchHeight : who.standHeight
        case .down: return 76
        default: return who.standHeight
        }
    }

    /// During Barrel fist's wind-up, the first high attack hurts but doesn't stop the punch.
    var armored: Bool {
        switch action {
        case .attack(.barrelFist, let time, _): return !armorUsed && time < AttackKind.barrelFist.data.startup
        case .dash: return !armorUsed && who == .fume && grounded && moveDirection == facing     // the shoulder charge
        default: return false
        }
    }

    var reaction: Reaction? { if case .hurt(let r, _) = action { return r } else { return nil } }

    /// Throws only catch a fighter who is on the ground and not already reacting, rolling or fading.
    var canBeGrabbed: Bool {
        guard grounded else { return false }
        switch action {
        case .none, .blockStun, .dash, .recovery, .attack, .afterimage, .shift: return canBeHit
        default: return false
        }
    }

    /// True while a decoy is up to fool an attack. Throws aren't fooled.
    var fading: Bool { if case .afterimage(let time) = action { return time < tuning.afterimageTime } else { return false } }

    /// How far through throwing someone this fighter is, 0 to 1, and whether it goes over the shoulder. Zero while just holding on.
    var hold: (lift: Double, back: Bool)? {
        switch action {
        case .holding: return (0, false)
        case .throwing(let left, let back): return (1 - left / tuning.throwTime, back)
        default: return nil
        }
    }
    /// How much grip is left, 1 to 0, while holding on.
    var grip: Double? { if case .holding(_, let grip, _) = action { return max(0, grip / tuning.gripTime) } else { return nil } }
    /// How far into a jab, in seconds, while holding on.
    var holdJabTime: Double? { if case .holding(_, _, let jab) = action { return jab } else { return nil } }

    mutating func confirmGrab() {
        punchBuffer = 0
        action = .holding(time: 0, grip: tuning.gripTime, jab: nil)
        vx = 0
        pushback = 0
    }

    mutating func beGrabbed(direction: Double) {
        clearBuffers()
        guarding = nil
        combo = 0
        action = .held(time: 0, direction: direction)
        facing = -direction
        vx = 0
        pushback = 0
    }

    /// Moved around by whoever is holding on.
    mutating func carry(to spot: Vec2, stage: Stage) {
        x = clamp(spot.x, stage.left + tuning.halfWidth, stage.right - tuning.halfWidth)
        y = spot.y
    }

    /// A jab while being held. It never finishes anyone off.
    mutating func takeHeldJab(_ damage: Double) {
        health = max(min(health, 1), health - damage)
        sinceHurt = 0
        combo += 1
    }

    /// Gas wears a fighter down without interrupting anything, and never finishes them off.
    mutating func breatheGas(_ damage: Double) { health = max(min(health, 1), health - damage) }

    /// The one being held got away early.
    mutating func releaseHold() {
        clearBuffers()
        action = .recovery(left: 0.3)
        pushback = -facing * 260
    }

    mutating func beTossed(_ a: Attack, direction: Double) {
        health = max(0, health - a.damage)
        sinceHurt = 0
        grounded = false
        facing = -direction
        vx = direction * a.knockback * tuning.weight
        vy = inMatch ? 260 : 330
        combo += 1
        airHits = TrainingDummy.maxAirHits         // can't be hit until landing
        floorHits = TrainingDummy.maxFloorHits - 1  // and only once after that
        action = .knocked(left: 0)
    }

    /// Gets away from a grab, free to hit back.
    mutating func breakFree() {
        guard case .held(_, let direction) = action else { return }
        clearBuffers()
        action = .recovery(left: 0.06)
        y = 0
        pushback = direction * 150
    }

    /// The decoy took the hit: reappear at the given spot, free to act straight away.
    mutating func reappear(at spot: Double, facing side: Double) {
        x = spot
        facing = side
        action = .none
        vx = 0
        pushback = 0
    }

    private mutating func clearBuffers() {
        jumpBuffer = 0; dashBuffer = 0; rollBuffer = 0; punchBuffer = 0; kickBuffer = 0; specialBuffer = 0; grabBuffer = 0
    }

    /// Takes an incoming attack.
    mutating func take(_ a: Attack, kind: AttackKind? = nil, direction: Double) -> Outcome {
        if fading { return .dodged }
        if guarding == a.level {
            action = .blockStun(left: Attack.blockStun)
            vx = 0
            pushback = direction * 90
            return .blocked
        }
        var falling = false, reeling = false
        switch action {
        case .knocked, .down: falling = grounded; reeling = true
        case .hurt: reeling = true
        default: break
        }
        // Cold shell: the ice breaks instead. Being caught mid-combo is too late for it.
        if shell > 0 && !reeling {
            shell = 0
            health = max(1, health - a.damage * 0.35)
            sinceHurt = 0
            return .absorbed
        }
        slowed = max(slowed, a.slow)
        if !reeling { combo = 0; floorHits = 0; airHits = 0; comboMoves = [] }
        // The same move again in one combo holds them for less and less, so nothing chains into itself forever.
        let repeats = comboMoves.filter { $0 == kind }.count
        if let kind { comboMoves.append(kind) }
        combo += 1
        // Long combos do less and less, so no single opening can end a round.
        health = max(0, health - a.damage * (inMatch ? max(0.4, 1 - 0.1 * Double(combo - 1)) : 1))
        sinceHurt = 0
        // Paint sticks no matter what, so Tag stops a charge.
        if armored && a.level == .high && a.slow == 0 && health > 0 {
            armorUsed = true
            return .absorbed
        }
        guarding = nil
        vx = 0
        clearBuffers()
        if inMatch {
            react(to: a, direction: direction, falling: falling, repeats: repeats)
        } else if !grounded {
            vx = direction * 150
            vy = 220
            action = .knocked(left: 0)
        } else if health == 0 || a.reaction == .knockdown || a.reaction == .launch {
            pushback = direction * a.knockback * tuning.weight
            action = .knocked(left: 0.35)
        } else {
            pushback = direction * a.knockback * tuning.weight
            action = .hurt(a.reaction, left: a.stun)
        }
        return .hit
    }

    /// The same rules as for the practice partner: launches, juggles, and flinching up off the floor.
    private mutating func react(to a: Attack, direction: Double, falling: Bool, repeats: Int) {
        let push = direction * a.knockback * tuning.weight
        facing = -direction
        if !grounded {
            if case .knocked = action {
                airHits += 1
                let highest = (2 * TrainingDummy.gravity * max(12, TrainingDummy.ceiling - y)).squareRoot()
                vy = min(airHits == TrainingDummy.maxAirHits ? 260 : highest, a.juggle)
                vx = push
            } else {
                airHits = 1         // knocked out of a jump
                vy = 220
                vx = direction * 150
            }
            action = .knocked(left: 0)
        } else if a.reaction == .launch && !falling {
            airHits = 0
            grounded = false
            vx = push
            vy = a.lift
            pushback = 0
            action = .knocked(left: 0)
        } else {
            if case .down = action { floorHits += 1 }
            var reaction = a.reaction
            if falling && reaction == .launch { reaction = .flinchHigh }
            if falling && reaction == .knockdown { reaction = .flinchLow }
            pushback = push
            let falls = health == 0 || reaction == .knockdown || combo >= TrainingDummy.maxCombo
            action = falls ? .knocked(left: TrainingDummy.fallTime) : .hurt(reaction, left: (a.stun > 0 ? a.stun : 0.5) * max(0.4, 1 - 0.25 * Double(repeats)))
        }
    }

    var state: MoveState {
        switch action {
        case .dash: return .dash
        case .roll: return .roll
        case .windup: return .windup
        case .recovery: return .crouch
        case .shift(let kind): return kind.isCrouching ? .crouch : .idle
        case .attack: return .attack
        case .blockStun: return guarding == .low ? .blockLow : .blockHigh
        case .hurt: return .hurt
        case .knocked: return .knocked
        case .down: return .down
        case .gettingUp: return .gettingUp
        case .holding, .throwing: return .holding
        case .held: return .held
        case .afterimage: return .afterimage
        case .none: break
        }
        if !grounded { return vy > 0 ? .rise : .fall }
        if let guarding { return guarding == .low ? .blockLow : .blockHigh }
        if crouching { return .crouch }
        if abs(vx) < 25 { return .idle }
        return vx * facing > 0 ? .forward : .backward
    }

    mutating func step(_ input: MoveInput, dt: Double, stage: Stage, obstacle: inout Obstacle?) -> MoveEvents {
        var events = MoveEvents()
        let t = tuning
        sinceLanding += dt
        sinceTakeoff += dt
        sinceHurt += dt
        if !inMatch, sinceHurt > 2.5, health > 0, case .none = action { health = min(Self.fullHealth, health + 180 * dt) }  // practice never runs out
        dashWait = max(0, dashWait - dt)
        shell = max(0, shell - dt)
        howling = max(0, howling - dt)
        slowed = max(0, slowed - dt)
        if who == .ohm && grounded { charge = min(1, charge + abs(vx) * dt / 900) }
        remember(input, dt)
        moveStance(input, dt)

        continueAction(input, dt, &events)
        if grounded { startAction(input, &events) } else { startAirAction(input, &events) }
        crouching = false
        updateGuard(input)

        switch action {
        case .dash:
            vx = moveDirection * t.dashSpeed * (slowed > 0 ? 0.5 : 1)
            vy = 0          // an air dash is a flat line
        case .roll: vx = moveDirection * t.rollSpeed
        case .recovery, .blockStun, .hurt, .down, .gettingUp, .holding, .throwing, .held, .afterimage: vx = 0
        case .knocked:
            if grounded { vx = 0 } else if inMatch {
                vy -= TrainingDummy.gravity * dt
                vx = approach(vx, 0, 300 * dt)
            } else { applyGravity(dt) }
        case .windup: break
        case .attack(.flashCut, let time, let contact):
            let a = AttackKind.flashCut.data
            let moving = contact != .blocked && time >= a.startup && time < a.startup + a.active
            vx = moving ? facing * t.flashCutSpeed : approach(vx, 0, 9000 * dt)
        case .attack(.barrelFist, let time, let contact):
            let a = AttackKind.barrelFist.data
            let moving = contact == .none && time >= a.startup - 0.03 && time < a.startup + a.active
            vx = moving ? facing * t.barrelFistSpeed : approach(vx, 0, 5000 * dt)
        case .attack(let kind, let time, _) where grounded && kind.leap != nil:
            vx = 0
            if time >= kind.data.startup, let leap = kind.leap {
                grounded = false
                vx = facing * leap.forward
                vy = leap.up
                airAttackUsed = true
                airDashesLeft = 0
                events.jumped = true
            }
        case .attack, .shift:
            if grounded { vx = approach(vx, 0, 1300 * dt) } else { applyGravity(dt) }
        case .none:
            if grounded {
                crouching = input.down || guarding == .low
                let top = (input.move * facing > 0 ? t.forwardSpeed : t.backwardSpeed) * (slowed > 0 ? 0.55 : 1), grip = slipping ? 0.13 : 1
                let target = crouching || guarding != nil ? 0 : input.move * top
                let speedingUp = target != 0 && vx * target >= 0 && abs(target) > abs(vx)
                vx = approach(vx, target, (speedingUp ? t.groundAcceleration * (slipping ? 0.3 : 1) : t.groundBraking * grip) * dt)
            } else {
                // No steering: vx stays exactly what it was at takeoff.
                applyGravity(dt)
            }
        }

        x += (vx + pushback) * dt
        pushback = approach(pushback, 0, 950 * dt)
        y += vy * dt
        if !grounded && y <= 0 {
            y = 0
            vy = 0
            grounded = true
            sinceLanding = 0
            events.landed = true
            airAttackUsed = false
            if case .attack(let kind, _, _) = action, kind.leap != nil {
                action = .recovery(left: kind == .pounceLeap ? 0.26 : 0.38)      // hit or miss, it always leaves an opening
            } else if case .attack(let kind, _, _) = action, kind == .gasLeak || kind.role == .up {
                vx = 0      // these carry on after landing
            } else if case .attack(_, _, let contact) = action {
                action = contact == .hit ? .none : .recovery(left: t.missedAirAttackLanding)
            }
            if case .knocked = action { lieDown() }
        }

        if obstacle != nil && !passing { separate(from: &obstacle!, stage: stage, dt: dt) }
        let lo = stage.left + t.halfWidth, hi = stage.right - t.halfWidth
        if x < lo { x = lo; vx = max(0, vx) }
        if x > hi { x = hi; vx = min(0, vx) }

        // Like Mortal Kombat: always turn to the opponent, but never in the middle of a move.
        if case .none = action, let o = obstacle, grounded, abs(o.x - x) > 4 { facing = o.x > x ? 1 : -1 }
        return events
    }

    /// Keeps presses for a moment, so one made slightly early still counts. Also runs while a hit freezes the fighters.
    mutating func remember(_ input: MoveInput, _ dt: Double) {
        let t = tuning
        jumpBuffer = input.jumpPressed ? t.inputBuffer : max(0, jumpBuffer - dt)
        dashBuffer = input.dashPressed ? t.inputBuffer : max(0, dashBuffer - dt)
        rollBuffer = input.rollPressed ? t.inputBuffer : max(0, rollBuffer - dt)
        punchBuffer = input.punchPressed ? t.attackBuffer : max(0, punchBuffer - dt)
        kickBuffer = input.kickPressed ? t.attackBuffer : max(0, kickBuffer - dt)
        specialBuffer = input.specialPressed ? t.attackBuffer : max(0, specialBuffer - dt)
        grabBuffer = input.grabPressed ? t.inputBuffer : max(0, grabBuffer - dt)
        if input.rollPressed { rollBufferSide = input.move }
        if attack?.kind.isThrow == true || grip != nil {
            if input.move != grabStick { stickMoved = true }
            if stickMoved && input.move != 0 { throwSide = input.move }
        }
    }

    /// Bends or straightens the knees. Only the recovery of an attack counts, not the attack itself.
    private mutating func moveStance(_ input: MoveInput, _ dt: Double) {
        var goal = input.down ? 1.0 : 0
        switch action {
        case .shift(let kind): goal = kind.isCrouching ? 1 : 0
        case .attack(let kind, let time, _) where time < kind.data.startup + kind.data.active:
            crouch = kind.isCrouching ? 1 : 0
            return
        case .dash, .roll, .windup: crouch = 0; return
        default: break
        }
        crouch = grounded ? approach(crouch, goal, dt / tuning.crouchTime) : 0
    }

    /// Sweeps have a wind-up of their own, so it can start while the crouch is still finishing.
    private func inStance(for kind: AttackKind) -> Bool { kind.isCrouching ? crouch >= (kind.isSweep ? 0.6 : 1) : crouch == 0 }

    /// The block in use. It follows the stick after `guardShift`, and the old one holds until then.
    private func guardLevel(_ input: MoveInput) -> Level {
        let share = min(1, tuning.guardShift / tuning.crouchTime) - 1e-9
        return input.down ? (crouch >= share ? .low : .high) : (crouch <= 1 - share ? .high : .low)
    }

    /// Blocking works from a neutral stance: hold the button, with down for a low block.
    private mutating func updateGuard(_ input: MoveInput) {
        switch action {
        case .none: guarding = grounded && input.block ? guardLevel(input) : nil
        case .blockStun: if input.block { guarding = guardLevel(input) }    // can switch between blocked hits
        default: guarding = nil
        }
    }

    private mutating func lieDown() {
        action = .down(left: inMatch ? 0.7 : (health == 0 ? 1.4 : 0.45))
    }

    private mutating func applyGravity(_ dt: Double) {
        vy = max(vy - tuning.gravity * (vy < 0 ? tuning.fallGravityBoost : 1) * dt, -tuning.maxFallSpeed)
    }

    private mutating func begin(_ kind: AttackKind, _ events: inout MoveEvents) {
        punchBuffer = 0
        kickBuffer = 0
        specialBuffer = 0
        grabBuffer = 0
        armorUsed = false
        attackCount += 1
        wound = 0
        if kind == .overload { spentCharge = charge; charge = 0 }
        action = .attack(kind, time: 0, contact: .none)
        if kind.isSpecial { if grounded { vx = 0 } } else if grounded { vx = facing * max(kind.data.lunge, min(vx * facing, 420)) }    // running or dashing speed carries into the attack
        events.attacked = kind
    }

    /// One button, three moves: with up, with down, or alone.
    private mutating func beginSpecial(_ input: MoveInput, _ events: inout MoveEvents) {
        let kind = who.special(up: input.up, down: input.down)
        clearBuffers()
        if let kind { begin(kind, &events) } else { action = .afterimage(time: 0) }
    }

    private mutating func continueAction(_ input: MoveInput, _ dt: Double, _ events: inout MoveEvents) {
        let t = tuning
        switch action {
        case .none: break
        case .shift(let kind):
            if inStance(for: kind) { begin(kind, &events) }
        case .windup(let left, var direction, let fromDash):
            // Reading the stick until takeoff means a flick to up-right that touches up first still goes right.
            if !input.stickCentered { direction = input.move }
            guard left - dt <= 0 else { action = .windup(left: left - dt, direction: direction, fromDash: fromDash); return }
            action = .none
            let speed = fromDash && direction == moveDirection ? t.dashJumpSpeed
                : (direction * facing > 0 ? t.jumpForwardSpeed : t.jumpBackwardSpeed)
            vx = direction * speed
            vy = t.jumpSpeed
            grounded = false
            airDashesLeft = t.airDashes
            airDirection = direction
            sinceTakeoff = 0
            events.jumped = true
        case .dash(let left):
            guard left - dt <= 0 else { action = .dash(left: left - dt); return }
            action = .none
            dashWait = t.dashCooldown
            guard grounded else { vx = moveDirection * t.airDashExitSpeed; return }
            vx = moveDirection * (input.move == moveDirection ? t.forwardSpeed : t.forwardSpeed * 0.35)
        case .roll(let left):
            action = left - dt <= 0 ? .recovery(left: t.rollRecovery) : .roll(left: left - dt)
        case .recovery(let left):
            action = left - dt <= 0 ? .none : .recovery(left: left - dt)
        case .blockStun(let left):
            action = left - dt <= 0 ? .none : .blockStun(left: left - dt)
        case .hurt(let reaction, let left):
            action = left - dt <= 0 ? .none : .hurt(reaction, left: left - dt)
        case .knocked(let left):
            guard grounded else { return }
            if left - dt <= 0 { lieDown() } else { action = .knocked(left: left - dt) }
        case .down(let left):
            if inMatch && health == 0 { return }        // stays down
            guard left - dt <= 0 else { action = .down(left: left - dt); return }
            if health == 0 { health = Self.fullHealth }
            action = .gettingUp(left: 0.28)
        case .gettingUp(let left):
            action = left - dt <= 0 ? .none : .gettingUp(left: left - dt)
        case .holding(let time, var grip, var jab):
            grip -= dt
            if let j = jab {
                let a = who.holdJab.data
                if j < a.startup && j + dt >= a.startup { events.heldJab = true }
                jab = j + dt >= a.total ? nil : j + dt
            }
            if jab == nil && punchBuffer > 0 {
                punchBuffer = 0
                grip -= t.jabGripCost
                jab = 0
            }
            if grip <= 0 {
                clearBuffers()
                action = .hurt(.flinchHigh, left: t.breakoutStun)
                pushback = -facing * 240
                events.lostGrip = true
            } else if throwSide != 0 && jab == nil && time > 0.08 {
                action = .throwing(left: t.throwTime, back: throwSide * facing < 0)
            } else {
                action = .holding(time: time + dt, grip: grip, jab: jab)
            }
        case .throwing(let left, let back):
            guard left - dt <= 0 else { action = .throwing(left: left - dt, back: back); return }
            if back { facing = -facing }
            clearBuffers()
            action = .recovery(left: 0.2)
            events.tossed = facing
        case .held(let time, let direction):
            if grabBuffer > 0 && time < t.escapeWindow {
                breakFree()
                events.escaped = true
            } else {
                action = .held(time: time + dt, direction: direction)
            }
        case .afterimage(let time):
            action = time + dt >= t.afterimageTime + t.afterimageRecovery ? .none : .afterimage(time: time + dt)
        case .attack(let kind, let time, let contact):
            let a = kind.data, hit = contact == .hit
            // Pressure up waits at the top of its wind-up for as long as Special is held
            if kind == .pressureUp && input.specialHeld && wound < 1 && time >= a.startup - 0.07 {
                wound = min(1, wound + dt / 0.8)
                return
            }
            if time < a.startup && time + dt >= a.startup {
                events.sprayed = kind == .gasLeak
                events.pounded = kind == .groundPound || kind == .jackhammer
                events.painted = kind == .freshCoat
                if kind.throwsSomething { events.launched = kind }
                if kind == .coldShell { shell = Self.boostTime; events.boosted = kind }
                if kind == .howl { howling = Self.boostTime; events.boosted = kind }
            }
            if hit && grounded && kind.cancelsIntoSpecial && specialBuffer > 0 {
                beginSpecial(input, &events)
                return
            }
            let canContinue = hit && time >= a.startup + a.active
            if hit && grounded && kind.canJumpAfterHit && jumpBuffer > 0 {
                jumpBuffer = 0
                action = .windup(left: t.jumpWindup, direction: input.move, fromDash: false)
            } else if canContinue, let next = kind.followUp(punch: punchBuffer > 0, kick: kickBuffer > 0, down: input.down) {
                begin(next, &events)
            } else {
                // A sweep that lands recovers sooner, so there's time to follow up before they get up.
                action = time + dt >= a.total - (hit && kind.isSweep ? 0.08 : 0) ? .none : .attack(kind, time: time + dt, contact: contact)
            }
        }
    }

    private mutating func startAction(_ input: MoveInput, _ events: inout MoveEvents) {
        let t = tuning
        // While blocking, a thumb that slips to a diagonal must not turn into a roll or a jump.
        if input.block { jumpBuffer = 0; rollBuffer = 0; dashBuffer = 0 }
        var free = false, wasDashing = false, jumping = false
        switch action {
        case .none: free = true
        case .dash: wasDashing = true       // the one move a jump can cut short
        case .windup: jumping = true        // pushing up for a special starts a jump first
        default: break
        }
        if specialBuffer > 0 && (free || wasDashing || (jumping && input.up)) {
            if wasDashing { dashWait = t.dashCooldown }
            beginSpecial(input, &events)
        } else if grabBuffer > 0 && (free || wasDashing) {
            if wasDashing { dashWait = t.dashCooldown }
            grabStick = input.move
            stickMoved = false
            throwSide = 0
            begin(who.grab, &events)
        } else if jumpBuffer > 0 && (free || wasDashing) {
            jumpBuffer = 0
            if wasDashing { dashWait = t.dashCooldown }
            action = .windup(left: t.jumpWindup, direction: input.move, fromDash: wasDashing)
        } else if rollBuffer > 0 && free {
            rollBuffer = 0
            moveDirection = rollBufferSide
            action = .roll(left: t.rollTime)
            events.rolled = true
        } else if (punchBuffer > 0 || kickBuffer > 0) && (free || wasDashing) {
            if wasDashing { dashWait = t.dashCooldown }
            let punch = punchBuffer >= kickBuffer
            let kind = who.groundAttack(punch: punch, down: input.down)
            if inStance(for: kind) { begin(kind, &events) } else {
                clearBuffers()
                action = .shift(to: kind)
            }
        } else if dashBuffer > 0 && dashWait == 0 && free {
            dashBuffer = 0
            moveDirection = input.move == 0 ? facing : input.move
            action = .dash(left: t.dashTime)
            armorUsed = false
            events.dashed = true
        }
    }

    /// One attack per jump, plus an air dash for fighters who have one. The dash is the only way to change direction.
    private mutating func startAirAction(_ input: MoveInput, _ events: inout MoveEvents) {
        guard case .none = action else { return }
        // Up and Special pressed a touch late still counts, early in the jump.
        if specialBuffer > 0 && input.up && sinceTakeoff < 0.15 && !airAttackUsed {
            airAttackUsed = true
            airDashesLeft = 0
            begin(who.special(up: true, down: false)!, &events)
            if let leap = who.special(up: true, down: false)?.leap { vx = 0; vy = leap.up * 0.9 }
            return
        }
        if (punchBuffer > 0 || kickBuffer > 0) && !airAttackUsed {
            airAttackUsed = true
            begin(who.airAttack(punch: punchBuffer >= kickBuffer, way: airDirection * facing), &events)
            return
        }
        guard dashBuffer > 0, airDashesLeft > 0 else { return }
        airDashesLeft -= 1
        dashBuffer = 0
        moveDirection = input.move == 0 ? facing : input.move
        airDirection = moveDirection
        action = .dash(left: tuning.dashTime)
        events.dashed = true
    }

    /// Running into the opponent pushes them. Landing on them slides you off.
    private mutating func separate(from o: inout Obstacle, stage: Stage, dt: Double) {
        let gap = o.halfWidth + tuning.halfWidth
        let offset = x - o.x
        guard o.solid, abs(offset) < gap, y < o.height else { return }

        var side = offset == 0 ? -facing : (offset < 0 ? -1.0 : 1.0)
        let justTouching = gap - abs(offset) <= abs(vx) * dt + 1
        if grounded && justTouching {
            guard vx * side < 0 else { x = o.x + side * gap; return }
            let speed = min(abs(vx), o.pushSpeed)
            let wanted = o.x - side * speed * dt
            let pushed = clamp(wanted, stage.left + o.halfWidth, stage.right - o.halfWidth)
            vx = pushed == wanted ? -side * speed : 0
            o.x = pushed
            x = pushed + side * gap
            return
        }

        let room = side < 0 ? o.x - o.halfWidth - stage.left : stage.right - o.x - o.halfWidth
        if room < tuning.halfWidth * 2 { side = -side }
        // In the air the jump keeps its direction, so it carries on once it is high enough to clear them.
        x = approach(x, o.x + side * gap, max(620, abs(vx) + 60) * dt)
        if grounded && vx * side < 0 { vx = 0 }
    }
}
