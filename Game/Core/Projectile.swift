#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// Something thrown or sent along the floor. Each fighter can have one out at a time, and it hits once.
struct Projectile {
    enum Style { case shock, ice, paint, flask }

    let kind: AttackKind
    let attack: Attack
    let style: Style
    let facing: Double
    private(set) var spot: Vec2
    private(set) var age = 0.0
    private(set) var burst: Double?     // seconds since it hit something or ran out; nil while it's moving
    private var speed: Vec2
    private var travelled = 0.0
    private var spent = false           // has already hit someone

    /// How long it takes to get this far, for anyone deciding how long to block.
    static func flight(_ style: Style, over distance: Double) -> Double { max(0, distance) / pace(style).x }
    private static func pace(_ s: Style) -> Vec2 {
        switch s {
        case .shock: return Vec2(470, 0)
        case .ice: return Vec2(370, 0)
        case .paint: return Vec2(520, 0)
        case .flask: return Vec2(330, 300)
        }
    }

    init(_ kind: AttackKind, _ attack: Attack, from x: Double, _ y: Double, facing: Double) {
        self.kind = kind
        self.attack = attack
        self.facing = facing
        style = kind.projectile ?? .paint
        let p = Self.pace(style)
        speed = Vec2(p.x * facing, p.y)
        let start = [Style.shock: Vec2(34, 0), .ice: Vec2(56, 0), .paint: Vec2(40, 86), .flask: Vec2(42, 92)][style]!
        spot = Vec2(x + start.x * facing, y * (style == .paint || style == .flask ? 1 : 0) + start.y)
    }

    var active: Bool { burst.map { $0 < 0.3 } ?? true }

    mutating func step(_ dt: Double, _ stage: Stage) {
        age += dt
        if let b = burst { burst = b + dt; return }
        if style == .flask { speed.y -= 1300 * dt }
        spot = spot + speed * dt
        travelled += abs(speed.x) * dt
        if spot.y <= 0 && style == .flask { spot.y = 0; burst = 0 }
        if spot.x < stage.left + 4 || spot.x > stage.right - 4 { burst = 0 }
        if travelled > [Style.shock: 215.0, .ice: 250, .paint: 420, .flask: 900][style]! { burst = 0 }
    }

    /// Whether it reaches a fighter standing here. A flask still catches people for a moment after it breaks.
    func touches(x: Double, y: Double, halfWidth: Double, height: Double) -> Bool {
        guard !spent else { return false }
        let near = abs(x - spot.x) - halfWidth
        if let b = burst { return style == .flask && b < 0.08 && near < 40 && y < 60 }
        switch style {
        case .shock: return near < 12 && y < 24
        case .ice: return near < 16 && y < 26
        case .paint: return near < 8 && y + height > spot.y - 9 && y < spot.y + 9
        case .flask: return near < 8 && y + height > spot.y - 10 && y < spot.y + 10
        }
    }
    mutating func hit() { spent = true; if burst == nil { burst = 0 } }

    static let nothing = [Shape.fill(Path(), 0)]

    func layer(alternate: Bool) -> Layer {
        guard active else { return Layer(position: spot, scale: Vec2(1, 1), alpha: 0, shapes: Self.nothing) }
        return Layer(position: spot, scale: Vec2(facing, 1), alpha: burst.map { 1 - $0 / 0.3 } ?? 1, shapes: shapes(alternate))
    }

