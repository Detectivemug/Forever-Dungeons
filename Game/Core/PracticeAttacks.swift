/// What the practice partner attacks with: one high, one low, and a throw that beats blocking.
/// Slow and easy to read, so blocking can be learned.
enum PracticeAttack {
    case high, low, grab

    func data(by who: Fighter) -> Attack {
        switch (who, self) {
        case (.fume, .high): return Attack(startup: 0.42, active: 0.08, recovery: 0.42, damage: 9, reach: 0...84, height: 45...110,
                                           reaction: .stagger, stun: 0.42, knockback: 260, freeze: 0.10)
        case (.fume, .low): return Attack(startup: 0.40, active: 0.08, recovery: 0.44, damage: 7, reach: 0...84, height: 0...25,
                                          reaction: .knockdown, stun: 0, knockback: 120, freeze: 0.09, level: .low)
        case (.fume, .grab): return Attack(startup: 0.46, active: 0.08, recovery: 0.50, damage: 12, reach: 0...80, height: 0...80,
                                           reaction: .launch, stun: 0, knockback: 330, freeze: 0.05, level: .unblockable)
        case (.snapdragon, .high): return Attack(startup: 0.40, active: 0.08, recovery: 0.44, damage: 8, reach: 0...132, height: 45...110,
                                                 reaction: .stagger, stun: 0.42, knockback: 250, freeze: 0.10)
        case (.snapdragon, .low): return Attack(startup: 0.38, active: 0.08, recovery: 0.44, damage: 6, reach: 0...110, height: 0...25,
                                                reaction: .knockdown, stun: 0, knockback: 120, freeze: 0.08, level: .low)
        case (.snapdragon, .grab): return Attack(startup: 0.45, active: 0.08, recovery: 0.50, damage: 11, reach: 0...84, height: 0...80,
                                                 reaction: .launch, stun: 0, knockback: 330, freeze: 0.05, level: .unblockable)
        case (.hush, .high): return Attack(startup: 0.38, active: 0.08, recovery: 0.42, damage: 8, reach: 0...100, height: 45...110,
                                           reaction: .stagger, stun: 0.42, knockback: 240, freeze: 0.10)
        case (.hush, .low): return Attack(startup: 0.36, active: 0.08, recovery: 0.44, damage: 6, reach: 0...74, height: 0...25,
                                          reaction: .knockdown, stun: 0, knockback: 120, freeze: 0.08, level: .low)
        case (.hush, .grab): return Attack(startup: 0.44, active: 0.08, recovery: 0.50, damage: 10, reach: 0...66, height: 0...80,
                                           reaction: .launch, stun: 0, knockback: 330, freeze: 0.05, level: .unblockable)
        default:
            // Everyone else: their own reach, with the same easy timing
            let slow = who.heavy ? 0.42 : 0.39, own = who.heavy
            switch self {
            case .high: return Attack(startup: slow, active: 0.08, recovery: 0.43, damage: own ? 9 : 8, reach: 0...AttackKind.move(who, .three).data.reach.upperBound,
                                      height: 45...110, reaction: .stagger, stun: 0.42, knockback: own ? 260 : 240, freeze: 0.10)
            case .low: return Attack(startup: slow - 0.02, active: 0.08, recovery: 0.44, damage: own ? 7 : 6, reach: 0...AttackKind.move(who, .sweep).data.reach.upperBound,
                                     height: 0...25, reaction: .knockdown, stun: 0, knockback: 120, freeze: 0.08, level: .low)
            case .grab: return Attack(startup: slow + 0.05, active: 0.08, recovery: 0.50, damage: own ? 12 : 10, reach: 0...(AttackKind.move(who, .grab).data.reach.upperBound + 20),
                                      height: 0...80, reaction: .launch, stun: 0, knockback: 330, freeze: 0.05, level: .unblockable)
            }
        }
    }
}

/// What the opponent does during practice.
enum PracticeMode: Int, CaseIterable {
    case stands, blocksHigh, blocksLow, attacks

    func title(_ who: Fighter) -> String { "\(who.name): " + ["Stands", "Blocks high", "Blocks low", "Attacks"][rawValue] }
    var next: PracticeMode { PracticeMode(rawValue: (rawValue + 1) % Self.allCases.count)! }
}
