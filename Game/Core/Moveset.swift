/// The part an attack plays. Hush, Fume and Snapdragon came first and have a name for each attack instead.
enum Role: Int, CaseIterable {
    case one, two, three, kick, rise, sweep         // punch, punch, punch; kick; and the two crouching attacks
    case air, airForward, airKick
    case grab, hold
    case special, up, down
    case ripTwo, ripThree                           // Muzzle's second and third swipe
}

extension AttackKind {
    // Names for the specials of the newer fighters
    static let overload = AttackKind.move(.ohm, .special), liveWire = AttackKind.move(.ohm, .up), grounded = AttackKind.move(.ohm, .down)
    static let fullStroke = AttackKind.move(.piston, .special), pressureUp = AttackKind.move(.piston, .up), jackhammer = AttackKind.move(.piston, .down)
    static let aerosol = AttackKind.move(.drip, .special), tag = AttackKind.move(.drip, .up), freshCoat = AttackKind.move(.drip, .down)
    static let badMix = AttackKind.move(.flashpoint, .special), pilotLight = AttackKind.move(.flashpoint, .up), boilOver = AttackKind.move(.flashpoint, .down)
    static let frostbite = AttackKind.move(.cryo, .special), coldShell = AttackKind.move(.cryo, .up), deepFreeze = AttackKind.move(.cryo, .down)
    static let pounceLeap = AttackKind.move(.muzzle, .special), howl = AttackKind.move(.muzzle, .up), rip = AttackKind.move(.muzzle, .down)

    var role: Role? { if case .move(_, let r) = self { return r } else { return nil } }

    /// Lets go of something that does the hitting instead of the fighter's own body.
    var throwsSomething: Bool { projectile != nil }
    var projectile: Projectile.Style? {
        guard case .move(let who, let role) = self else { return nil }
        switch (who, role) {
        case (.ohm, .down): return .shock
        case (.drip, .up): return .paint
        case (.flashpoint, .special): return .flask
        case (.cryo, .down): return .ice
        default: return nil
        }
    }
    /// Helps the fighter using it and never touches the opponent.
    var isBoost: Bool { self == .coldShell || self == .howl }
    /// Rising uppercuts swing over someone lying on the floor, so they can't be repeated on them.
    var passesOverFallen: Bool { self == .risingArc || self == .pilotLight }
    /// Takes off at the end of the wind-up: speed forward and up.
    var leap: (forward: Double, up: Double)? {
        if self == .risingArc { return (110, 760) }
        guard case .move(let who, let role) = self else { return nil }
        if who == .flashpoint && role == .up { return (90, 720) }
        if who == .muzzle && role == .special { return (560, 420) }
        return nil
    }
}

/// How each of the newer fighters hits. Each starts from the timing of a fighter who already feels right, a little quicker, stronger
/// or longer, and has specials of their own. Edit these numbers to change one of them.
struct Moveset {
    var like: Fighter           // whose attacks to start from
    var pace: Double            // wind-up and recovery: higher = slower
    var power: Double           // damage
    var reach: Double
    var special: Attack, up: Attack, down: Attack
    var changes: (Role, inout Attack) -> Void = { _, _ in }

    static func data(_ who: Fighter, _ role: Role) -> Attack { table[who.rawValue - Fighter.ohm.rawValue][role.rawValue] }

    private static let table: [[Attack]] = [ohm, piston, drip, flashpoint, cryo, muzzle].map { set in Role.allCases.map(set.attack) }

    private func attack(_ role: Role) -> Attack {
        let old: [AttackKind]
        switch like {
        case .fume: old = [.straight, .hook, .haymaker, .boot, .liftPunch, .lowBoot, .hammer, .bellyFlop, .stomp, .bearHug, .holdPunch]
        case .snapdragon: old = [.snap, .chomp, .thrash, .thornKick, .upBite, .vineSweep, .diveBite, .pounce, .pinwheel, .vineGrab, .holdBite]
        default: old = [.jab, .cross, .slash, .highKick, .uppercut, .sweep, .airSlash, .flyingKick, .risingKick, .grab, .holdJab]
        }
        var a: Attack
        switch role {
        case .special: a = special
        case .up: a = up
        case .down, .ripTwo, .ripThree: a = down
        default:
            a = old[role.rawValue].data
            a.startup *= pace
            if role == .sweep { a.startup = min(a.startup, 0.305) }     // slow enough to see, quick enough to still catch people
            a.recovery *= pace
            a.reach = a.reach.lowerBound...(a.reach.upperBound * reach)
        }
        a.damage *= power
        changes(role, &a)
        return a
    }

    /// Quick hands that leave a bit of a gap, and a shock for anyone who jumps. Running charges the coils for Overload.
    private static let ohm = Moveset(like: .hush, pace: 1.08, power: 1.0, reach: 1.03,
        special: Attack(startup: 0.25, active: 0.08, recovery: 0.42, damage: 10, reach: 0...94, height: 35...115,
                        reaction: .stagger, stun: 0.52, knockback: 440, freeze: 0.13, juggle: 420),
        up: Attack(startup: 0.09, active: 0.18, recovery: 0.48, damage: 11, reach: -20...78, height: 94...215,
                   reaction: .launch, stun: 0, knockback: 110, freeze: 0.12, lift: 560, juggle: 420),
        down: Attack(startup: 0.34, active: 0.04, recovery: 0.36, damage: 9, reach: 20...230, height: 0...24,
                     reaction: .flinchLow, stun: 0.46, knockback: 120, freeze: 0.08, juggle: -400, level: .low),
        changes: { role, a in if role == .three { a.reach = 0...104 } })