    private func shapes(_ alternate: Bool) -> [Shape] {
        switch style {
        case .shock:
            let c: UInt32 = alternate ? 0xFF7AF2 : 0xFFE93B
            var s: [Shape] = [.fill(.circle(Vec2(0, -8), 15), c, alpha: 0.35)]
            for i in 0..<3 {
                let n = Double(i), wobble = sin(age * 70 + n * 2) * 6
                let p = Path(-34 + n * 9, 0).l(-22 + n * 9, -12 - wobble).l(-14 + n * 9, -4).l(-2 + n * 7, -20 + wobble).l(8 + n * 4, -4).l(16, -12 - wobble)
                s += [.line(p, c, 5, alpha: 0.6), .line(p, Ink.white, 1.8)]
            }
            return s
        case .ice:
            let light: UInt32 = alternate ? 0xE9D2FF : 0xE6FBFF, main: UInt32 = alternate ? 0xC08BFF : 0x8FE3FF, dark: UInt32 = alternate ? 0x8A4DE0 : 0x4DBBE6
            var s: [Shape] = []
            // Spikes rise behind the front edge and sink again
            for i in 0..<6 {
                let n = Double(i), back = n * 17, up = clamp((travelled + 30 - back) / 20, 0, 1) * (1 - n * 0.14), h = (44 - 5 * abs(n - 1)) * up
                guard h > 3 else { continue }
                let lean = Path(-8, 3).l(-3, -h * 0.7).l(3, -h).l(7, -h * 0.6).l(10, 3).z().placed(at: Vec2(6 - back, 0), rotated: 14)
                s += [.fill(lean, i % 2 == 0 ? main : light), .fill(Path(2, 3).l(3, -h).l(7, -h * 0.6).l(10, 3).z().placed(at: Vec2(6 - back, 0), rotated: 14), dark)]
            }
            return s
        case .paint:
            let c: UInt32 = alternate ? 0x23D5FF : 0xFF2F92
            if let b = burst {
                return (0..<7).map { i in .fill(.circle(Vec2(12 + 90 * b, 0).rotated(Double(i) * 51), 6 - 12 * b), c) }
            }
            return [.fill(Path(12, 0).q(10, -10, -2, -8).q(-16, -5, -30, 0).q(-16, 5, -2, 8).q(10, 10, 12, 0).z(), c), .fill(.circle(Vec2(-36, 2), 3), c),
                    .fill(.circle(Vec2(4, -3), 2.4), Ink.white, alpha: 0.7)]
        case .flask:
            let hot: UInt32 = alternate ? 0x3FD0FF : 0xFF5A1F, glow: UInt32 = alternate ? 0xD6F6FF : 0xFFE04A
            if let b = burst {
                let r = 26 + 90 * b
                var star = Path()
                for i in 0..<16 { let p = Vec2(i % 2 == 0 ? r * 1.25 : r * 0.7, 0).rotated(Double(i) * 22.5) + Vec2(0, -14); star.steps.append(i == 0 ? .move(p) : .line(p)) }
                return [.fill(star.z(), hot), .fill(.circle(Vec2(0, -14), r * 0.6), glow), .fill(.circle(Vec2(0, -14), r * 0.3), Ink.white)]
            }
            return FlashpointArt.flask(liquid: alternate ? 0x3FD0FF : 0xA8FF3A).map { var s = $0; s.path = s.path.placed(at: .zero, rotated: age * 620); return s }
        }
    }
}

/// Fresh coat: wet paint on the floor. The opponent slides around in it and it stings a little. Its owner doesn't mind it.
struct Slick {
    static let life = 4.0, halfWidth = 68.0, damage = 0.6, beat = 0.5
    private(set) var x = 0.0
    private(set) var age = life
    private var wait = 0.0
    var active: Bool { age < Self.life }
    init() {}
    init(x: Double) { self.x = x; age = 0; wait = 0.3 }

    func under(x: Double, y: Double) -> Bool { active && y < 4 && abs(x - self.x) < Self.halfWidth + 6 }
    /// Returns true each time it stings someone standing in it.
    mutating func step(_ dt: Double, x: Double, y: Double) -> Bool {
        guard active else { return false }
        age += dt
        wait -= dt
        guard wait <= 0, under(x: x, y: y) else { return false }
        wait = Self.beat
        return true
    }

    func layer(alternate: Bool) -> Layer {
        let grow = min(1, age / 0.2), fade = clamp((Self.life - age) / 0.5, 0, 1)
        return Layer(position: Vec2(x, 0), scale: Vec2(grow, 1), alpha: active ? fade : 0, shapes: alternate ? Self.blue : Self.pink)
    }
    private static func art(_ c: UInt32, _ light: UInt32) -> [Shape] {
        [.fill(Path(-66, 1).q(-50, -5, -20, -3).q(20, -6, 52, -3).q(72, -1, 66, 5).q(54, 11, 34, 8).q(22, 15, 6, 9).q(-14, 13, -30, 8).q(-60, 10, -66, 1).z(), c),
         .fill(Path(-40, 1).q(-18, -3, 6, 0).q(-16, 4, -40, 1).z(), light), .fill(Path(24, 2).q(36, -1, 48, 2).q(36, 5, 24, 2).z(), light)]
    }
    private static let pink = art(0xFF2F92, 0xFF9ACB), blue = art(0x23A5FF, 0xA6E2FF)
}
