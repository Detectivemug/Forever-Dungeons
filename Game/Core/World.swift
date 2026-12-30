#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// Practice: the player's fighter, the practice partner, and the small effects around them.
struct World {
    static let tick = 1.0 / 120
    /// How fast the whole game runs when played. Lower gives everyone more time to react. The round timer isn't affected.
    static let pace = 0.92
    static let width = 844.0
    static let floor = 306.0        // distance from the top of the 844x390 art to the floor line

    private(set) var player: FighterBody
    private(set) var events = MoveEvents()  // what happened since the last frame, for haptics
    /// The joystick direction in use, 0 to 7 counting up from right, for drawing the stick.
    var stickDirection: Int? { mapper.stick.direction }
    let arena: Arena
    let stage: Stage
    private(set) var dummy: TrainingDummy
    private(set) var gas = GasCloud()
    private(set) var shot: Projectile?          // whatever the player last threw
    private(set) var slick = Slick()
    private(set) var blockEvent: AttackKind?        // the player's attack was blocked
    private(set) var hurtEvent: PracticeAttack?     // the opponent's attack landed
    private(set) var guardEvent: PracticeAttack?    // the player blocked one
    private(set) var dodgeEvent: PracticeAttack?    // Hush's afterimage fooled one
    private(set) var armorEvent: PracticeAttack?    // Barrel fist shrugged one off
    private(set) var escapeEvent = false            // the player broke free by pressing Grab
    private(set) var breakoutEvent = false          // someone held on for too long
    private(set) var poundEvent = false             // fists hit the floor
    private(set) var hitEvent: AttackKind?      // the attack that landed since the last frame, for haptics
    /// The opponent's health a moment ago. Drains slowly behind the real bar to show the last combo's damage.
    private(set) var trailingHealth = TrainingDummy.fullHealth
    private(set) var playerTrailingHealth = FighterBody.fullHealth
    /// Combo count to show on screen, or 0 for none.
    var shownCombo: Int { dummy.combo > 1 && dummy.sinceHit < 1.1 ? dummy.combo : 0 }

    private var mapper = InputMapper()
    private var figure: Puppet
    private var dummyFigure: Puppet
    private var freeze = 0.0
    private var shakePlayer = false       // who shudders during the pause
    private var before: Vec2
    private var dummyBefore: Vec2
    private var leftover = 0.0
    private var clock = 0.0

    private var fx = Effects()

    /// `showcase` stands them closer to the middle, for the selection screen.
    init(player who: Fighter = .hush, opponent: Fighter = .fume, mode: PracticeMode = .stands, showcase: Bool = false, arena: Arena = .vatWorks) {
        self.arena = arena
        stage = arena.stage
        player = FighterBody(who, x: showcase ? 330 : 250, facing: 1)
        dummy = TrainingDummy(opponent, x: showcase ? 514 : 545, mode: mode)
        before = Vec2(player.x, 0)
        dummyBefore = Vec2(dummy.x, 0)
        figure = Puppet(who, at: player.x)
        dummyFigure = Puppet(opponent, alternate: who == opponent, at: dummy.x)
    }

    /// Everyone back to the start, with the same fighters and practice mode.
    mutating func restart() { self = World(player: player.who, opponent: dummy.who, mode: dummy.mode, arena: arena) }

    /// Color of the opponent's health bar, which differs when both sides picked the same fighter.
    var opponentColor: UInt32 { player.who == dummy.who ? dummy.who.alternateColor : dummy.who.color }

    /// Switches what the opponent does in practice.
    mutating func nextMode() { dummy.mode = dummy.mode.next }

