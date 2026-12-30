/// How the opponent reacts to being hit.
enum Reaction { case flinchHigh, flinchLow, stagger, knockdown, launch }

/// Where an attack aims, and where a block protects. A standing block stops high attacks, a crouching block stops low ones.
/// Throws go through both.
enum Level { case high, low, unblockable }

/// Everything about one attack. Times are in seconds, distances in arena units from the attacker's feet.
struct Attack {
    var startup: Double         // wind-up before it can hit
    var active: Double          // how long it can hit
    var recovery: Double        // stuck afterwards: this is the window to punish a miss
    var damage: Double
    var reach: ClosedRange<Double>
    var height: ClosedRange<Double>
    var reaction: Reaction
    var stun: Double            // how long the opponent can't act
    var knockback: Double
    var freeze: Double          // both fighters pause on impact, which makes a hit feel solid
    var lunge = 0.0             // small step forward
    var lift = 0.0              // upward speed for a launch
    var juggle = 330.0          // upward speed if the opponent is already in the air; negative slams them down
    var level = Level.high      // which block stops it
    var slow = 0.0              // seconds the opponent moves slowly afterwards
    static let blockStun = 0.14  // how long a blocked attack holds the blocker; shorter than heavy attacks take to recover
    var total: Double { startup + active + recovery }
}

enum AttackKind: Hashable, CaseIterable {
    case jab, cross, slash, highKick, uppercut, sweep, airSlash, flyingKick, risingKick, flipKick
    case grab                               // Hush's grab, and the jab while holding on
    case holdJab
    case flashCut, risingArc                // specials (the third, Afterimage, isn't an attack: see FighterBody)
    // Fume
    case straight, hook, haymaker, boot, liftPunch, lowBoot, hammer, bellyFlop, stomp
    case bearHug                            // his grab, and the punch while holding on
    case holdPunch
    case barrelFist, groundPound, gasLeak   // specials
    // Snapdragon
    case snap, chomp, thrash, thornKick, upBite, vineSweep, diveBite, pounce, pinwheel
    case vineGrab, holdBite
    case vineLash, skyBite, rootTrap        // specials
    // Everyone after them: see Moveset.swift
    case move(Fighter, Role)

    static let allCases: [AttackKind] = [
        .jab, .cross, .slash, .highKick, .uppercut, .sweep, .airSlash, .flyingKick, .risingKick, .flipKick, .grab, .holdJab, .flashCut, .risingArc,
        .straight, .hook, .haymaker, .boot, .liftPunch, .lowBoot, .hammer, .bellyFlop, .stomp, .bearHug, .holdPunch, .barrelFist, .groundPound, .gasLeak,
        .snap, .chomp, .thrash, .thornKick, .upBite, .vineSweep, .diveBite, .pounce, .pinwheel, .vineGrab, .holdBite, .vineLash, .skyBite, .rootTrap,
    ] + Fighter.allCases.filter { $0.rawValue >= Fighter.ohm.rawValue }.flatMap { who in
        Role.allCases.filter { who == .muzzle || $0.rawValue < Role.ripTwo.rawValue }.map { .move(who, $0) }
    }

