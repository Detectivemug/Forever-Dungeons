// The Core folder has no Apple frameworks in it, so it can be tested anywhere.
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

struct Vec2: Equatable {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }

    static let zero = Vec2(0, 0)
    static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x + b.x, a.y + b.y) }
    static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(a.x - b.x, a.y - b.y) }
    static func * (a: Vec2, k: Double) -> Vec2 { Vec2(a.x * k, a.y * k) }
    var length: Double { (x * x + y * y).squareRoot() }

    func rotated(_ degrees: Double) -> Vec2 {
        let r = degrees * .pi / 180
        return Vec2(x * cos(r) - y * sin(r), x * sin(r) + y * cos(r))
    }
}

func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
func lerp(_ a: Vec2, _ b: Vec2, _ t: Double) -> Vec2 { Vec2(lerp(a.x, b.x, t), lerp(a.y, b.y, t)) }
func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { min(max(v, lo), hi) }
func approach(_ v: Double, _ target: Double, _ step: Double) -> Double {
    v < target ? min(v + step, target) : max(v - step, target)
}

/// How far to blend this frame so easing looks the same at 60 and 120 fps.
func smoothing(_ rate: Double, _ dt: Double) -> Double { 1 - exp(-rate * dt) }

/// Finds the elbow or knee between two points for a two-part limb.
func joint(from root: Vec2, to end: Vec2, _ upper: Double, _ lower: Double, forward: Bool) -> (joint: Vec2, end: Vec2) {
    let delta = end - root
    let distance = clamp(delta.length, 1, upper + lower - 0.01)
    let dir = delta * (1 / max(delta.length, 0.001))
    let along = (upper * upper - lower * lower + distance * distance) / (2 * distance)
    let out = max(0, upper * upper - along * along).squareRoot()
    var side = Vec2(dir.y, -dir.x)                       // knees bend forward
    if !forward && side.y < 0 { side = side * -1 }       // elbows hang down
    return (root + dir * along + side * out, root + dir * distance)
}