    /// Runs the game in small fixed steps, so it plays the same on every iPhone.
    mutating func advance(_ seconds: Double, _ controls: Controls, pace: Double = 1) {
        events = MoveEvents()
        hitEvent = nil; blockEvent = nil; hurtEvent = nil; guardEvent = nil; dodgeEvent = nil; armorEvent = nil
        escapeEvent = false; poundEvent = false; breakoutEvent = false
        leftover += min(seconds, 0.1) * pace
        while leftover >= Self.tick - 1e-9 {
            leftover = max(0, leftover - Self.tick)
            step(controls)
        }
    }

    private mutating func step(_ controls: Controls) {
        let dt = Self.tick
        let input = mapper.step(controls, dt: dt)
        before = Vec2(player.x, player.y)
        dummyBefore = Vec2(dummy.x, dummy.y)
        fx.stepSparks(dt)
        if freeze > 0 {
            freeze -= dt
            player.remember(input, 0)   // presses made during the pause wait for it to end
            dummyFigure.pose(dummy, dt: dt)       // the flinch starts during the freeze
            return
        }
        clock += dt
        var inTheWay: Obstacle? = dummy.obstacle
        let e = player.step(input, dt: dt, stage: stage, obstacle: &inTheWay)
        dummy.x = inTheWay?.x ?? dummy.x
        let dummyWasDown = dummy.state == .down
        dummy.update(player: player, dt: dt, stage: stage)
        if dummy.state == .down && !dummyWasDown { fx.puff(count: 5, push: 0, at: dummy.x) }
        if dummy.state == .standing { trailingHealth = approach(trailingHealth, dummy.health, 70 * dt) }
        playerTrailingHealth = player.sinceHurt > 0.5 ? approach(playerTrailingHealth, player.health, 70 * dt) : playerTrailingHealth
        runThrows(e)
        landHit()
        landDummyHit()
        dummyFigure.pose(dummy, dt: dt)
        events.jumped = events.jumped || e.jumped
        events.landed = events.landed || e.landed
        events.dashed = events.dashed || e.dashed
        events.rolled = events.rolled || e.rolled
        events.attacked = e.attacked ?? events.attacked
        figure.pose(player, dt: dt)
        if e.sprayed { gas = GasCloud(x: clamp(player.x + player.facing * 98, stage.left + 40, stage.right - 40)) }
        if let kind = e.launched { shot = Projectile(kind, player.power(kind), from: player.x, player.y, facing: player.facing) }
        if e.painted { slick = Slick(x: clamp(player.x + player.facing * 96, stage.left + 50, stage.right - 50)) }
        if slick.step(dt, x: dummy.x, y: dummy.y) { dummy.breatheGas(Slick.damage) }
        shot?.step(dt, stage)
        landShot()
        if gas.step(dt, targetX: dummy.x, targetY: dummy.y, targetHalfWidth: dummy.hurtHalfWidth) { dummy.breatheGas(GasCloud.damage) }
        poundEvent = poundEvent || e.pounded
        fx.follow(player, figure, e, side: 0, dt: dt)
        fx.step(dt)

        figure.moveScarf(at: Vec2(player.x, player.y), facing: player.facing, clock: clock, dt: dt)
        dummyFigure.moveScarf(at: Vec2(dummy.x, dummy.y), facing: dummy.facing, clock: clock + 1.3, dt: dt)
    }

    private mutating func landHit() {
        guard let kind = player.strike else { return }
        let a = player.power(kind, targetDown: dummy.state == .down)
        if kind.passesOverFallen && dummy.state == .down { return }
        guard dummy.touches(a, from: player.x, y: player.y, facing: player.facing) else { return }
        shakePlayer = false
        if kind.isThrow {
            guard dummy.canBeGrabbed else { return }
            player.confirmGrab()
            moveHeldDummy()
            freeze = a.freeze
            return
        }
        let blocked = dummy.take(a, direction: player.facing)
        if blocked {
            player.confirmBlocked()
            blockEvent = kind
        } else {
            player.confirmHit(knockback: a.knockback, opponentAtWall: dummy.isAgainstWall(stage))
            hitEvent = kind
        }
        freeze = blocked ? 0.05 : a.freeze

        fx.spark(at: dummy.x - player.facing * (dummy.hurtHalfWidth - (blocked ? -4 : dummy.hurtHalfWidth * 0.35)),
              low: max(dummy.y + 12, player.y + a.height.lowerBound),
              high: min(dummy.y + dummy.hurtHeight, player.y + a.height.upperBound), freeze: a.freeze, blocked: blocked)
    }

