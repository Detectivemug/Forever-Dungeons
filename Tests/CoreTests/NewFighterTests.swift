import XCTest
@testable import Core

/// Ohm, Piston, Drip, Flashpoint, Cryo and Muzzle.
final class NewFighterTests: XCTestCase {
    private let down = Vec2(0, -1), up = Vec2(0, 1)
    private let fresh = Fighter.allCases.filter { $0.rawValue >= Fighter.ohm.rawValue }

    private func run(_ w: inout World, _ frames: Int, _ c: Controls = Controls(), each: (World) -> Void = { _ in }) {
        for _ in 0..<frames { w.advance(1.0 / 60, c); each(w) }
    }
    /// Walks to about this distance between the two.
    private func world(_ who: Fighter, _ foe: Fighter = .hush, gap: Double = 0, _ mode: PracticeMode = .stands) -> World {
        var w = World(player: who, opponent: foe, mode: mode)
        for _ in 0..<120 where w.dummy.x - w.player.x > gap { run(&w, 1, Controls(stick: Vec2(1, 0))) }
        run(&w, 20)
        return w
    }
    private func hits(_ w: inout World, _ c: Controls, hold: Int = 3, frames: Int = 70) -> [AttackKind] {
        var out: [AttackKind] = []
        run(&w, hold, c) { if let h = $0.hitEvent { out.append(h) } }
        run(&w, frames) { if let h = $0.hitEvent { out.append(h) } }
        return out
    }

    func testEveryButtonLandsOnEveryone() {
        for who in fresh {
            for foe in Fighter.allCases {
                for (c, role) in [(Controls(punch: true), Role.one), (Controls(kick: true), .kick), (Controls(stick: down, punch: true), .rise), (Controls(stick: down, kick: true), .sweep)] {
                    var w = world(who, foe)
                    XCTAssertEqual(hits(&w, c), [.move(who, role)], "\(who) at \(foe)")
                }
                // Jumping in
                for c in [Controls(punch: true), Controls(kick: true)] {
                    var landed = false
                    for (start, wait) in [4, 10, 16, 26].flatMap({ a in stride(from: 18, through: 34, by: 4).map { (a, $0) } }) where !landed {
                        var w = World(player: who, opponent: foe)
                        run(&w, start, Controls(stick: Vec2(1, 0)))
                        run(&w, wait, Controls(stick: Vec2(1, 1)))
                        landed = hits(&w, c, frames: 30).count == 1
                    }
                    XCTAssertTrue(landed, "\(who) jumping in on \(foe)")
                }
            }
        }
    }

    func testThreePunchesMakeACombo() {
        for who in fresh {
            for foe in Fighter.allCases {
                var w = world(who, foe), got: [AttackKind] = []
                for i in 0..<100 { run(&w, 1, Controls(punch: i % 9 < 4)) { if let h = $0.hitEvent { got.append(h) } } }
                XCTAssertEqual(Array(got.prefix(3)), [.move(who, .one), .move(who, .two), .move(who, .three)], "\(who) at \(foe)")
            }
        }
    }

    func testSpecialsLandFromTheDistanceTheyAreFor() {
        for foe in Fighter.allCases {
            for (who, c, gap, want) in [(Fighter.ohm, Controls(special: true), 0.0, [AttackKind.overload]), (.ohm, Controls(stick: down, special: true), 190, [.grounded]),
                                        (.piston, Controls(special: true), 150, [.fullStroke]), (.piston, Controls(stick: up, special: true), 0, [.pressureUp]),
                                        (.piston, Controls(stick: down, special: true), 0, [.jackhammer]),
                                        (.drip, Controls(special: true), 100, [.aerosol]), (.drip, Controls(stick: up, special: true), 260, [.tag]), (.drip, Controls(stick: down, special: true), 120, [.freshCoat]),
                                        (.flashpoint, Controls(special: true), 200, [.badMix]), (.flashpoint, Controls(stick: up, special: true), 0, [.pilotLight]), (.flashpoint, Controls(stick: down, special: true), 0, [.boilOver]),
                                        (.cryo, Controls(special: true), 0, [.frostbite]), (.cryo, Controls(stick: down, special: true), 220, [.deepFreeze]),
                                        (.muzzle, Controls(special: true), 230, [.pounceLeap]), (.muzzle, Controls(stick: down, special: true), 0, [.rip, .move(.muzzle, .ripTwo), .move(.muzzle, .ripThree)])] {
                var w = world(who, foe, gap: gap)
                XCTAssertEqual(hits(&w, c), want, "\(who) at \(foe)")
            }
        }
    }

