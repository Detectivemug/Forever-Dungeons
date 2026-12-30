#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// Glows, sparks, steam and ice drawn on top of a fighter, so anyone can see what's active and what a special is doing.
struct Status {
    var who = Fighter.hush
    var charge = 0.0, wound = 0.0, shell = 0.0, howling = 0.0, slowed = 0.0
    var foe = Fighter.hush                              // whoever did the slowing: paint or frost
    var attack: (kind: AttackKind, time: Double)?

    init() {}
    init(slowed: Double, by foe: Fighter) { self.slowed = slowed; self.foe = foe }
    init(_ b: FighterBody, foe: Fighter) {
        who = b.who
        charge = b.charge; wound = b.wound; shell = b.shell; howling = b.howling; slowed = b.slowed
        self.foe = foe
        attack = b.attack.map { ($0.kind, $0.time) }
    }

    func layer(_ s: Effects.Shot, _ clock: Double) -> Layer {
        let k = s.figure.scale, shapes = shapes(clock, s.figure.alternate, at: s.real.y)
        return Layer(position: Vec2(s.at.x + s.shudder, s.at.y), scale: Vec2(s.facing * k, k), alpha: shapes.isEmpty ? 0 : s.alpha, shapes: shapes)
    }

    private static func bolt(_ a: Vec2, _ b: Vec2, _ clock: Double, _ seed: Double, _ color: UInt32, _ width: Double) -> [Shape] {
        // Jumps to a new shape 20 times a second
        let beat = (clock * 20).rounded(.down) + seed * 7, side = Vec2(a.y - b.y, b.x - a.x) * (1 / max((b - a).length, 1))
        let points = (0...5).map { (i: Int) -> Vec2 in
            let off = i == 0 || i == 5 ? 0 : sin(beat * 12.9 + Double(i) * 78.2) * 8
            return lerp(a, b, Double(i) / 5) + side * off
        }
        return [.line(Path(points), color, width * 2.4, alpha: 0.35), .line(Path(points), color, width), .line(Path(points), Ink.white, width * 0.4)]
    }
    private static func cloud(_ at: Vec2, _ size: Vec2, _ t: Double, _ color: UInt32, _ alpha: Double) -> [Shape] {
        (0..<7).map { (i: Int) -> Shape in
            let n = Double(i), a = n * 0.9 + t * 3
            let wide = size.x * (0.35 + 0.05 * n), tall = size.y * 0.6, r = size.y * (0.5 + 0.08 * abs(n - 3))
            let spot = Vec2(at.x + cos(a) * wide, at.y + sin(a * 1.3) * tall)
            return Shape.fill(.circle(spot, r), color, alpha: alpha)
        }
    }

    private func shapes(_ clock: Double, _ alternate: Bool, at height: Double) -> [Shape] {
        var out: [Shape] = []
        if who == .ohm && charge > 0.25 {
            let c = alternate ? OhmColors.magenta.spark : OhmColors.yellow.spark
            for i in 0..<(charge >= 1 ? 4 : (charge > 0.6 ? 2 : 1)) {
                let n = Double(i), a = Vec2(-16 + n * 11, -20 - n * 17)
                out += Self.bolt(a, a + Vec2(18 - n * 9, -26), clock, n, c, 2.2)
            }
        }
        if let (kind, time) = attack { out += special(kind, time, clock, alternate) }
        if howling > 0 {
            let c = alternate ? MuzzleColors.green.spikes : MuzzleColors.orange.spikes
            for i in 0..<5 {
                let n = Double(i), rise = (clock * 1.6 + n * 0.37).truncatingRemainder(dividingBy: 1)
                out.append(.line(Path(-26 + n * 12, -30 - 40 * rise).l(-26 + n * 12, -44 - 40 * rise), c, 4, alpha: (1 - rise) * 0.8))
            }
        }
        if shell > 0 {
            let c = alternate ? CryoColors.violet : CryoColors.blue, fade = min(1, shell * 2)
            out += [.fill(Path(-24, 4).l(-34, -30).l(-28, -80).l(-8, -112).l(18, -110).l(32, -78).l(36, -34).l(26, 4).z(), c.ice, alpha: 0.32 * fade),
                    .line(Path(-24, 4).l(-34, -30).l(-28, -80).l(-8, -112).l(18, -110).l(32, -78).l(36, -34).l(26, 4).z(), c.light, 3, alpha: 0.9 * fade),
                    .line(Path(-28, -80).l(-6, -62).l(32, -78).m(-6, -62).l(-10, -22).l(-34, -30).m(-10, -22).l(26, 4), c.light, 1.6, alpha: 0.7 * fade)]
        }
        if slowed > 0 {
            let c: UInt32 = foe == .drip ? DripColors.purple.paint : CryoColors.blue.ice, fade = min(1, slowed * 2)
            for (x, r) in [(-24.0, 9.0), (-8, 12), (10, 11), (25, 8)] {
                out.append(foe == .drip ? .fill(.circle(Vec2(x, 1 + height * 0), r * 0.7), c, alpha: fade)
                    : .fill(Path(x - 7, 4).l(x - 2, -r * 1.8).l(x + 3, -r * 1.2).l(x + 7, 4).z(), c, alpha: fade * 0.95))
            }
        }
        return out
    }

