#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// Dust, sparks, glowing copies and floor cracks, and the final picture. Shared by practice and matches.
struct Effects {
    private struct Ghost { var position = Vec2.zero; var facing = 1.0; var shapes: [Shape] = []; var age = 1.0 }
    private struct Dust { var position = Vec2.zero; var velocity = Vec2.zero; var size = 0.0; var age = 1.0 }
    private struct Spark { var position = Vec2.zero; var size = 0.0; var age = 1.0; var blocked = false }
    private var sparks = [Spark](repeating: Spark(), count: 4)
    private var ghosts = [Ghost](repeating: Ghost(), count: 8)
    private var dust = [Dust](repeating: Dust(), count: 18)
    private var quake = (x: 0.0, age: 1.0)
    private var thorns = [(x: 0.0, age: 1.0), (x: 0.0, age: 1.0)]    // each side's Root trap
    private var nextSpark = 0
    private var nextGhost = 0
    private var nextDust = 0
    private var ghostWait = [0.0, 0.0]

    /// Sparks keep moving while a hit freezes the fighters.
    mutating func stepSparks(_ dt: Double) {
        for i in sparks.indices { sparks[i].age = min(1, sparks[i].age + dt / 0.2) }
    }

    mutating func step(_ dt: Double) {
        for i in ghosts.indices { ghosts[i].age = min(1, ghosts[i].age + dt / 0.26) }
        for i in dust.indices where dust[i].age < 1 {
            dust[i].age = min(1, dust[i].age + dt / 0.38)
            dust[i].position = dust[i].position + dust[i].velocity * dt
            dust[i].velocity = dust[i].velocity * 0.965
        }
        quake.age = min(1, quake.age + dt / 0.4)
        for i in 0..<2 { thorns[i].age = thorns[i].age < 0 ? 1 : min(1, thorns[i].age + dt) }
    }

    /// Dust and glowing copies that come from a fighter's own movement.
    mutating func follow(_ body: FighterBody, _ figure: Puppet, _ e: MoveEvents, side: Int, dt: Double) {
        if e.jumped { puff(count: 3, push: 0, at: body.x) }
        if e.landed { puff(count: 4, push: 0, at: body.x) }
        if (e.dashed || e.rolled) && body.grounded { puff(count: 4, push: -body.moveDirection, at: body.x) }
        if e.dashed { ghostWait[side] = 0 }
        if e.pounded {
            quake = (body.x + body.facing * 34, 0)
            for way in [-1.0, 1] { puff(count: 4, push: way, at: quake.x + way * 20) }
        }
        // A scuff of dust as a sweep winds up, so it can be seen coming
        if let (kind, time) = body.attack, kind.isSweep, time <= dt * 1.5 { puff(count: 3, push: -body.facing, at: body.x) }
        if let (kind, time) = body.attack, kind == .rootTrap {
            let a = kind.data
            thorns[side] = (body.x + body.facing * (a.reach.lowerBound + a.reach.upperBound) / 2, time - a.startup - dt)
        }
        ghostWait[side] -= dt
        let cutting = body.attack?.kind == .flashCut && abs(body.vx) > 300
        if (body.dashing || cutting) && ghostWait[side] <= 0 {
            ghost(at: Vec2(body.x, body.y), body.facing, figure)
            ghostWait[side] = 0.032
        } else if body.fading && ghostWait[side] <= 0 {
            // Copies trail out behind while the decoy is up.
            ghost(at: Vec2(body.x - body.facing * (14 + 16 * Double(nextGhost % 3)), body.y), body.facing, figure)
            ghostWait[side] = 0.055
        }
    }

    mutating func ghost(at p: Vec2, _ facing: Double, _ figure: Puppet) {
        ghosts[nextGhost] = Ghost(position: p, facing: facing, shapes: figure.silhouette(), age: 0)
        nextGhost = (nextGhost + 1) % ghosts.count
    }

    mutating func puff(count: Int, push: Double, at x: Double) {
        for i in 0..<count {
            let spread = count == 1 ? 0 : Double(i) / Double(count - 1) * 2 - 1
            dust[nextDust] = Dust(position: Vec2(x + spread * 14, 4),
                                  velocity: Vec2(push == 0 ? spread * 150 : push * (90 + Double(i) * 50), 26 + 16 * Double(i % 2)),
                                  size: 5 + Double(i % 2) * 2, age: 0)
            nextDust = (nextDust + 1) % dust.count
        }
    }

    mutating func spark(at x: Double, low: Double, high: Double, freeze: Double, blocked: Bool) {
        sparks[nextSpark] = Spark(position: Vec2(x, (low + high) / 2), size: blocked ? 24 : 16 + freeze * 260, age: 0, blocked: blocked)
        nextSpark = (nextSpark + 1) % sparks.count
    }

    /// One fighter as drawn this frame. `real` is where they are in the rules; `at` is smoothed between steps.
    struct Shot {
        var figure: Puppet
        var at: Vec2
        var real: Vec2
        var facing: Double
        var shudder = 0.0
        var breathing = false
        var alpha = 1.0
        var status = Status()
    }