    func testFloorWavesAreJumpedOrBlockedLow() {
        for (who, kind) in [(Fighter.ohm, AttackKind.grounded), (.cryo, .deepFreeze)] {
            for (mode, lands) in [(PracticeMode.blocksHigh, true), (.blocksLow, false)] {
                var w = world(who, gap: 190, mode)
                XCTAssertEqual(hits(&w, Controls(stick: down, special: true)), lands ? [kind] : [])
            }
            var p = Projectile(kind, kind.data, from: 300, 0, facing: 1)
            for _ in 0..<40 { p.step(1.0 / 120, .vatWorks) }
            XCTAssertTrue(p.touches(x: p.spot.x, y: 0, halfWidth: 18, height: 110))
            XCTAssertFalse(p.touches(x: p.spot.x, y: 40, halfWidth: 18, height: 110), "in the air is safe")
        }
    }

    func testDuckingGoesUnderPaintAndSpray() {
        for foe in Fighter.allCases where !foe.heavy {
            XCTAssertLessThanOrEqual(foe.crouchHeight, 78)
            XCTAssertGreaterThan(AttackKind.aerosol.data.height.lowerBound, foe.crouchHeight)
            var p = Projectile(.tag, AttackKind.tag.data, from: 300, 0, facing: 1)
            p.step(1.0 / 120, .vatWorks)
            XCTAssertFalse(p.touches(x: p.spot.x, y: 0, halfWidth: 18, height: foe.crouchHeight - 2))
        }
    }

    func testThingsThrownHitOnceAndGoAway() {
        for kind in [AttackKind.grounded, .deepFreeze, .tag, .badMix] {
            var p = Projectile(kind, kind.data, from: 300, 0, facing: 1)
            p.hit()
            XCTAssertFalse(p.touches(x: p.spot.x, y: 0, halfWidth: 18, height: 110))
            var q = Projectile(kind, kind.data, from: 300, 0, facing: -1)
            for _ in 0..<400 { q.step(1.0 / 120, .vatWorks) }
            XCTAssertFalse(q.active)
        }
    }

    func testOhmChargesByMovingAndSpendsItAll() {
        var still = world(.ohm), damage: [Double] = []
        XCTAssertGreaterThan(still.player.charge, 0)
        for moving in [false, true] {
            var w = World(player: .ohm)
            if moving { for i in 0..<6 { run(&w, 50, Controls(stick: Vec2(i % 2 == 0 ? -1 : 1, 0))) } }
            run(&w, 0)
            damage.append(w.player.charge)
        }
        XCTAssertEqual(damage[0], 0)
        XCTAssertEqual(damage[1], 1, accuracy: 0.05)
        run(&still, 3, Controls(special: true))
        XCTAssertEqual(still.player.charge, 0)
    }

    func testHoldingPressureUpHitsHarder() {
        var dealt: [Double] = []
        for hold in [3, 40, 90] {
            var w = world(.piston)
            let before = w.dummy.health
            XCTAssertEqual(hits(&w, Controls(stick: up, special: true), hold: hold, frames: 45), [.pressureUp], "\(hold)")
            dealt.append(before - w.dummy.health)
        }
        XCTAssertLessThan(dealt[0], dealt[1])
        XCTAssertLessThan(dealt[1], dealt[2])
        XCTAssertLessThan(dealt[2], 30)
    }

