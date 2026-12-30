#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(WASILibc)
import WASILibc
#endif

/// What the player's thumbs are doing right now.
struct Controls {
    var stick = Vec2.zero   // -1...1 on each axis, up is positive
    var jump = false
    var dash = false
    var punch = false
    var kick = false
    var block = false
    var special = false
    var grab = false
}

/// What the fighter should do about it on this step.
struct MoveInput {
    var move = 0.0              // -1, 0 or 1
    var down = false
    var up = false
    var stickCentered = true
    var jumpPressed = false
    var dashPressed = false
    var punchPressed = false
    var kickPressed = false
    var block = false           // held, not tapped
    var specialPressed = false
    var specialHeld = false
    var grabPressed = false
    var rollPressed = false     // rolls toward `move`
}

/// An eight-way stick. Directions count up in 45 degree steps from right (0), through up (2) and left (4), to down (6).
struct EightWayStick {
    private(set) var direction: Int?

    mutating func update(_ stick: Vec2) {
        // Separate on and off distances stop flicker when the thumb rests near the edge of the dead zone.
        guard stick.length > (direction == nil ? 0.35 : 0.25) else { direction = nil; return }
        let angle = atan2(stick.y, stick.x) * 180 / .pi
        if let d = direction {
            // Stay on the current direction until the thumb is clearly in the next one.
            var off = abs(angle - Double(d) * 45).truncatingRemainder(dividingBy: 360)
            if off > 180 { off = 360 - off }
            if off < 22.5 + 5 { return }
        }
        direction = (Int((angle / 45).rounded()) + 8) % 8
    }

    var x: Double { direction.map { [1, 1, 0, -1, -1, -1, 0, 1][$0] } ?? 0 }
    var y: Double { direction.map { [0, 1, 1, 1, 0, -1, -1, -1][$0] } ?? 0 }
}

/// Turns raw touches into clean moves: jump on up, roll on a down diagonal, dash on double flick.
struct InputMapper {
    static let doubleFlickWindow = 0.26
    /// A thumb sweeping from right to down passes through down-right. It has to stay this long to mean a roll.
    static let rollHold = 0.04

    private(set) var stick = EightWayStick()
    private var jumpWas = false
    private var dashWas = false
    private var punchWas = false
    private var kickWas = false
    private var specialWas = false
    private var grabWas = false
    private var flickSide = 0.0
    private var lastFlickSide = 0.0
    private var sinceFlick = 10.0
    private var diagonalSide = 0.0
    private var diagonalTime = 0.0

    mutating func step(_ c: Controls, dt: Double) -> MoveInput {
        stick.update(c.stick)
        var out = MoveInput()
        out.move = stick.x
        out.down = stick.y < 0
        out.up = stick.y > 0
        out.stickCentered = stick.direction == nil

        let jump = c.jump || stick.y > 0
        out.jumpPressed = jump && !jumpWas
        jumpWas = jump

        let diagonal = stick.y < 0 ? stick.x : 0
        if diagonal != diagonalSide { diagonalSide = diagonal; diagonalTime = 0 }
        if diagonal != 0 {
            let before = diagonalTime
            diagonalTime += dt
            out.rollPressed = before < Self.rollHold && diagonalTime >= Self.rollHold
        }

        sinceFlick += dt
        var flickDash = false
        let side = stick.y == 0 ? stick.x : 0
        if side != flickSide {
            if side != 0 {
                flickDash = side == lastFlickSide && sinceFlick < Self.doubleFlickWindow
                lastFlickSide = flickDash ? 0 : side
                sinceFlick = 0
            }
            flickSide = side
        }
        if stick.y != 0 { lastFlickSide = 0 }   // right, down-right, right is not a double flick
        out.dashPressed = (c.dash && !dashWas) || flickDash
        dashWas = c.dash
        out.punchPressed = c.punch && !punchWas
        punchWas = c.punch
        out.kickPressed = c.kick && !kickWas
        kickWas = c.kick
        out.block = c.block
        out.specialPressed = c.special && !specialWas
        specialWas = c.special
        out.specialHeld = c.special
        out.grabPressed = c.grab && !grabWas
        grabWas = c.grab
        return out
    }
}
