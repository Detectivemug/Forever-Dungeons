/// The drawn figure of one fighter, whoever that is and whoever controls them.
/// Hush and Snapdragon share a skeleton; Fume has his own.
struct Puppet {
    let who: Fighter
    let alternate: Bool         // second set of colors, for when both sides pick the same fighter
    private var hush = HushAnimator()
    private var scarf: [ScarfTail]
    private var swordTrail: [(hand: Vec2, angle: Double)] = []      // relative to an unflipped, unscaled Hush
    private var fume = FumeAnimator()
    private var fumeShapes: [Shape]

    init(_ who: Fighter, alternate: Bool = false, at x: Double) {
        self.who = who
        self.alternate = alternate
        scarf = Self.freshScarf(at: Vec2(x, 86))
        hush.who = who
        fume.who = who
        fumeShapes = []
        fumeShapes = drawHeavy()
    }

    private static func freshScarf(at neck: Vec2) -> [ScarfTail] {
        [ScarfTail(at: neck, links: 7, link: 9, lift: 330), ScarfTail(at: neck, links: 6, link: 8.5, lift: 60)]
    }

    var scale: Double { who.heavy ? FumeArt.scale : HushArt.scale }
    var drop: Double { who.heavy ? FumeArt.boots * FumeArt.scale : 0 }
    var shadow: Double { who.heavy ? 48 : (who == .muzzle ? 46 : 36) }

    mutating func pose(_ body: FighterBody, dt: Double) {
        guard !who.heavy else { return redraw { $0.update(body, dt: dt) } }
        hush.update(body, dt: dt)
        guard let (kind, time) = body.attack, kind.usesSword else { return trackSword(false) }
        trackSword(time > kind.data.startup - 0.04 && time < kind.data.startup + kind.data.active + 0.05)
    }

    mutating func pose(_ dummy: TrainingDummy, dt: Double) {
        guard !who.heavy else { return redraw { $0.update(dummy, dt: dt) } }
        hush.update(dummy, dt: dt)
        guard who == .hush, case .attacking(.high) = dummy.state else { return trackSword(false) }
        let a = PracticeAttack.high.data(by: .hush)
        trackSword(dummy.attackTime > a.startup - 0.06 && dummy.attackTime < a.startup + a.active + 0.05)
    }

    private mutating func redraw(_ change: (inout FumeAnimator) -> Void) {
        let old = fume.pose
        change(&fume)
        if fume.pose != old { fumeShapes = drawHeavy() }
    }

    private func drawHeavy() -> [Shape] {
        switch who {
        case .piston: return FumeArt.tipped(PistonArt.draw(fume.pose, alternate ? .blue : .orange), fume.pose, back: 18)
        case .cryo: return FumeArt.tipped(CryoArt.draw(fume.pose, alternate ? .violet : .blue), fume.pose, back: 26)
        default: return FumeArt.draw(fume.pose, alternate ? .orange : .green)
        }
    }

    /// Remembers where the blade has been, to draw the glowing arc behind a slash.
    private mutating func trackSword(_ swinging: Bool) {
        if swinging {
            swordTrail.append((hush.pose.frontHand, hush.pose.sword))
            if swordTrail.count > 12 { swordTrail.removeFirst() }
        } else if !swordTrail.isEmpty { swordTrail.removeFirst() }
    }

    mutating func moveScarf(at p: Vec2, facing: Double, clock: Double, dt: Double) {
        guard who == .hush else { return }
        let s = HushArt.scale, neck = hush.pose.neck
        for (i, drop) in [(0, 5.0), (1, 1.0)] {
            scarf[i].update(anchor: Vec2(p.x + facing * (neck.x - 2) * s, p.y - (neck.y - drop + 2) * s), facing: facing, clock: clock, dt: dt)
        }
    }
    mutating func resetScarf(at p: Vec2) { scarf = Self.freshScarf(at: Vec2(p.x, p.y + 86)) }

    func silhouette() -> [Shape] { who == .hush ? HushArt.silhouette(hush.pose) : [] }

    /// `p` is where the fighter really is: the scarf is stored in arena positions.
    func shapes(at p: Vec2, facing: Double) -> [Shape] {
        switch who {
        case .hush: break
        case .fume, .piston, .cryo: return fumeShapes
        case .snapdragon: return SnapdragonArt.draw(hush.pose, alternate ? .violet : .pink)
        case .ohm: return OhmArt.draw(hush.pose, alternate ? .magenta : .yellow)
        case .drip: return DripArt.draw(hush.pose, alternate ? .teal : .purple)
        case .flashpoint: return FlashpointArt.draw(hush.pose, alternate ? .blue : .orange)
        case .muzzle: return MuzzleArt.draw(hush.pose, alternate ? .green : .orange)
        }
        let s = HushArt.scale
        let tails = scarf.map { $0.points.map { Vec2(($0.x - p.x) * facing / s, -($0.y - p.y) / s) } }
        return HushArt.draw(hush.pose, scarf: tails, alternate ? .pink : .red)
    }

    func swordArc() -> [Shape] {
        var arc = Path()
        if swordTrail.count > 1 {
            // Filling in between the steps keeps the arc round even on a very fast swing.
            var tips: [Vec2] = [], hands: [Vec2] = []
            for (a, b) in zip(swordTrail, swordTrail.dropFirst()) {
                for i in 0..<5 {
                    let t = Double(i) / 5, hand = lerp(a.hand, b.hand, t), angle = lerp(a.angle, b.angle, t)
                    tips.append(hand + Vec2(60, 0).rotated(angle))
                    hands.append(hand)
                }
            }
            // Thin at the old end, thick at the blade.
            let inner = tips.indices.map { lerp(tips[$0], hands[$0], 0.6 * Double($0) / Double(tips.count)) }
            arc = Path(tips + inner.reversed(), closed: true)
        }
        return [.fill(arc, alternate ? HushColors.pink.laser : HushColors.red.laser)]
    }
}
