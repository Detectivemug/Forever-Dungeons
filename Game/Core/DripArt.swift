struct DripColors {
    var hoodie, paint, second, third: UInt32
    static let purple = DripColors(hoodie: 0x5A3FD6, paint: 0xFF2F92, second: 0xA8FF3A, third: 0x23D5FF)
    static let teal = DripColors(hoodie: 0x0F7F86, paint: 0x23A5FF, second: 0xFFD23A, third: 0xFF6A3A)
}

/// A graffiti artist with a paint roller. Uses Hush's skeleton: `sword` is the way the pole points.
enum DripArt {
    /// From the hand to the roller
    static let fullPole = 50.0

    static func draw(_ p: HushPose, _ c: DripColors) -> [Shape] {
        let k = Ink.black, b = Bones(p), h = Bones.headSpot(p, 12), turn = Bones.headTurn(p)
        func face(_ x: Path) -> Path { x.placed(at: h, rotated: turn) }
        func body(_ x: Path) -> Path { Bones.onBody(p, x) }
        let hand = b.frontArm[2]
        let pole = fullPole * clamp(p.blade, 0.35, 1)      // slides shut for rolls
        func held(_ x: Path) -> Path { x.placed(at: hand, rotated: p.sword) }
        var out: [Shape] = [
            // Spray cans on the back
            .fill(body(.box(-24, 0, 16, 28, 4)), 0x3B3F4D), .fill(body(.box(-23, -12, 7, 13, 1.5)), c.paint), .fill(body(.box(-15, -12, 7, 13, 1.5)), c.third),
            .fill(body(Path(-22, -12).l(-17, -12).l(-17, -15).l(-22, -15).z().m(-14, -12).l(-9, -12).l(-9, -15).l(-14, -15).z()), 0xE9EDF2),
            .line(body(Path(-24, 14).l(-8, 14)), c.second, 3),
            .line(Bones.join(b.backArm, b.backLeg, b.frontLeg), k, 5.8), .fill(.circle(b.backArm[2], 4.4), k),
            .fill(body(Path(-10, -4).l(10, -4).l(10, 33).q(0, 38, -10, 33).z()), c.hoodie),
            .fill(body(.circle(Vec2(4, 26), 3)), c.second), .fill(body(.circle(Vec2(-4, 19), 2.4)), c.paint), .fill(body(.circle(Vec2(4, 10), 2.6)), c.third),
            .fill(Bones.shoe(b.backLeg), c.paint), .fill(Bones.shoe(b.frontLeg), c.second),
            .fill(.circle(h, 10.5), k),
            .fill(face(Path(3, -12).q(-14, -18, -15, 2).q(-14, 13, -3, 13).q(-8, 0, 3, -12).z()), c.hoodie),
            .fill(face(.circle(Vec2(5, -3), 3.5)), c.second), .fill(face(Path(1, 3).l(11, 3).l(14, 8).l(8, 13).l(1, 13).z()), 0xC9CED6),
            .fill(face(.circle(Vec2(4, 9), 4.2)), c.paint),
        ]
        // The roller, in front
        out += [
            .line(held(Path(-24, 0).l(pole - 6, 0)), 0xC9CED6, 4),
            .fill(held(.box(pole - 6, -15, 13, 30, 6)), k), .fill(held(.box(pole - 5, -14, 11, 28, 5)), c.paint),
            .fill(held(Path(pole - 5, 11).l(pole - 10, 11).q(pole - 14, 9, pole - 10, 7).l(pole - 7, 7).q(pole - 17, 4, pole - 7, 1).q(pole - 11, -2, pole - 5, -4).z()), c.paint),
            .line(Path(b.frontArm), k, 5.8), .fill(.circle(hand, 4.4), k),
        ]
        return out
    }
}