    /// Edit these numbers to change how combat feels. Hush is first, then Fume, then Snapdragon.
    var data: Attack {
        switch self {
        // Standing punch, punch, punch: two quick hits, then a sword slash
        case .jab: return Attack(startup: 0.05, active: 0.05, recovery: 0.13, damage: 4, reach: 0...64, height: 60...100,
                                 reaction: .flinchHigh, stun: 0.30, knockback: 110, freeze: 0.05, lunge: 90)
        case .cross: return Attack(startup: 0.06, active: 0.05, recovery: 0.17, damage: 5, reach: 0...68, height: 45...95,
                                   reaction: .flinchLow, stun: 0.34, knockback: 120, freeze: 0.06, lunge: 150)
        case .slash: return Attack(startup: 0.11, active: 0.07, recovery: 0.34, damage: 9, reach: 0...125, height: 20...130,
                                   reaction: .stagger, stun: 0.50, knockback: 430, freeze: 0.11, lunge: 190)
        case .highKick: return Attack(startup: 0.10, active: 0.08, recovery: 0.20, damage: 6, reach: 0...72, height: 60...150,
                                      reaction: .flinchHigh, stun: 0.44, knockback: 130, freeze: 0.08, lunge: 130, juggle: 560)
        // Crouching attacks are the low ones: they have to be blocked crouching
        case .uppercut: return Attack(startup: 0.08, active: 0.08, recovery: 0.30, damage: 8, reach: 0...76, height: 40...150,
                                      reaction: .launch, stun: 0, knockback: 60, freeze: 0.11, lunge: 60, lift: 650, juggle: 600, level: .low)
        // Crouching first (crouchTime in Tuning) is most of the warning for these; sweeps wind up a little as well.
        case .sweep: return Attack(startup: 0.26, active: 0.07, recovery: 0.40, damage: 7, reach: 0...74, height: 0...25,
                                   reaction: .knockdown, stun: 0, knockback: 110, freeze: 0.08, juggle: -400, level: .low)
        // In the air
        case .airSlash: return Attack(startup: 0.09, active: 0.10, recovery: 0.18, damage: 8, reach: -10...105, height: -25...110,
                                      reaction: .flinchHigh, stun: 0.42, knockback: 130, freeze: 0.08, juggle: -700)
        // Kicks depend on the jump: forward, straight up, or back
        case .flyingKick: return Attack(startup: 0.07, active: 0.22, recovery: 0.10, damage: 7, reach: 0...68, height: 10...60,
                                     reaction: .stagger, stun: 0.40, knockback: 260, freeze: 0.08)
        case .risingKick: return Attack(startup: 0.06, active: 0.14, recovery: 0.14, damage: 6, reach: 0...78, height: 10...130,
                                        reaction: .flinchHigh, stun: 0.42, knockback: 70, freeze: 0.07, juggle: 480)
        case .flipKick: return Attack(startup: 0.06, active: 0.16, recovery: 0.20, damage: 8, reach: 0...95, height: -10...120,
                                      reaction: .stagger, stun: 0.40, knockback: 200, freeze: 0.09, juggle: 520)
        // Beats blocking, but it's short and slow to recover from
        case .grab: return Attack(startup: 0.07, active: 0.05, recovery: 0.36, damage: 12, reach: 0...46, height: 0...100,
                                  reaction: .launch, stun: 0, knockback: 400, freeze: 0.06, lunge: 60, level: .unblockable)
        case .holdJab: return Attack(startup: 0.07, active: 0.04, recovery: 0.13, damage: 3, reach: 0...46, height: 0...100,
                                     reaction: .flinchHigh, stun: 0, knockback: 0, freeze: 0.05)
        // Specials. Flash cut: dashes through the opponent. Rising arc: a jumping slash that can't be hit on the way up.
        case .flashCut: return Attack(startup: 0.17, active: 0.20, recovery: 0.40, damage: 11, reach: -20...70, height: 20...100,
                                      reaction: .stagger, stun: 0.55, knockback: 40, freeze: 0.12)
        case .risingArc: return Attack(startup: 0.07, active: 0.25, recovery: 1.0, damage: 10, reach: -20...64, height: 0...150,
                                       reaction: .launch, stun: 0, knockback: 90, freeze: 0.11, lift: 620, juggle: 420)

        // Fume: slower to start than Hush, but every hit hurts more and holds the opponent longer
        case .straight: return Attack(startup: 0.08, active: 0.06, recovery: 0.18, damage: 6, reach: 0...80, height: 50...105,
                                      reaction: .flinchHigh, stun: 0.38, knockback: 110, freeze: 0.07, lunge: 100)
        case .hook: return Attack(startup: 0.10, active: 0.06, recovery: 0.24, damage: 7, reach: 0...82, height: 45...105,
                                  reaction: .flinchLow, stun: 0.44, knockback: 120, freeze: 0.08, lunge: 150)
        case .haymaker: return Attack(startup: 0.17, active: 0.08, recovery: 0.38, damage: 11, reach: 0...96, height: 20...130,
                                      reaction: .stagger, stun: 0.50, knockback: 470, freeze: 0.13, lunge: 190)
        case .boot: return Attack(startup: 0.13, active: 0.08, recovery: 0.24, damage: 8, reach: 0...90, height: 40...130,
                                  reaction: .stagger, stun: 0.50, knockback: 170, freeze: 0.10, lunge: 120, juggle: 540)
        case .liftPunch: return Attack(startup: 0.12, active: 0.09, recovery: 0.34, damage: 11, reach: 0...84, height: 30...165,
                                       reaction: .launch, stun: 0, knockback: 60, freeze: 0.12, lunge: 180, lift: 650, juggle: 600, level: .low)
        case .lowBoot: return Attack(startup: 0.29, active: 0.08, recovery: 0.43, damage: 9, reach: 0...86, height: 0...25,
                                     reaction: .knockdown, stun: 0, knockback: 110, freeze: 0.09, juggle: -400, level: .low)
        case .hammer: return Attack(startup: 0.12, active: 0.13, recovery: 0.18, damage: 11, reach: -10...86, height: -30...110,
                                    reaction: .flinchHigh, stun: 0.45, knockback: 120, freeze: 0.10, juggle: -700)
        case .bellyFlop: return Attack(startup: 0.10, active: 0.30, recovery: 0.10, damage: 10, reach: -20...66, height: -10...70,
                                       reaction: .stagger, stun: 0.42, knockback: 250, freeze: 0.11)
        case .stomp: return Attack(startup: 0.09, active: 0.24, recovery: 0.14, damage: 8, reach: -20...58, height: -20...45,
                                   reaction: .flinchHigh, stun: 0.44, knockback: 90, freeze: 0.09, juggle: -500)
        case .bearHug: return Attack(startup: 0.11, active: 0.06, recovery: 0.42, damage: 16, reach: 0...58, height: 0...100,
                                     reaction: .launch, stun: 0, knockback: 430, freeze: 0.07, lunge: 70, level: .unblockable)
        case .holdPunch: return Attack(startup: 0.10, active: 0.04, recovery: 0.16, damage: 4, reach: 0...58, height: 0...100,
                                       reaction: .flinchHigh, stun: 0, knockback: 0, freeze: 0.07)
        // Barrel fist: slow, but one high attack during the wind-up won't stop it. Ground pound: trips anyone standing nearby.
        // Gas leak: the spray itself is a weak hit, and leaves a cloud behind (see GasCloud).
        case .barrelFist: return Attack(startup: 0.42, active: 0.12, recovery: 0.44, damage: 20, reach: 0...92, height: 35...120,
                                        reaction: .stagger, stun: 0.60, knockback: 640, freeze: 0.17, juggle: 420)
        case .groundPound: return Attack(startup: 0.36, active: 0.08, recovery: 0.42, damage: 10, reach: -130...200, height: 0...14,
                                         reaction: .knockdown, stun: 0, knockback: 80, freeze: 0.10, level: .low)
        case .gasLeak: return Attack(startup: 0.28, active: 0.10, recovery: 0.32, damage: 4, reach: 0...110, height: 20...110,
                                     reaction: .flinchHigh, stun: 0.36, knockback: 90, freeze: 0.05)

        // Snapdragon: the vine reaches further than anyone, but it's slower than Hush up close and lighter than Fume
        case .snap: return Attack(startup: 0.10, active: 0.05, recovery: 0.20, damage: 4, reach: 0...84, height: 45...105,
                                  reaction: .flinchHigh, stun: 0.35, knockback: 110, freeze: 0.06, lunge: 60)
        case .chomp: return Attack(startup: 0.09, active: 0.05, recovery: 0.21, damage: 6, reach: 0...98, height: 40...100,
                                   reaction: .flinchLow, stun: 0.40, knockback: 120, freeze: 0.07, lunge: 130)
        case .thrash: return Attack(startup: 0.14, active: 0.08, recovery: 0.42, damage: 9, reach: 0...134, height: 20...130,
                                    reaction: .stagger, stun: 0.50, knockback: 450, freeze: 0.12, lunge: 150)
        case .thornKick: return Attack(startup: 0.11, active: 0.08, recovery: 0.23, damage: 6, reach: 0...78, height: 45...140,
                                       reaction: .flinchHigh, stun: 0.45, knockback: 140, freeze: 0.09, lunge: 130, juggle: 550)
        case .upBite: return Attack(startup: 0.12, active: 0.08, recovery: 0.36, damage: 8, reach: 0...86, height: 30...160,
                                    reaction: .launch, stun: 0, knockback: 60, freeze: 0.11, lunge: 90, lift: 650, juggle: 600, level: .low)
        case .vineSweep: return Attack(startup: 0.29, active: 0.08, recovery: 0.44, damage: 7, reach: 0...112, height: 0...25,
                                       reaction: .knockdown, stun: 0, knockback: 110, freeze: 0.08, juggle: -400, level: .low)
        case .diveBite: return Attack(startup: 0.11, active: 0.12, recovery: 0.18, damage: 9, reach: -10...96, height: -45...90,
                                      reaction: .flinchHigh, stun: 0.43, knockback: 125, freeze: 0.09, juggle: -700)
        case .pounce: return Attack(startup: 0.08, active: 0.22, recovery: 0.12, damage: 8, reach: 0...66, height: 5...60,
                                    reaction: .stagger, stun: 0.41, knockback: 250, freeze: 0.09)
        case .pinwheel: return Attack(startup: 0.08, active: 0.20, recovery: 0.16, damage: 7, reach: -30...84, height: 0...120,
                                      reaction: .flinchHigh, stun: 0.42, knockback: 90, freeze: 0.08, juggle: 480)
        case .vineGrab: return Attack(startup: 0.10, active: 0.05, recovery: 0.40, damage: 13, reach: 0...66, height: 0...100,
                                      reaction: .launch, stun: 0, knockback: 410, freeze: 0.06, lunge: 40, level: .unblockable)
        case .holdBite: return Attack(startup: 0.08, active: 0.04, recovery: 0.15, damage: 3.5, reach: 0...66, height: 0...100,
                                      reaction: .flinchHigh, stun: 0, knockback: 0, freeze: 0.06)
        // Vine lash: the longest reach in the game, and slow to pull back in. Sky bite: only catches people in the air or standing close.
        // Root trap: thorns burst up at a distance. Anyone right next to Snapdragon is safe from them.
        case .vineLash: return Attack(startup: 0.24, active: 0.08, recovery: 0.50, damage: 11, reach: 10...186, height: 45...100,
                                      reaction: .stagger, stun: 0.50, knockback: 300, freeze: 0.11, juggle: 380)
        case .skyBite: return Attack(startup: 0.09, active: 0.20, recovery: 0.48, damage: 12, reach: -25...74, height: 85...225,
                                     reaction: .launch, stun: 0, knockback: 110, freeze: 0.12, lift: 560, juggle: 420)
        case .rootTrap: return Attack(startup: 0.38, active: 0.10, recovery: 0.36, damage: 10, reach: 112...252, height: 0...24,
                                      reaction: .launch, stun: 0, knockback: -40, freeze: 0.10, lift: 520, juggle: -400, level: .low)
        case .move(let who, let role): return Moveset.data(who, role)
        }
    }