    func testJackhammerHurtsMoreOnTheFloor() {
        let b = FighterBody(.piston, x: 300, facing: 1)
        XCTAssertGreaterThan(b.power(.jackhammer, targetDown: true).damage, b.power(.jackhammer).damage * 1.4)
        XCTAssertEqual(b.power(.fullStroke, targetDown: true).damage, AttackKind.fullStroke.data.damage)
    }

    private func step(_ b: inout FighterBody, _ frames: Int, _ i: MoveInput = MoveInput()) {
        var none: Obstacle?
        for _ in 0..<frames { _ = b.step(i, dt: World.tick, stage: .vatWorks, obstacle: &none) }
    }

    func testWetPaintMakesFeetSlideAndTagSlows() {
        func body() -> FighterBody { var b = FighterBody(.hush, x: 300, facing: 1); b.inMatch = true; return b }
        var dry = body(), wet = body()
        wet.slipping = true
        for keep in [true, false] { step(&dry, 60, MoveInput(move: keep ? 1 : 0)); step(&wet, 60, MoveInput(move: keep ? 1 : 0)) }
        XCTAssertGreaterThan(wet.vx, dry.vx + 5, "still sliding")

        var slow = body()
        XCTAssertEqual(slow.take(AttackKind.tag.data, kind: .tag, direction: -1), .hit)
        step(&slow, 90)
        XCTAssertGreaterThan(slow.slowed, 0)
        let x = slow.x
        var normal = FighterBody(.hush, x: slow.x, facing: 1)
        step(&slow, 60, MoveInput(move: 1)); step(&normal, 60, MoveInput(move: 1))
        XCTAssertLessThan(slow.x - x, (normal.x - x) * 0.7)
        step(&slow, 400)
        XCTAssertEqual(slow.slowed, 0)
    }

    func testSlickAppearsInFrontAndDriesUp() {
        var w = world(.drip, gap: 200)
        run(&w, 3, Controls(stick: down, special: true))
        run(&w, 40)
        XCTAssertTrue(w.slick.active)
        XCTAssertGreaterThan(w.slick.x, w.player.x)
        run(&w, 300)
        XCTAssertFalse(w.slick.active)
    }

    func testColdShellTakesOneHit() {
        var b = FighterBody(.cryo, x: 300, facing: 1)
        b.inMatch = true
        step(&b, 80, MoveInput(up: true, specialPressed: true))
        XCTAssertGreaterThan(b.shell, 0)
        let full = b.health
        XCTAssertEqual(b.take(AttackKind.slash.data, kind: .slash, direction: -1), .absorbed)
        XCTAssertLessThan(b.health, full)
        XCTAssertGreaterThan(b.health, full - AttackKind.slash.data.damage)
        XCTAssertEqual(b.shell, 0)
        XCTAssertEqual(b.take(AttackKind.slash.data, kind: .slash, direction: -1), .hit)
        step(&b, 400)
        step(&b, 80, MoveInput(up: true, specialPressed: true))
        step(&b, Int(FighterBody.boostTime * 120) + 60)
        XCTAssertEqual(b.shell, 0, "melts by itself")
    }

    func testHowlMakesOnlyTheNextHitStronger() {
        var b = FighterBody(.muzzle, x: 300, facing: 1)
        b.inMatch = true
        step(&b, 80, MoveInput(up: true, specialPressed: true))
        let one = AttackKind.move(.muzzle, .one)
        XCTAssertGreaterThan(b.power(one).damage, one.data.damage * 1.5)
        var w = world(.muzzle), dealt: [Double] = []
        run(&w, 3, Controls(stick: up, special: true))
        run(&w, 60)
        for _ in 0..<2 {
            let before = w.dummy.health
            XCTAssertEqual(hits(&w, Controls(punch: true), frames: 25), [one])
            dealt.append(before - w.dummy.health)
        }
        XCTAssertGreaterThan(dealt[0], dealt[1] * 1.4)
        XCTAssertEqual(w.player.howling, 0)
    }

