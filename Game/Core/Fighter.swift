#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// Everything that makes one fighter different from another, apart from how they look.
enum Fighter: Int, CaseIterable, Hashable {
    case hush, fume, snapdragon, ohm, piston, drip, flashpoint, cryo, muzzle

    /// Everything about a fighter that is just a number or a name.
    private struct Card {
        var name: String
        var color: UInt32
        var alternateColor: UInt32
        var stats: [Int]                    // speed, power, reach, out of five
        var specials: [String]              // alone, up, down
        var halfWidth, stand, crouch, roll: Double      // how big a target they are
        var room: Double                    // half the space they take up next to someone
        var arm: Double                     // how far out they hold someone
        var chest: Double                   // how much further away they have to be held
        var heavy = false                   // built like Fume: harder to push
    }
    private static let cards: [Card] = [
        Card(name: "Hush", color: 0x4FDCFF, alternateColor: 0xFF5FC4, stats: [5, 2, 3], specials: ["Flash cut", "Rising arc", "Afterimage"],
             halfWidth: 16, stand: 108, crouch: 74, roll: 42, room: 24, arm: 44, chest: 0),
        Card(name: "Fume", color: 0xB9EE2F, alternateColor: 0xFF9A2E, stats: [2, 5, 2], specials: ["Barrel fist", "Gas leak", "Ground pound"],
             halfWidth: 34, stand: 118, crouch: 92, roll: 44, room: 39, arm: 58, chest: 10, heavy: true),
        Card(name: "Snapdragon", color: 0xFF8FC0, alternateColor: 0xB48CFF, stats: [3, 3, 5], specials: ["Vine lash", "Sky bite", "Root trap"],
             halfWidth: 18, stand: 110, crouch: 76, roll: 42, room: 26, arm: 62, chest: 0),
        Card(name: "Ohm", color: 0xFFE93B, alternateColor: 0xFF7AF2, stats: [3, 4, 3], specials: ["Overload", "Live wire", "Grounded"],
             halfWidth: 18, stand: 110, crouch: 76, roll: 42, room: 25, arm: 46, chest: 0),
        Card(name: "Piston", color: 0xFF9A5C, alternateColor: 0x6FB6FF, stats: [2, 5, 3], specials: ["Full stroke", "Pressure up", "Jackhammer"],
             halfWidth: 30, stand: 118, crouch: 92, roll: 44, room: 36, arm: 60, chest: 8, heavy: true),
        Card(name: "Drip", color: 0xFF8CC4, alternateColor: 0x5AD8FF, stats: [3, 2, 5], specials: ["Aerosol", "Tag", "Fresh coat"],
             halfWidth: 18, stand: 110, crouch: 76, roll: 42, room: 26, arm: 48, chest: 0),
        Card(name: "Flashpoint", color: 0xFFB35C, alternateColor: 0x5CD6FF, stats: [3, 3, 4], specials: ["Bad mix", "Pilot light", "Boil over"],
             halfWidth: 18, stand: 112, crouch: 78, roll: 42, room: 25, arm: 46, chest: 0),
        Card(name: "Cryo", color: 0x9FE8FF, alternateColor: 0xC79BFF, stats: [2, 4, 4], specials: ["Frostbite", "Cold shell", "Deep freeze"],
             halfWidth: 31, stand: 120, crouch: 92, roll: 44, room: 37, arm: 58, chest: 8, heavy: true),
        Card(name: "Muzzle", color: 0xFF9B75, alternateColor: 0x8DF08A, stats: [4, 4, 2], specials: ["Pounce", "Howl", "Rip and tear"],
             halfWidth: 22, stand: 100, crouch: 72, roll: 42, room: 28, arm: 46, chest: 2),
    ]
    private var card: Card { Self.cards[rawValue] }

    var name: String { card.name }
    var color: UInt32 { card.color }
    /// Used by the second fighter when both players pick the same one.
    var alternateColor: UInt32 { card.alternateColor }
    /// For the selection screen.
    var stats: [(name: String, value: Int)] { Array(zip(["Speed", "Power", "Reach"], card.stats)).map { (name: $0.0, value: $0.1) } }
    var specials: [(input: String, name: String)] { Array(zip(["Special", "Up", "Down"], card.specials)).map { (input: $0.0, name: $0.1) } }

    var tuning: MovementTuning {
        switch self {
        case .hush: return .hush
        case .fume: return .fume
        case .snapdragon: return .snapdragon
        case .ohm: return .ohm
        case .piston: return .piston
        case .drip: return .drip
        case .flashpoint: return .flashpoint
        case .cryo: return .cryo
        case .muzzle: return .muzzle
        }
    }

    var heavy: Bool { card.heavy }
    var hurtHalfWidth: Double { card.halfWidth }
    var standHeight: Double { card.stand }
    var crouchHeight: Double { card.crouch }
    var rollHeight: Double { card.roll }
    var standingRoom: Double { card.room }

    /// Where a grabbed fighter is, seen from the one holding them. `lift` goes from 0 to 1 during a throw.
    static func holdOffset(_ grabber: Fighter, _ victim: Fighter, facing: Double, lift: Double, back: Bool) -> Vec2 {
        let turn = back ? lift * .pi : 0        // over the shoulder
        return Vec2(facing * cos(turn) * holdDistance(grabber, victim), 4 + (back ? sin(turn) * 85 + lift * 31 : lift * 48))
    }

    /// How far apart two fighters stand during a grab.
    static func holdDistance(_ grabber: Fighter, _ victim: Fighter) -> Double {
        grabber.card.arm + victim.card.chest
    }

    // Which attack each button gives
    func groundAttack(punch: Bool, down: Bool) -> AttackKind {
        switch self {
        case .hush: return down ? (punch ? .uppercut : .sweep) : (punch ? .jab : .highKick)
        case .fume: return down ? (punch ? .liftPunch : .lowBoot) : (punch ? .straight : .boot)
        case .snapdragon: return down ? (punch ? .upBite : .vineSweep) : (punch ? .snap : .thornKick)
        default: return .move(self, down ? (punch ? .rise : .sweep) : (punch ? .one : .kick))
        }
    }
    /// `way` is positive for a jump toward the opponent, negative for one away.
    func airAttack(punch: Bool, way: Double) -> AttackKind {
        switch self {
        case .hush: return punch ? .airSlash : (way > 0 ? .flyingKick : (way < 0 ? .flipKick : .risingKick))
        case .fume: return punch ? .hammer : (way > 0 ? .bellyFlop : .stomp)
        case .snapdragon: return punch ? .diveBite : (way > 0 ? .pounce : .pinwheel)
        default: return .move(self, punch ? .air : (way > 0 ? .airForward : .airKick))
        }
    }
    var grab: AttackKind { rawValue < 3 ? [.grab, .bearHug, .vineGrab][rawValue] : .move(self, .grab) }
    /// Punch while holding on to someone.
    var holdJab: AttackKind { rawValue < 3 ? [.holdJab, .holdPunch, .holdBite][rawValue] : .move(self, .hold) }
    /// nil means Hush's Afterimage, which isn't an attack.
    func special(up: Bool, down: Bool) -> AttackKind? {
        switch self {
        case .hush: return down ? nil : (up ? .risingArc : .flashCut)
        case .fume: return down ? .groundPound : (up ? .gasLeak : .barrelFist)
        case .snapdragon: return down ? .rootTrap : (up ? .skyBite : .vineLash)
        default: return .move(self, down ? .down : (up ? .up : .special))
        }
    }
}
