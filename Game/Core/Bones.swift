#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// Limbs worked out from a pose, and the small drawing helpers the newer fighters share.
struct Bones {
    let backArm, frontArm, backLeg, frontLeg: [Vec2]        // root, joint, end

    init(_ p: HushPose, arm: Double = 15.5, leg: Double = 24) {
        func bend(_ root: Vec2, _ end: Vec2, _ size: Double, _ knee: Bool) -> [Vec2] {
            let j = joint(from: root, to: end, size, size, forward: knee)
            return [root, j.joint, j.end]
        }
        backArm = bend(p.neck, p.backHand, arm, false)
        frontArm = bend(p.neck, p.frontHand, arm, false)
        backLeg = bend(p.pelvis, p.backFoot, leg, true)
        frontLeg = bend(p.pelvis, p.frontFoot, leg, true)
    }

    static func join(_ lines: [Vec2]...) -> Path {
        var path = Path()
        for l in lines { path.steps += Path(l).steps }
        return path
    }
    static func angle(_ a: Vec2, _ b: Vec2) -> Double { atan2(b.y - a.y, b.x - a.x) * 180 / .pi }
    /// Part of the second half of a limb, for cuffs and boots.
    static func part(_ limb: [Vec2], _ a: Double, _ b: Double) -> Path { Path([lerp(limb[1], limb[2], a), lerp(limb[1], limb[2], b)]) }

    /// How far a head tips. It mostly stays level while standing, but follows the body when falling or rolling.
    static func headTurn(_ p: HushPose) -> Double {
        var lean = angle(p.neck, p.head) + 90 - 17
        while lean > 180 { lean -= 360 }
        while lean < -180 { lean += 360 }
        return lean * lerp(0.35, 1, clamp((abs(lean) - 45) / 45, 0, 1))
    }
    /// Where a head bigger than Hush's goes, so it rests on the floor instead of in it.
    static func headSpot(_ p: HushPose, _ radius: Double) -> Vec2 { Vec2(p.head.x, min(p.head.y, 1 - radius)) }
    /// Clothes are drawn from the neck down, as if standing straight.
    static func onBody(_ p: HushPose, _ path: Path) -> Path { path.placed(at: p.neck, rotated: angle(p.neck, p.pelvis) - 90) }
    static func shoe(_ leg: [Vec2]) -> Path {
        // Flat on the ground while standing, in line with the shin once the foot is off it
        let end = leg[2], turn = end.y > -4 ? 0 : clamp(angle(leg[1], end) - 90, -100, 60)
        return Path.box(-5, -6, 16, 8, 3).placed(at: end, rotated: turn)
    }
}
