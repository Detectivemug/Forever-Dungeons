struct FlashpointColors {
    var hot, glow, liquid: UInt32
    static let orange = FlashpointColors(hot: 0xFF5A1F, glow: 0xFFE04A, liquid: 0xFF8A1F)
    static let blue = FlashpointColors(hot: 0x2F7BFF, glow: 0xA9F0FF, liquid: 0x3FD0FF)
}

/// A lab accident with a boiling flask for a head. Uses Hush's skeleton; `blade` is how high the flame burns.
enum FlashpointArt {
    static func flask(liquid: UInt32) -> [Shape] {
        [.fill(Path(-4, -13).l(4, -13).l(4, -6).l(12, 8).q(13, 13, 8, 13).l(-8, 13).q(-13, 13, -12, 8).l(-4, -6).z(), 0xD8F4FF),
         .fill(Path(-7.5, 3).l(7.5, 3).l(11, 9).q(11, 12, 8, 12).l(-8, 12).q(-11, 12, -11, 9).z(), liquid),
         .fill(.box(-5.5, -15, 11, 4, 1), Ink.leather), .fill(.circle(Vec2(-1, 6), 1.6), Ink.white)]
    }

    static func draw(_ p: HushPose, _ c: FlashpointColors) -> [Shape] {
        let k = Ink.black, coat: UInt32 = 0xF3F6FA, b = Bones(p), h = Bones.headSpot(p, 14.5), turn = Bones.headTurn(p)
        func face(_ x: Path) -> Path { x.placed(at: h, rotated: turn) }
        func body(_ x: Path) -> Path { Bones.onBody(p, x) }
        let lick = max(0.5, p.blade)       // the flame
        func y(_ v: Double) -> Double { -20 - (v - 20) * lick }
        var out: [Shape] = [
            .line(Path(b.backArm), 0xCFD7E2, 7.5), .fill(.circle(b.backArm[2], 4.8), k),
            .line(Bones.join(b.backLeg, b.frontLeg), k, 5.8), .line(Path([p.neck, p.pelvis]), k, 8),
            // Lab coat, with tails that hang behind
            .fill(body(Path(-9, -1).l(9, -1).l(10, 32).l(12, 48).l(3, 42).l(-7, 50).l(-17, 45).q(-10, 28, -9, -1).z()), coat),
            .line(body(Path(1, 0).l(4, 39)), 0xAAB5C4, 2), .fill(body(Path(-3, -1).l(5, -1).l(1, 9).z()), k), .fill(body(.box(-5, 24, 6, 7, 1)), c.hot),
            .fill(Bones.shoe(b.backLeg), c.hot), .fill(Bones.shoe(b.frontLeg), c.hot),
            .fill(face(Path(-6, -20).q(-14, y(32), -4, y(40)).q(-4, y(33), 1, y(31)).q(3, y(40), 0, y(49)).q(14, y(38), 10, y(28)).q(9, y(23), 6, -20).z()), c.hot),
            .fill(face(Path(-3, -20).q(-6, y(28), 1, y(33)).q(7, y(27), 4, -20).z()), c.glow),
            .fill(.circle(h, 14.5), 0xD8F4FF), .fill(face(.box(-5.5, -21, 11, 12, 2)), 0xD8F4FF), .fill(face(.box(-7.5, -22, 15, 4.5, 2)), k),
            .fill(face(Path(-12, -3).q(-6, -7, 0, -3).q(6, 1, 12, -3).q(14, 12, 0, 12.6).q(-14, 12, -12, -3).z()), c.liquid),
            .fill(face(.circle(Vec2(-5, 5), 2)), c.glow), .fill(face(.circle(Vec2(-7, -1), 1.4)), c.glow),
            .fill(face(Path(1, -2).l(6, 0).l(6, 4).l(1, 4).z().m(8, 1).l(12, -1).l(12, 4).l(8, 4).z()), k),
            .line(face(Path(3, 9).l(6, 7).l(9, 9)), k, 1.8),
        ]
        out += [.line(Path(b.frontArm), 0xAAB5C4, 9), .line(Path(b.frontArm), coat, 7.5), .fill(.circle(b.frontArm[2], 4.8), k)]
        return out
    }
}
