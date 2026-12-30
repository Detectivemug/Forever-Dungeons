/// A tiny drawing language. Core describes the picture and the app draws it.
/// Art is measured from the fighter's feet, with negative y going up.
enum PathStep: Equatable {
    case move(Vec2), line(Vec2), quad(Vec2, Vec2), cubic(Vec2, Vec2, Vec2), close
}

struct Path: Equatable {
    var steps: [PathStep] = []

    init() {}
    init(_ x: Double, _ y: Double) { steps = [.move(Vec2(x, y))] }
    init(_ points: [Vec2], closed: Bool = false) {
        for (i, p) in points.enumerated() { steps.append(i == 0 ? .move(p) : .line(p)) }
        if closed { steps.append(.close) }
    }

    func m(_ x: Double, _ y: Double) -> Path { adding(.move(Vec2(x, y))) }
    func l(_ x: Double, _ y: Double) -> Path { adding(.line(Vec2(x, y))) }
    func q(_ a: Double, _ b: Double, _ x: Double, _ y: Double) -> Path { adding(.quad(Vec2(a, b), Vec2(x, y))) }
    func z() -> Path { adding(.close) }
    private func adding(_ s: PathStep) -> Path { var p = self; p.steps.append(s); return p }

    static func circle(_ c: Vec2, _ r: Double) -> Path {
        let k = r * 0.5523
        var p = Path(c.x + r, c.y)
        p.steps += [
            .cubic(Vec2(c.x + r, c.y + k), Vec2(c.x + k, c.y + r), Vec2(c.x, c.y + r)),
            .cubic(Vec2(c.x - k, c.y + r), Vec2(c.x - r, c.y + k), Vec2(c.x - r, c.y)),
            .cubic(Vec2(c.x - r, c.y - k), Vec2(c.x - k, c.y - r), Vec2(c.x, c.y - r)),
            .cubic(Vec2(c.x + k, c.y - r), Vec2(c.x + r, c.y - k), Vec2(c.x + r, c.y)),
            .close,
        ]
        return p
    }

    static func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) -> Path {
        Path(x + r, y).l(x + w - r, y).q(x + w, y, x + w, y + r).l(x + w, y + h - r).q(x + w, y + h, x + w - r, y + h)
            .l(x + r, y + h).q(x, y + h, x, y + h - r).l(x, y + r).q(x, y, x + r, y).z()
    }

    func placed(at o: Vec2, rotated degrees: Double) -> Path {
        func f(_ p: Vec2) -> Vec2 { p.rotated(degrees) + o }
        var out = Path()
        out.steps = steps.map {
            switch $0 {
            case .move(let p): return .move(f(p))
            case .line(let p): return .line(f(p))
            case .quad(let a, let p): return .quad(f(a), f(p))
            case .cubic(let a, let b, let p): return .cubic(f(a), f(b), f(p))
            case .close: return .close
            }
        }
        return out
    }
}

struct Shape: Equatable {
    var path: Path
    var fill: UInt32?
    var stroke: UInt32?
    var width = 0.0
    var alpha = 1.0

    static func fill(_ p: Path, _ color: UInt32, alpha: Double = 1) -> Shape {
        Shape(path: p, fill: color, stroke: nil, alpha: alpha)
    }
    static func line(_ p: Path, _ color: UInt32, _ width: Double, alpha: Double = 1) -> Shape {
        Shape(path: p, fill: nil, stroke: color, width: width, alpha: alpha)
    }
}

/// A group of shapes with one position. Drawn in order, back to front.
struct Layer {
    var position: Vec2      // arena units, y is height above the floor
    var scale: Vec2         // negative x = mirrored
    var alpha = 1.0
    var shapes: [Shape]
}