    /// The whole picture, back to front. The number of layers never changes.
    func picture(back: Shot, front: Shot, gas: [GasCloud], shots: [Projectile?], slicks: [Slick], grip: (left: Double, x: Double)?, clock: Double) -> [Layer] {
        let disc = [Shape.fill(.circle(.zero, 1), 0x000000)]
        func shadow(_ s: Shot) -> Layer {
            let k = 1 - clamp(s.at.y / 340, 0, 0.6)
            return Layer(position: Vec2(s.at.x, -1), scale: Vec2(s.figure.shadow * k, 5 * k), alpha: 0.38 * k, shapes: disc)
        }
        let breath = 1 + sin(clock * 2) * 0.006
        /// The glowing sword arc and the fighter in front of it.
        func draw(_ s: Shot) -> [Layer] {
            let k = s.figure.scale
            return [Layer(position: s.at, scale: Vec2(s.facing * k, k), alpha: 0.5, shapes: s.figure.swordArc()),
                    Layer(position: Vec2(s.at.x + s.shudder, s.at.y + s.figure.drop),
                          scale: Vec2(s.facing * k, k * (s.breathing && s.figure.who.heavy ? breath : 1)),
                          alpha: s.alpha, shapes: s.figure.shapes(at: s.real, facing: s.facing))]
        }
        var out = [shadow(back), shadow(front),
                   Layer(position: Vec2(quake.x, 0), scale: Vec2(0.35 + 0.65 * min(1, quake.age * 3), 1), alpha: 1 - quake.age, shapes: Self.cracks)]
        for (i, s) in slicks.enumerated() { out.append(s.layer(alternate: i == 1 && back.figure.alternate)) }
        for t in thorns {
            out.append(Layer(position: Vec2(t.x, 0), scale: Vec2(1, 1), alpha: t.age < 0.5 ? 1 : 0, shapes: t.age < 0.5 ? SnapdragonArt.thorns(age: t.age) : Self.noThorns))
        }
        out += draw(back)
        out.append(back.status.layer(back, clock))
        for g in ghosts {
            out.append(Layer(position: g.position, scale: Vec2(g.facing * HushArt.scale, HushArt.scale), alpha: (1 - g.age) * 0.55, shapes: g.shapes))
        }
        out += draw(front)
        out.append(front.status.layer(front, clock))
        for (i, s) in shots.enumerated() { out.append(s?.layer(alternate: i == 1 && back.figure.alternate) ?? Layer(position: .zero, scale: Vec2(1, 1), alpha: 0, shapes: Projectile.nothing)) }
        let puffShape = [Shape.fill(.circle(.zero, 1), 0xD8E8B8)]
        for d in dust {
            let r = d.size * (0.7 + d.age * 0.9)
            out.append(Layer(position: d.position, scale: Vec2(r, r), alpha: (1 - d.age) * 0.7, shapes: puffShape))
        }
        for g in gas { out += g.layers() }
        // The grip bar, above whoever is being held
        let left = grip?.left ?? 0
        out.append(Layer(position: Vec2(grip?.x ?? 0, 168), scale: Vec2(1, 1), alpha: grip == nil ? 0 : 1, shapes: [
            .fill(.box(-36, -6, 72, 12, 6), Ink.black), .fill(.box(-33, -3, max(6, 66 * left), 6, 3), left > 0.4 ? 0xFFD84A : 0xFF4A3D),
        ]))
        for s in sparks {
            let grow = s.size * (0.6 + 0.8 * s.age)
            out.append(Layer(position: s.position, scale: Vec2(grow, grow), alpha: 1 - s.age * s.age, shapes: s.blocked ? Self.blockFlash : Self.star))
        }
        return out
    }

    private static let noThorns = SnapdragonArt.thorns(age: 1)

    /// Whoever is being held struggles harder as the grip runs out.
    static func struggle(_ grip: Double?, _ clock: Double) -> Double { grip.map { sin(clock * 48) * 3 * max(0, 0.75 - $0) } ?? 0 }

    /// Jagged lines racing along the floor both ways from a Ground pound.
    private static let cracks: [Shape] = {
        var path = Path()
        for side in [-1.0, 1] {
            let points = [(12.0, 0.0), (34, -13), (50, 0), (76, -20), (98, 0), (120, -14), (138, 0), (158, -8), (172, 0)]
            path.steps += Path(points.map { Vec2($0.0 * side, $0.1) }).steps
        }
        return [.line(path, Ink.black, 8), .line(path, 0xFFD84A, 4)]
    }()

    /// A ring instead of a burst, so a block never looks like a hit.
    private static let blockFlash: [Shape] = [.fill(.circle(.zero, 1), Ink.laser, alpha: 0.3), .line(.circle(.zero, 1), Ink.white, 0.16),
                                              .fill(.circle(.zero, 0.35), Ink.white)]
    private static let star: [Shape] = {
        func burst(_ size: Double) -> Path {
            var points: [Vec2] = []
            for i in 0..<16 {
                let spike = i % 4 == 0 ? 1.25 : (i % 2 == 0 ? 1.0 : 0.42)
                points.append(Vec2(spike * size, 0).rotated(Double(i) * 22.5 + 8))
            }
            return Path(points, closed: true)
        }
        return [.fill(burst(1.2), Ink.laser, alpha: 0.45), .fill(burst(1), 0xFFF6B0), .fill(burst(0.55), Ink.white)]
    }()
}