    private func special(_ kind: AttackKind, _ time: Double, _ clock: Double, _ alternate: Bool) -> [Shape] {
        let a = kind.data, on = time >= a.startup - 0.02 && time < a.startup + a.active + 0.1
        let spark = alternate ? OhmColors.magenta.spark : OhmColors.yellow.spark
        switch kind {
        case .liveWire where on:
            let fist = Vec2(24, -96)
            return Self.bolt(fist, Vec2(52, -150), clock, 1, spark, 4) + Self.bolt(fist, Vec2(66, -118), clock, 2, spark, 4) + Self.bolt(fist, Vec2(14, -158), clock, 3, spark, 3)
                + [.fill(.circle(fist, 11), spark, alpha: 0.45), .fill(.circle(fist, 5), Ink.white)]
        case .overload:
            if on { return [.fill(.circle(Vec2(56, -60), 24), spark, alpha: 0.4), .fill(.circle(Vec2(56, -60), 13), Ink.white, alpha: 0.85)]
                + Self.bolt(Vec2(50, -60), Vec2(74, -92), clock, 1, spark, 3) + Self.bolt(Vec2(50, -60), Vec2(76, -34), clock, 2, spark, 3) }
            return time < a.startup ? Self.bolt(Vec2(-20, -84), Vec2(6, -110), clock, 1, spark, 3) + Self.bolt(Vec2(-20, -84), Vec2(-44, -66), clock, 2, spark, 3) : []
        case .pressureUp where wound > 0 && time < a.startup:
            // The arm heats up the longer it's held
            return [.fill(.circle(Vec2(8, -26), 14 + 14 * wound), 0xFF5A1F, alpha: 0.25 + 0.35 * wound)]
                + Self.cloud(Vec2(-10, -76), Vec2(26, 8), clock * 2, Ink.white, 0.25 + 0.4 * wound)
        case .fullStroke where on: return Self.cloud(Vec2(58, -84), Vec2(20, 6), clock, Ink.white, 0.7)
        case .aerosol where on:
            return Self.cloud(Vec2(66, -86), Vec2(30, 13), clock * 2, alternate ? DripColors.teal.paint : DripColors.purple.paint, 0.5)
                + Self.cloud(Vec2(60, -86), Vec2(16, 7), clock * 3, 0xFFE04A, 0.55)
        case .boilOver where on: return Self.cloud(Vec2(0, -42), Vec2(74, 30), clock * 2, Ink.white, 0.5) + Self.cloud(Vec2(0, -36), Vec2(44, 16), clock * 3, alternate ? 0xA9F0FF : 0xFFB35C, 0.5)
        case .pilotLight where on:
            let hot = alternate ? FlashpointColors.blue : .orange, wave = sin(clock * 40) * 4
            return [.fill(Path(20, -14).q(44 + wave, -44, 36, -104).q(28, -134, 24 - wave, -146).q(8, -116, 14, -92).q(4, -50, 20, -14).z(), hot.hot, alpha: 0.85),
                    .fill(Path(24, -44).q(36 - wave, -70, 30, -104).q(26, -120, 24, -126).q(14, -96, 24, -44).z(), hot.glow)]
        case .howl where on:
            return (0..<3).map { i in let r = 16 + Double(i) * 14 + time * 20; return .line(Path(30 + r * 0.3, -96 - r).q(36 + r, -90 - r * 0.6, 34 + r, -84), alternate ? 0x38D66B : 0xFF5722, 4, alpha: 0.8) }
        default: break
        }
        if case .move(.muzzle, let role) = kind, on, [.down, .ripTwo, .ripThree].contains(role) {
            let lift = role == .down ? 0.0 : (role == .ripTwo ? -10 : -24)
            return (0..<3).map { i in let x = 42 + Double(i) * 10; return .line(Path(x, -72 + lift).q(x + 20, -54 + lift, x + 10, -22 + lift), alternate ? 0x38D66B : 0xFF5722, 4) }
        }
        return []
    }
}