    /// Fume's timing with one enormous arm: longer and heavier, and even slower to bring back.
    private static let piston = Moveset(like: .fume, pace: 1.02, power: 1.12, reach: 1.0,
        special: Attack(startup: 0.27, active: 0.10, recovery: 0.44, damage: 13, reach: 0...156, height: 45...110,
                        reaction: .stagger, stun: 0.52, knockback: 640, freeze: 0.14, juggle: 400),
        up: Attack(startup: 0.20, active: 0.10, recovery: 0.42, damage: 11, reach: 0...92, height: 30...170,
                   reaction: .launch, stun: 0, knockback: 90, freeze: 0.13, lift: 620, juggle: 560),
        down: Attack(startup: 0.25, active: 0.09, recovery: 0.42, damage: 9, reach: 0...86, height: 0...26,
                     reaction: .knockdown, stun: 0, knockback: 90, freeze: 0.12, juggle: -500, level: .low))

    /// The roller keeps people away. Weak hits, but the paint does the rest.
    private static let drip = Moveset(like: .snapdragon, pace: 1.02, power: 0.98, reach: 0.97,
        special: Attack(startup: 0.17, active: 0.20, recovery: 0.36, damage: 8, reach: 10...112, height: 94...130,
                        reaction: .flinchHigh, stun: 0.50, knockback: 200, freeze: 0.08),
        up: Attack(startup: 0.22, active: 0.04, recovery: 0.32, damage: 5, reach: 20...360, height: 76...100,
                   reaction: .flinchHigh, stun: 0.36, knockback: 110, freeze: 0.06, slow: 2.6),
        down: Attack(startup: 0.30, active: 0.10, recovery: 0.32, damage: 5, reach: 20...140, height: 0...20,
                     reaction: .flinchLow, stun: 0.42, knockback: 110, freeze: 0.06, juggle: -400, level: .low))

    /// Best at a distance or right up close, and awkward in between.
    private static let flashpoint = Moveset(like: .hush, pace: 1.04, power: 0.98, reach: 1.02,
        special: Attack(startup: 0.22, active: 0.04, recovery: 0.34, damage: 9.5, reach: 90...270, height: 0...120,
                        reaction: .stagger, stun: 0.50, knockback: 260, freeze: 0.11, juggle: 420),
        up: Attack(startup: 0.08, active: 0.24, recovery: 1.0, damage: 10, reach: -20...62, height: 0...150,
                   reaction: .launch, stun: 0, knockback: 90, freeze: 0.11, lift: 600, juggle: 420),
        down: Attack(startup: 0.17, active: 0.14, recovery: 0.42, damage: 10, reach: -80...76, height: 0...110,
                     reaction: .stagger, stun: 0.48, knockback: 460, freeze: 0.11, level: .low),
        changes: { role, a in if role == .three { a.reach = 0...106 } })

    /// The hammer reaches further than Fume's fists and takes longer to swing.
    private static let cryo = Moveset(like: .fume, pace: 1.15, power: 0.86, reach: 1.06,
        special: Attack(startup: 0.20, active: 0.06, recovery: 0.52, damage: 8, reach: 0...70, height: 0...62,
                        reaction: .flinchLow, stun: 0.50, knockback: 60, freeze: 0.12, level: .unblockable, slow: 2.5),
        up: Attack(startup: 0.30, active: 0.02, recovery: 0.18, damage: 0, reach: 0...0, height: 0...0,
                   reaction: .flinchHigh, stun: 0, knockback: 0, freeze: 0),
        down: Attack(startup: 0.36, active: 0.04, recovery: 0.48, damage: 7.5, reach: 30...300, height: 0...24,
                     reaction: .knockdown, stun: 0, knockback: 110, freeze: 0.10, juggle: -400, level: .low, slow: 1.2))

    /// Short, quick and always in your face.
    private static let muzzle = Moveset(like: .hush, pace: 1.04, power: 0.95, reach: 0.95,
        special: Attack(startup: 0.22, active: 0.36, recovery: 1.0, damage: 10, reach: -10...62, height: -10...84,
                        reaction: .stagger, stun: 0.50, knockback: 220, freeze: 0.11, juggle: 380),
        up: Attack(startup: 0.34, active: 0.02, recovery: 0.16, damage: 0, reach: 0...0, height: 0...0,
                   reaction: .flinchHigh, stun: 0, knockback: 0, freeze: 0),
        down: Attack(startup: 0.12, active: 0.05, recovery: 0.34, damage: 4, reach: 0...78, height: 10...70,
                     reaction: .flinchLow, stun: 0.36, knockback: 90, freeze: 0.05, lunge: 160, level: .low),
        changes: { role, a in
            switch role {
            case .three: a.reach = 0...98
            case .ripTwo: a.startup = 0.07; a.reach = 0...86
            case .ripThree:
                a.startup = 0.09; a.reach = 0...92; a.damage *= 1.6; a.reaction = .stagger; a.stun = 0.5; a.knockback = 420; a.freeze = 0.11
            default: break
            }
        })
}