    /// Something the player threw reaches the opponent.
    private mutating func landShot() {
        guard let s = shot, dummy.canBeHit, s.touches(x: dummy.x, y: dummy.y, halfWidth: dummy.hurtHalfWidth, height: dummy.hurtHeight) else { return }
        shakePlayer = false
        let blocked = dummy.take(s.attack, direction: s.facing)
        if blocked { blockEvent = s.kind } else { hitEvent = s.kind }
        shot?.hit()
        freeze = blocked ? 0.05 : s.attack.freeze
        fx.spark(at: dummy.x - s.facing * dummy.hurtHalfWidth * 0.65, low: max(12, s.spot.y - 10), high: max(24, s.spot.y + 10), freeze: s.attack.freeze, blocked: blocked)
    }

    private mutating func runThrows(_ e: MoveEvents) {
        if player.hold != nil { moveHeldDummy() }
        if e.heldJab {
            let kind = player.who.holdJab
            dummy.takeHeldJab(kind.data.damage)
            hitEvent = kind
            shakePlayer = false
            freeze = kind.data.freeze
            fx.spark(at: dummy.x - player.facing * 12, low: 60, high: 80, freeze: 0.03, blocked: false)
        }
        if let direction = e.tossed {
            dummy.toss(player.who.grab.data, direction: direction)
            hitEvent = player.who.grab
            fx.spark(at: dummy.x, low: dummy.y + 40, high: dummy.y + 60, freeze: 0.08, blocked: false)
        }
        if e.lostGrip {
            dummy.breakOut()
            breakOut(playerFlinches: true)
        }
        if e.escaped {
            dummy.endHold()
            escapeEvent = true
            fx.spark(at: (player.x + dummy.x) / 2, low: 60, high: 80, freeze: 0, blocked: true)
            freeze = 0.08
        }

        // The opponent holding the player
        if dummy.grabbing && !e.escaped { moveHeldPlayer() }
        switch dummy.holdEvent {
        case .jab?:
            let a = dummy.who.holdJab.data
            player.takeHeldJab(a.damage)
            hurtEvent = .grab
            shakePlayer = true
            freeze = a.freeze
            fx.spark(at: player.x - dummy.facing * 8, low: 60, high: 80, freeze: 0.03, blocked: false)
        case .toss(let direction)? where !e.escaped:
            player.beTossed(PracticeAttack.grab.data(by: dummy.who), direction: direction)
            hurtEvent = .grab
        case .lostGrip? where !e.escaped:
            player.breakFree()
            breakOut(playerFlinches: false)
        default: break
        }
    }

    private mutating func breakOut(playerFlinches: Bool) {
        breakoutEvent = true
        shakePlayer = playerFlinches
        freeze = 0.09
        fx.spark(at: (player.x + dummy.x) / 2, low: 70, high: 90, freeze: 0.05, blocked: false)
    }

    private mutating func moveHeldDummy() {
        guard let (lift, back) = player.hold else { return }
        let offset = Fighter.holdOffset(player.who, dummy.who, facing: player.facing, lift: lift, back: back)
        dummy.carry(to: Vec2(player.x + offset.x, offset.y), stage: stage)
    }

    private mutating func moveHeldPlayer() {
        let offset = Fighter.holdOffset(dummy.who, player.who, facing: dummy.facing, lift: min(1, dummy.hold.lift), back: dummy.hold.back)
        player.carry(to: Vec2(dummy.x + offset.x, offset.y), stage: stage)
    }

