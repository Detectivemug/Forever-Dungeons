#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// What Gas leak leaves behind. It hurts the opponent for as long as they stand in it, and blocking doesn't help.
struct GasCloud {
    static let life = 2.6
    static let halfWidth = 56.0
    static let height = 95.0            // jump over it, or wait it out
    static let damage = 1.5             // every `beat` seconds
    static let beat = 0.3

    private(set) var x = 0.0
    private(set) var age = life
    private var wait = 0.0
    var active: Bool { age < Self.life }

    init() {}
    private var orange = false      // from the second Fume in a mirror match
    init(x: Double, orange: Bool = false) { self.x = x; age = 0; wait = 0.25; self.orange = orange }

    /// Returns true each time it hurts someone standing at this spot.
    mutating func step(_ dt: Double, targetX: Double, targetY: Double, targetHalfWidth: Double) -> Bool {
        guard active else { return false }
        age += dt
        wait -= dt
        guard wait <= 0, age < Self.life - 0.3, abs(targetX - x) < Self.halfWidth + targetHalfWidth * 0.5, targetY < Self.height else { return false }
        wait = Self.beat
        return true
    }

    private static let puffs: [(x: Double, y: Double, size: Double, color: UInt32)] = [
        (-40, 22, 25, 0x4F7A10), (38, 20, 27, 0x4F7A10), (0, 26, 31, 0x5F9014), (-24, 50, 25, 0x6FA51A), (26, 54, 27, 0x6FA51A),
        (-2, 72, 22, 0x86BE22), (-46, 38, 14, 0xB9EE2F), (46, 46, 15, 0xB9EE2F), (8, 44, 16, 0xD5F77A),
    ]
    func layers() -> [Layer] {
        Self.puffs.enumerated().map { i, p in
            let grow = min(1, age / 0.28), fade = clamp((Self.life - age) / 0.5, 0, 1), n = Double(i)
            let r = p.size * (0.35 + 0.65 * grow) * (1 + 0.07 * sin(age * 3.1 + n * 1.7))
            let spot = Vec2(x + p.x * grow + sin(age * 1.7 + n * 2.1) * 6, 14 + p.y * grow * 0.9 + sin(age * 2.3 + n) * 4)
            return Layer(position: spot, scale: Vec2(r, r), alpha: active ? 0.72 * fade : 0, shapes: [.fill(.circle(.zero, 1), orange ? Self.oranges[p.color] ?? p.color : p.color)])
        }
    }
    private static let oranges: [UInt32: UInt32] = [0x4F7A10: 0x8A4310, 0x5F9014: 0xA35214, 0x6FA51A: 0xC2661A, 0x86BE22: 0xE07F22, 0xB9EE2F: 0xFF9A2E, 0xD5F77A: 0xFFC98A]
}
