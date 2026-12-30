struct OhmColors {
    var spark, vest, coil: UInt32
    static let yellow = OhmColors(spark: 0xFFE93B, vest: 0x2A4FB8, coil: 0xE07B35)
    static let magenta = OhmColors(spark: 0xFF7AF2, vest: 0x1E7A6B, coil: 0xC9A23F)
}

/// A power-grid thief: copper coils on both arms, electric hair and a visor. Uses Hush's skeleton.
enum OhmArt {
    static func draw(_ p: HushPose, _ c: OhmColors) -> [Shape] {
        let k = Ink.black, b = Bones(p), h = Bones.headSpot(p, 10.8), turn = Bones.headTurn(p)
        func face(_ x: Path) -> Path { x.placed(at: h, rotated: turn) }
        func body(_ x: Path) -> Path { Bones.onBody(p, x) }
        var out: [Shape] = []
        for i in 0..<4 {
            let n = Double(i), tall = i == 1 || i == 2 ? 21.0 : 17, x = -9 + n * 4.5
            out.append(.fill(face(Path(x, -7).l(x - 5 + n * 2.6, -7 - tall).l(x + n * 2.6, -tall).l(x + 1 + n * 2.6, 9 - tall).z()), c.spark))
        }
        func arm(_ a: [Vec2]) {
            out.append(.line(Path(a), k, 6.4))
            let turn = Bones.angle(a[1], a[2])
            var rings = Path()
            for t in [0.22, 0.44, 0.66, 0.88] { rings.steps += Path(0, -5.5).l(0, 5.5).placed(at: lerp(a[1], a[2], t), rotated: turn).steps }
            out += [.line(rings, c.coil, 3), .fill(.circle(a[2], 6.2), k), .fill(.circle(a[2], 3.4), c.spark)]
        }
        arm(b.backArm)
        out += [
            .line(Bones.join(b.backLeg, b.frontLeg), k, 6.4), .line(Path([p.neck, p.pelvis]), k, 10),
            .fill(body(Path(-10, 0).l(10, 0).l(8, 24).l(-8, 24).z()), c.vest),
            .fill(body(Path(2, 4).l(-5, 14).l(0, 14).l(-3, 22).l(7, 11).l(1, 11).l(5, 4).z()), c.spark),
            .line(body(Path(-10, 2).l(-10, -6).m(10, 2).l(10, -6)), k, 5), .line(body(Path(-14, -1).l(-6, -1).m(6, -1).l(14, -1)), c.coil, 3),
            .fill(body(.circle(Vec2(-10, -9), 4)), 0xDFE6F2), .fill(body(.circle(Vec2(10, -9), 4)), 0xDFE6F2),
            .fill(Bones.shoe(b.backLeg), c.vest), .fill(Bones.shoe(b.frontLeg), c.vest),
            .fill(.circle(h, 10.8), k), .fill(face(.box(-1, -5, 13, 6, 3)), c.spark), .line(face(Path(3, -2).l(8, -2)), k, 2),
        ]
        arm(b.frontArm)
        return out
    }
}