    private mutating func landDummyHit() {
        guard let kind = dummy.strike, player.canBeHit else { return }
        let a = kind.data(by: dummy.who), facing = dummy.facing
        let near = (player.x - dummy.x) * facing - player.who.hurtHalfWidth
        guard near + player.who.hurtHalfWidth * 2 >= a.reach.lowerBound, near <= a.reach.upperBound,
              a.height.upperBound >= player.y, a.height.lowerBound <= player.y + player.hurtHeight else { return }
        shakePlayer = true
        if kind == .grab {
            guard player.canBeGrabbed else { return }
            player.beGrabbed(direction: facing)
            dummy.startHold()
            moveHeldPlayer()
            freeze = a.freeze
            return
        }
        let outcome = player.take(a, direction: facing)
        if outcome == .dodged { return fool(kind) }
        let blocked = outcome == .blocked, absorbed = outcome == .absorbed
        let wall = player.x < stage.left + player.tuning.halfWidth + 2 || player.x > stage.right - player.tuning.halfWidth - 2
        dummy.confirmContact(a, blocked: blocked, targetAtWall: wall)
        if blocked { guardEvent = kind } else if absorbed { armorEvent = kind } else { hurtEvent = kind }
        freeze = blocked ? 0.06 : a.freeze
        fx.spark(at: player.x - facing * (player.who.hurtHalfWidth + (blocked ? 8 : -10)), low: max(player.y + 12, a.height.lowerBound),
              high: min(player.y + player.hurtHeight, a.height.upperBound), freeze: a.freeze, blocked: blocked)
    }

    /// The attack hits a copy. Hush appears behind the opponent, who is still finishing the swing.
    private mutating func fool(_ kind: PracticeAttack) {
        let from = player.x, side = dummy.facing
        for i in 0..<3 { fx.ghost(at: Vec2(from + side * Double(i) * 7, player.y), player.facing, figure) }
        let behind = dummy.x - side * (dummy.obstacle.halfWidth + player.tuning.halfWidth + 6)
        let fits = behind > stage.left + player.tuning.halfWidth && behind < stage.right - player.tuning.halfWidth
        dummy.confirmContact(kind.data(by: dummy.who), blocked: false, targetAtWall: false, pushes: false)
        player.reappear(at: fits ? behind : from, facing: fits ? side : -side)
        before = Vec2(player.x, player.y)       // jump there, don't slide
        figure.resetScarf(at: before)
        fx.puff(count: 4, push: 0, at: player.x)
        dodgeEvent = kind
        freeze = 0.07
    }

    /// The picture for this frame.
    func layers() -> [Layer] {
        let t = clamp(leftover / Self.tick, 0, 1)
        let mine = Vec2(player.x, player.y), theirs = Vec2(dummy.x, dummy.y)
        // Whoever was hit shudders during the pause.
        let shake = freeze > 0 ? sin(freeze * 260) * 3 : 0
        let foe = Effects.Shot(figure: dummyFigure, at: lerp(dummyBefore, theirs, t), real: theirs, facing: dummy.facing,
                               shudder: (shakePlayer ? 0 : shake) + Effects.struggle(player.grip, clock), breathing: dummy.state == .standing,
                               status: Status(slowed: dummy.slowed, by: player.who))
        let me = Effects.Shot(figure: figure, at: lerp(before, mine, t), real: mine, facing: player.facing,
                              shudder: (shakePlayer ? shake : 0) + Effects.struggle(dummy.grip, clock), breathing: player.state == .idle,
                              alpha: player.fading ? 0.55 : 1, status: Status(player, foe: dummy.who))
        let grip = (player.grip ?? dummy.grip).map { ($0, (me.at.x + foe.at.x) / 2) }
        return fx.picture(back: foe, front: me, gas: [gas, GasCloud()], shots: [shot, nil], slicks: [slick, Slick()], grip: grip, clock: clock)
    }
}