    func testRisingUppercutsPassOverSomeoneOnTheFloor() {
        for (who, kind) in [(Fighter.hush, AttackKind.risingArc), (.flashpoint, .pilotLight)] {
            var w = world(who)
            XCTAssertEqual(hits(&w, Controls(stick: down, kick: true), frames: 45), [who.groundAttack(punch: false, down: true)])
            for _ in 0..<60 where w.dummy.state != .down { run(&w, 1, Controls()) { _ in } }
            XCTAssertEqual(w.dummy.state, .down)
            var got: [AttackKind] = []
            run(&w, 14, Controls(stick: up, special: true)) { if let h = $0.hitEvent, $0.dummy.state == .down { got.append(h) } }
            XCTAssertEqual(got, [], "\(kind)")
        }
    }

    /// Spamming one special mustn't beat the Normal computer.
    func testTheComputerLearnsARepeatedSpecial() {
        for (who, c) in [(Fighter.snapdragon, Controls(special: true)), (.piston, Controls(special: true)), (.flashpoint, Controls(stick: down, special: true)), (.ohm, Controls(stick: down, special: true))] {
            var wins = [0, 0]
            for seed in 1...6 {
                var m = Match(player: who, opponent: Fighter.allCases[seed], level: .normal, seed: UInt64(seed))
                for f in 0..<(60 * 400) where m.phase != .matchOver {
                    let gap = m.bodies[1].x - m.bodies[0].x, reach = who.special(up: false, down: c.stick.y < 0)!.data.reach.upperBound * 0.8
                    m.advance(1.0 / 60, abs(gap) > reach ? Controls(stick: Vec2(gap > 0 ? 1 : -1, 0)) : (f % 16 < 5 ? c : Controls()))
                }
                for i in 0..<2 { wins[i] += m.wins[i] }
            }
            XCTAssertGreaterThan(wins[1], wins[0], "\(who)")
        }
    }

    func testRipStopsAfterAMiss() {
        var w = World(player: .muzzle), seen: Set<AttackKind> = []
        run(&w, 3, Controls(stick: down, special: true))
        run(&w, 80) { if let k = $0.player.attack?.kind { seen.insert(k) } }
        XCTAssertEqual(seen, [.rip])
    }

    /// Everyone's picture keeps the same number of layers and stays on screen, whatever is going on.
    func testRandomPlayStaysSane() {
        for (n, who) in fresh.enumerated() {
            var seed = UInt64(n + 5)
            func roll(_ n: UInt64) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int((seed >> 33) % n) }
            for foe in [Fighter.hush, .fume, who] {
                for mode in PracticeMode.allCases {
                    var w = World(player: who, opponent: foe, mode: mode), stuck = 0, last = MoveState.idle, longest = 0
                    let count = w.layers().count
                    for _ in 0..<250 {
                        let sticks = [Vec2(1, 0), Vec2(1, 0), .zero, down, up, Vec2(1, 1), Vec2(-1, 0), Vec2(-1, 1), Vec2(1, -1)], b = roll(9)
                        run(&w, 2 + roll(5), Controls(stick: sticks[roll(9)], jump: b == 0, dash: b == 1, punch: b == 2, kick: b == 3, block: b == 4, special: b == 5 || b >= 7, grab: b == 6)) {
                            longest = max(longest, $0.dummy.combo)
                            XCTAssertTrue($0.player.x > $0.stage.left && $0.player.x < $0.stage.right && $0.player.y >= 0 && $0.player.y < 330)
                            stuck = $0.player.state == last && [.attack, .held, .holding, .hurt, .knocked, .down, .windup].contains(last) ? stuck + 1 : 0
                            if $0.events.attacked != nil || $0.hurtEvent != nil || $0.hitEvent != nil { stuck = 0 }
                            last = $0.player.state
                            XCTAssertLessThan(stuck, 130, "\(who) \(last)")
                        }
                        let layers = w.layers()
                        XCTAssertEqual(layers.count, count)
                        XCTAssertTrue(layers.allSatisfy { $0.position.length.isFinite && $0.scale.length.isFinite })
                    }
                    XCTAssertLessThanOrEqual(longest, TrainingDummy.maxCombo + TrainingDummy.maxAirHits + 1)
                }
            }
        }
    }
}
