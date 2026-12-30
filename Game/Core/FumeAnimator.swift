#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

struct FumeAnimator {
    var who = Fighter.fume
    private(set) var pose = FumePose.idle
    private var stride = 0.0

    /// Eases toward a pose. Spin is set directly, never blended.
    private mutating func move(to goal: FumePose, _ rate: Double, _ dt: Double, spin: Double = 0) {
        pose = FumePose.blend(pose, goal, smoothing(rate, dt))
        pose.spin = spin
        pose.nozzle = goal.nozzle
    }

    private mutating func walk(_ speed: Double, _ dt: Double) -> FumePose {
        let reach = 9 + 9 * clamp(abs(speed) / 245, 0, 1)
        stride += speed * dt / (reach * FumeArt.scale)
        return (speed > 150 ? FumePose.jog : .idle).stepping(stride, reach: reach)
    }

    /// One hand holds on, the other punches.
    private mutating func jab(_ time: Double, _ dt: Double) {
        move(to: time < who.holdJab.data.startup - 0.02 ? .holdReady : .holdHit, 50, dt)
    }

    mutating func update(_ body: FighterBody, dt: Double) {
        switch body.state {
        case .idle: move(to: body.sinceLanding < 0.11 ? .crouch : (body.celebrating ? .victory : .idle), body.sinceLanding < 0.11 ? 32 : 14, dt)
        case .forward, .backward: move(to: walk(body.vx * body.facing, dt), 26, dt)
        case .crouch: move(to: .crouch, 15, dt)
        case .windup: move(to: .crouch, 28, dt)
        case .blockHigh: move(to: .guardHigh, 34, dt)
        case .blockLow: move(to: .guardLow, 34, dt)
        case .hurt:
            switch body.reaction {
            case .flinchLow: move(to: .flinchLow, 42, dt)
            case .stagger: move(to: .stagger, 38, dt)
            default: move(to: .flinchHigh, 42, dt)
            }
        case .knocked: body.grounded ? move(to: body.sinceHurt < 0.13 ? .swept : .down, 15, dt) : move(to: .airborne, 16, dt)
        case .down: move(to: .down, 20, dt)
        case .gettingUp: move(to: .gettingUp, 15, dt)
        case .holding:
            if let time = body.holdJabTime, time < 0.22 { jab(time, dt) }
            else { move(to: (body.hold?.lift ?? 0) > 0 ? .lift : .grabHold, 28, dt) }
        case .held: move(to: body.y > 12 ? .carried : (body.sinceHurt < 0.14 ? .flinchLow : .flinchHigh), 28, dt)
        case .afterimage: move(to: .idle, 14, dt)
        case .rise: move(to: .rise, 22, dt)
        case .fall: move(to: .fall, 14, dt)
        case .dash: move(to: body.moveDirection * body.facing > 0 ? .charge : .stagger, 40, dt)
        case .roll: move(to: .tuck, 34, dt, spin: 360 * (body.rollProgress ?? 0) * body.moveDirection * body.facing)
        case .attack:
            guard let (kind, time) = body.attack else { return }
            let a = kind.data
            if time < a.startup - 0.03 { move(to: .attack(kind, striking: false), a.startup > 0.25 ? 16 : 34, dt) }
            else if time < a.startup + a.active + a.recovery * 0.45 { move(to: .attack(kind, striking: true), 55, dt) }
            else { move(to: body.grounded ? .idle : .fall, 13, dt) }
        }
    }

    mutating func update(_ dummy: TrainingDummy, dt: Double) {
        switch dummy.state {
        case .standing, .blocking:
            switch dummy.guarding {
            case .high: move(to: .guardHigh, 24, dt)
            case .low: move(to: .guardLow, 24, dt)
            case .unblockable, nil: if dummy.walking { move(to: walk(135, dt), 20, dt) } else { move(to: dummy.shoving > 0 ? .grabHold : .idle, dummy.shoving > 0 ? 45 : 11, dt) }
            }
        case .held: move(to: dummy.y > 12 ? .carried : (dummy.sinceHit < 0.14 ? .flinchLow : .flinchHigh), 28, dt)
        case .attacking where dummy.grabbing:
            if dummy.jabs > 0 && dummy.jabTime < 0.22 { jab(dummy.jabTime, dt) }
            else { move(to: dummy.hold.lift > 0 ? .lift : .grabHold, 28, dt) }
        case .attacking(let kind):
            let a = kind.data(by: who), t = dummy.attackTime
            let ready: FumePose, hit: FumePose
            switch kind {
            case .high: (ready, hit) = who == .fume ? (.hookReady, .hookHit) : (.move(who, .three, false), .move(who, .three, true))
            case .low: (ready, hit) = who == .fume ? (.lowReady, .lowHit) : (.move(who, .sweep, false), .move(who, .sweep, true))
            case .grab: (ready, hit) = (.grabReady, .grabHold)
            }
            if t < a.startup - 0.05 { move(to: ready, 12, dt) }
            else if t < a.startup + a.active + 0.16 { move(to: hit, 45, dt) }
            else { move(to: .idle, 9, dt) }
        case .reacting(.flinchHigh): move(to: .flinchHigh, 42, dt)
        case .reacting(.flinchLow): move(to: .flinchLow, 42, dt)
        case .reacting(.stagger): move(to: .stagger, 38, dt)
        case .reacting(.knockdown): dummy.sinceHit < 0.13 ? move(to: .swept, 20, dt) : move(to: .down, 13, dt)
        case .airborne, .reacting(.launch): move(to: .airborne, 15, dt)
        case .down: move(to: .down, 20, dt)
        case .gettingUp: move(to: .gettingUp, 13, dt)
        }
    }
}