    /// These can be cut short by a special when they hit, which is how specials fit into combos.
    var cancelsIntoSpecial: Bool { [.jab, .cross, .highKick, .straight, .hook, .boot, .snap, .chomp, .thornKick].contains(self) || [.one, .two, .kick].contains(role) }
    /// Thrown from a crouch.
    var isCrouching: Bool { isSweep || [.uppercut, .liftPunch, .upBite].contains(self) || role == .rise }
    var isSweep: Bool { [.sweep, .lowBoot, .vineSweep].contains(self) || role == .sweep }
    var isThrow: Bool { self == .grab || self == .bearHug || self == .vineGrab || role == .grab }
    /// These start from a standstill and do their own moving.
    var isSpecial: Bool { [.flashCut, .risingArc, .barrelFist, .groundPound, .gasLeak, .vineLash, .skyBite, .rootTrap].contains(self) || [.special, .up, .down, .ripTwo, .ripThree].contains(role) }

    /// What a hit can flow into. A miss never can, so missing always leaves an opening.
    func followUp(punch: Bool, kick: Bool, down: Bool) -> AttackKind? {
        switch self {
        case .jab, .cross:
            if kick { return .highKick }
            return !punch ? nil : (down ? .uppercut : (self == .jab ? .cross : .slash))
        case .highKick: return !punch ? nil : (down ? .uppercut : .slash)
        case .uppercut: return kick ? .highKick : (punch ? .slash : nil)
        case .risingKick: return punch ? .airSlash : nil
        case .straight, .hook:
            if kick { return .boot }
            return !punch ? nil : (down ? .liftPunch : (self == .straight ? .hook : .haymaker))
        case .boot: return !punch ? nil : (down ? .liftPunch : .haymaker)
        case .liftPunch: return kick ? .boot : (punch ? .haymaker : nil)
        case .snap, .chomp:
            if kick { return .thornKick }
            return !punch ? nil : (down ? .upBite : (self == .snap ? .chomp : .thrash))
        case .thornKick: return !punch ? nil : (down ? .upBite : .thrash)
        case .upBite: return kick ? .thornKick : (punch ? .thrash : nil)
        case .move(let who, let role):
            func next(_ r: Role) -> AttackKind { .move(who, r) }
            switch role {
            case .one, .two:
                if kick { return next(.kick) }
                return !punch ? nil : next(down ? .rise : (role == .one ? .two : .three))
            case .kick: return !punch ? nil : next(down ? .rise : .three)
            case .rise: return kick ? next(.kick) : (punch ? next(.three) : nil)
            // Muzzle keeps swiping without another press, but only while they land
            case .down: return who == .muzzle ? next(.ripTwo) : nil
            case .ripTwo: return next(.ripThree)
            default: return nil
            }
        default: return nil
        }
    }

    /// A jump can follow straight after these when they land, to chase a launched opponent.
    var canJumpAfterHit: Bool { self == .uppercut || self == .highKick || self == .liftPunch || self == .upBite || role == .rise || role == .kick }

    /// Draws a glowing arc behind the blade.
    var usesSword: Bool { self == .slash || self == .airSlash || self == .risingArc }
}

/// Another name for Level, for places that have a different kind of level.
typealias AttackLevel = Level
