import XCTest
@testable import Core

/// Fume as the player, and Hush as the opponent.
final class FumeTests: XCTestCase {
    private func run(_ w: inout World, _ frames: Int, _ c: Controls = Controls(), each: (World) -> Void = { _ in }) {
        for _ in 0..<frames { w.advance(1.0 / 60, c); each(w) }
    }
    private func upClose(_ foe: Fighter, _ mode: PracticeMode = .stands, player: Fighter = .fume) -> World {
        var w = World(player: player, opponent: foe, mode: mode)
        run(&w, 90, Controls(stick: Vec2(1, 0)))
        run(&w, 20)
        return w
    }
    private let down = Vec2(0, -1), up = Vec2(0, 1)
    private func collect(_ w: inout World, _ frames: Int, _ c: Controls = Controls(), into hits: inout [AttackKind]) {
        run(&w, frames, c) { if let h = $0.hitEvent { hits.append(h) } }
    }

    func testChoosingFighters() {
        for a in Fighter.allCases {
            for b in Fighter.allCases {
                var w = World(player: a, opponent: b, mode: .blocksLow)
                XCTAssertEqual([w.player.who, w.dummy.who], [a, b])
                run(&w, 30, Controls(stick: Vec2(1, 0)))
                w.restart()
                XCTAssertEqual([w.player.who, w.dummy.who], [a, b])
                XCTAssertEqual(w.dummy.mode, .blocksLow)
                XCTAssertEqual(w.player.x, 250)
            }
        }
        XCTAssertNotEqual(World(player: .fume, opponent: .fume).opponentColor, Fighter.fume.color)
    }

    func testFumeIsSlowerAndHasNoAirDash() {
        var f = World(player: .fume), h = World()
        run(&f, 30, Controls(stick: Vec2(-1, 0)))
        run(&h, 30, Controls(stick: Vec2(-1, 0)))
        XCTAssertGreaterThan(f.player.x, h.player.x)
        f = World(player: .fume)
        run(&f, 14, Controls(jump: true))
        XCTAssertFalse(f.player.grounded)
        run(&f, 5, Controls(stick: Vec2(1, 0), dash: true)) { XCTAssertFalse($0.events.dashed) }
    }

    func testEveryButtonGivesItsOwnAttackAndEachOneHitsBothOpponents() {
        for foe in Fighter.allCases {
            for (c, kind) in [(Controls(punch: true), AttackKind.straight), (Controls(kick: true), .boot),
                              (Controls(stick: Vec2(0, -1), punch: true), .liftPunch), (Controls(stick: Vec2(0, -1), kick: true), .lowBoot),
                              (Controls(special: true), .barrelFist), (Controls(stick: Vec2(0, -1), special: true), .groundPound),
                              (Controls(stick: Vec2(0, 1), special: true), .gasLeak), (Controls(grab: true), .bearHug)] {
                var w = upClose(foe)
                if c.stick.y < 0 { run(&w, 6, Controls(stick: c.stick)) }
                var hits: [AttackKind] = []
                collect(&w, 3, c, into: &hits)
                collect(&w, 12, into: &hits)
                collect(&w, 43, kind == .bearHug ? Controls(stick: Vec2(1, 0)) : Controls(), into: &hits)
                XCTAssertEqual(hits, [kind], "against \(foe)")
            }
            // In the air, close enough to land it
            for (x, c, kind) in [(1.0, Controls(punch: true), AttackKind.hammer), (1, Controls(kick: true), .bellyFlop), (0, Controls(kick: true), .stomp)] {
                var w = World(player: .fume, opponent: foe), got: AttackKind?
                run(&w, 10, Controls(stick: Vec2(x, 1)))
                run(&w, 5, c) { got = $0.events.attacked ?? got }
                XCTAssertEqual(got, kind)
            }
            for c in [Controls(punch: true), Controls(kick: true)] {
                var w = World(player: .fume, opponent: foe), hits: [AttackKind] = []
                run(&w, 26, Controls(stick: Vec2(1, 0)))
                run(&w, 28, Controls(stick: Vec2(1, 1)))
                collect(&w, 4, c, into: &hits)
                collect(&w, 30, into: &hits)
                XCTAssertEqual(hits.count, 1, "jumping in on \(foe)")
            }
        }
    }

    func testFumesCombos() {
        for foe in Fighter.allCases {
            for corner in [false, true] {
                func play(_ presses: [(Controls, Int)]) -> [AttackKind] {
                    var w = upClose(foe), hits: [AttackKind] = []
                    if corner { run(&w, 330, Controls(stick: Vec2(1, 0))) }
                    for (c, wait) in presses {
                        collect(&w, 3, c, into: &hits)
                        collect(&w, wait, Controls(stick: c.stick), into: &hits)
                    }
                    collect(&w, 40, into: &hits)
                    XCTAssertEqual(w.dummy.combo, hits.count)
                    return hits
                }
                let punch = Controls(punch: true), kick = Controls(kick: true)
                XCTAssertEqual(play([(punch, 11), (punch, 13), (punch, 5)]), [.straight, .hook, .haymaker])
                XCTAssertEqual(play([(punch, 11), (kick, 13), (Controls(special: true), 5)]), [.straight, .boot, .barrelFist])
                XCTAssertEqual(play([(kick, 16), (Controls(stick: down, punch: true), 15), (kick, 5)]), [.boot, .liftPunch, .boot], "\(foe) corner \(corner)")
            }
        }
    }

    func testGroundPoundTripsFromAfarButCanBeJumpedOrBlockedLow() {
        for (mode, hit) in [(PracticeMode.stands, true), (.blocksHigh, true), (.blocksLow, false)] {
            var w = World(player: .fume, opponent: .hush, mode: mode)
            run(&w, 35, Controls(stick: Vec2(1, 0)))
            run(&w, 10)
            XCTAssertGreaterThan(w.dummy.x - w.player.x, 120, "well out of punching range")
            var hits: [AttackKind] = [], pounded = false
            run(&w, 3, Controls(stick: down, special: true))
            run(&w, 40) { if let h = $0.hitEvent { hits.append(h) }; pounded = pounded || $0.poundEvent }
            XCTAssertTrue(pounded)
            XCTAssertEqual(hits, hit ? [.groundPound] : [])
        }
        // Someone already in the air is safe.
        XCTAssertFalse(TrainingDummy(.hush, x: 300).touches(AttackKind.groundPound.data, from: 250, y: -40, facing: 1))
    }

    func testBarrelFistShrugsOffOneHighAttackButNotLowOnesOrThrows() {
        var seen: [String: Int] = [:]
        for foe in Fighter.allCases {
            var w = World(player: .fume, opponent: foe, mode: .attacks)
            for _ in 0..<4000 {
                var c = Controls(block: true)
                if case .attacking(let k) = w.dummy.state {
                    if abs(w.dummy.attackTime - (k.data(by: foe).startup - 0.2)) < 0.01 { c = Controls(special: true) }
                }
                let health = w.player.health, armored = w.player.armored
                run(&w, 1, c)
                if let k = w.armorEvent {
                    XCTAssertEqual(k, .high)
                    XCTAssertLessThan(w.player.health, health, "it still hurts")
                    XCTAssertEqual(w.player.attack?.kind, .barrelFist, "and keeps going")
                    seen["armor", default: 0] += 1
                }
                if let k = w.hurtEvent { XCTAssertFalse(armored && k == .high && w.player.health > 0, "only a knockout stops it"); seen["\(k)", default: 0] += 1 }
                if w.hitEvent == .barrelFist { seen["landed", default: 0] += 1 }
            }
        }
        for k in ["armor", "low", "grab", "landed"] { XCTAssertGreaterThan(seen[k] ?? 0, 0, k) }
    }

    func testGasHurtsOnlyWhileStandingInItAndNeverFinishes() {
        var w = upClose(.hush)
        run(&w, 3, Controls(stick: up, special: true))
        run(&w, 40)
        XCTAssertTrue(w.gas.active)
        XCTAssertTrue(w.player.grounded, "pushing up doesn't also jump")
        let after = w.dummy.health
        run(&w, 60)
        XCTAssertLessThan(w.dummy.health, after - 2)
        XCTAssertGreaterThan(w.dummy.health, 120, "wears down, doesn't delete")
        XCTAssertEqual(w.player.health, 150)
        run(&w, 90)
        XCTAssertFalse(w.gas.active)

        // Out of reach, nothing happens.
        w = World(player: .fume, opponent: .hush)
        run(&w, 3, Controls(stick: up, special: true))
        run(&w, 200) { XCTAssertEqual($0.dummy.health, 150) }

        var d = TrainingDummy(.hush)
        for _ in 0..<200 { d.breatheGas(GasCloud.damage) }
        XCTAssertEqual(d.health, 1)
    }

    func testGasLeakWorksWithSloppyTiming() {
        for early in 0...8 {
            var w = World(player: .fume), sprayed = false
            run(&w, early, Controls(stick: up))
            run(&w, 4, Controls(stick: up, special: true))
            run(&w, 60) { sprayed = sprayed || $0.gas.active }
            XCTAssertTrue(sprayed, "\(early)")
            XCTAssertEqual(w.player.y, 0)
        }
    }

    func testFumeIsHarderToMove() {
        func moved(_ who: Fighter) -> Double {
            var w = World(player: who, opponent: .fume, mode: .attacks)
            for _ in 0..<900 where w.hurtEvent != .high { run(&w, 1, Controls()) }
            let x = w.player.x
            run(&w, 25)
            return x - w.player.x
        }
        XCTAssertLessThan(moved(.fume), moved(.hush) * 0.8)
        XCTAssertGreaterThan(moved(.fume), 0)
    }

    func testThrowsWorkForEveryPairBothWays() {
        for a in Fighter.allCases {
            for b in Fighter.allCases {
                for back in [false, true] {
                    var w = upClose(b, .blocksHigh, player: a), hits: [AttackKind] = []
                    collect(&w, 3, Controls(grab: true), into: &hits)
                    collect(&w, 60, Controls(stick: Vec2(back ? -1 : 1, 0)), into: &hits)
                    XCTAssertEqual(hits, [a.grab], "\(a) \(b)")
                    XCTAssertEqual(w.dummy.x < w.player.x, back)
                }
                var w = World(player: a, opponent: b, mode: .attacks), held = 0, escaped = 0
                for i in 0..<4000 {
                    let c = Controls(block: w.player.state != .held, grab: w.player.state == .held && held % 2 == 0 && i % 4 < 2)
                    let was = w.player.state
                    run(&w, 1, c)
                    if w.player.state == .held && was != .held { held += 1 }
                    if w.escapeEvent { escaped += 1 }
                }
                XCTAssertGreaterThan(held, 1, "\(a) \(b)")
                XCTAssertGreaterThan(escaped, 0)
                XCTAssertLessThan(escaped, held)
            }
        }
    }

    func testBlockingWorksAgainstBothOpponents() {
        for a in Fighter.allCases {
            for b in Fighter.allCases {
                var blocked: Set<PracticeAttack> = [], hurt: Set<PracticeAttack> = []
                var w = World(player: a, opponent: b, mode: .attacks)
                for _ in 0..<1500 {
                    var c = Controls(block: true)
                    if case .attacking(.low) = w.dummy.state { c.stick = down }
                    run(&w, 1, c)
                    if let k = w.guardEvent { blocked.insert(k) }
                    if let k = w.hurtEvent { hurt.insert(k) }
                }
                XCTAssertEqual(blocked, [.high, .low], "\(a) \(b)")
                XCTAssertEqual(hurt, [.grab])
                blocked = []; hurt = []
                run(&w, 1500) { if let k = $0.hurtEvent { hurt.insert(k) } }
                XCTAssertEqual(hurt, [.high, .low, .grab], "\(a) \(b)")
            }
        }
    }

    func testFlashCutPassesThroughHushToo() {
        var w = upClose(.hush, player: .hush), hits: [AttackKind] = []
        collect(&w, 3, Controls(special: true), into: &hits)
        collect(&w, 45, into: &hits)
        XCTAssertEqual(hits, [.flashCut])
        XCTAssertGreaterThan(w.player.x, w.dummy.x)
    }

    func testFumeCanJumpOverHisOpponent() {
        for foe in Fighter.allCases {
            var crossed = false
            for start in stride(from: 20, through: 60, by: 4) where !crossed {
                var w = World(player: .fume, opponent: foe)
                run(&w, start, Controls(stick: Vec2(1, 0)))
                run(&w, 60, Controls(stick: Vec2(1, 1)))
                crossed = w.player.x > w.dummy.x
            }
            XCTAssertTrue(crossed, "\(foe)")
        }
    }

    // MARK: Everything together

    private func randomPlay(_ a: Fighter, _ b: Fighter, seed start: UInt64) {
        var seed = start
        func roll(_ n: UInt64) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int((seed >> 33) % n) }
        var longest = 0, stuck = 0, stuckDummy = 0, last = MoveState.idle, lastDummy = TrainingDummy.State.standing
        for mode in PracticeMode.allCases {
            for corner in [false, true] {
                var w = World(player: a, opponent: b, mode: mode)
                if corner { run(&w, 200, Controls(stick: Vec2(1, 0))) }
                let count = w.layers().count
                for _ in 0..<250 {
                    let sticks = [Vec2(1, 0), Vec2(1, 0), .zero, down, up, Vec2(1, 1), Vec2(-1, 0), Vec2(-1, 1), Vec2(1, -1)]
                    let n = roll(9)
                    let c = Controls(stick: sticks[roll(9)], jump: n == 0, dash: n == 1, punch: n == 2 || n == 7, kick: n == 3 || n == 8, block: n == 4, special: n == 5, grab: n == 6)
                    run(&w, 2 + roll(5), c) {
                        longest = max(longest, $0.dummy.combo)
                        let half = $0.player.tuning.halfWidth - 0.01
                        XCTAssertTrue($0.player.x >= $0.stage.left + half && $0.player.x <= $0.stage.right - half && $0.player.y >= 0 && $0.player.y < 330)
                        XCTAssertTrue($0.dummy.x >= $0.stage.left && $0.dummy.x <= $0.stage.right && $0.dummy.y >= 0 && $0.dummy.y < 200)
                        let s = $0.player.state, d = $0.dummy.state
                        stuck = s == last && [.attack, .held, .holding, .hurt, .knocked, .down, .afterimage, .windup].contains(s) ? stuck + 1 : 0
                        stuckDummy = d == lastDummy && d != .standing ? stuckDummy + 1 : 0
                        if $0.events.attacked != nil || $0.hurtEvent != nil || $0.armorEvent != nil || $0.hitEvent != nil { stuck = 0 }
                        if $0.hurtEvent != nil || $0.hitEvent != nil || $0.blockEvent != nil { stuckDummy = 0 }
                        last = s; lastDummy = d
                        XCTAssertLessThan(stuck, 110, "\(s)"); XCTAssertLessThan(stuckDummy, 120, "\(d)")
                    }
                    let layers = w.layers()
                    XCTAssertEqual(layers.count, count)
                    XCTAssertTrue(layers.allSatisfy { $0.position.length.isFinite && $0.alpha >= 0 })
                }
            }
        }
        XCTAssertGreaterThanOrEqual(longest, 3)
        XCTAssertLessThanOrEqual(longest, TrainingDummy.maxCombo + TrainingDummy.maxAirHits + 1)
    }
    func testRandomFumeAgainstHush() { randomPlay(.fume, .hush, seed: 3) }
    func testRandomFumeAgainstFume() { randomPlay(.fume, .fume, seed: 8) }
    func testRandomHushAgainstHush() { randomPlay(.hush, .hush, seed: 21) }

    /// Tapping one button over and over must run out, or anyone could be trapped.
    func testNoButtonLoopsForever() {
        for a in Fighter.allCases {
            for b in Fighter.allCases {
                for c in [Controls(punch: true), Controls(kick: true), Controls(stick: down, punch: true), Controls(stick: down, kick: true),
                          Controls(special: true), Controls(stick: down, special: true)] {
                    var w = upClose(b, player: a), longest = 0
                    run(&w, 330, Controls(stick: Vec2(1, 0)))
                    for _ in 0..<60 {
                        run(&w, 3, c) { longest = max(longest, $0.dummy.combo) }
                        run(&w, 6, Controls(stick: c.stick)) { longest = max(longest, $0.dummy.combo) }
                    }
                    XCTAssertLessThanOrEqual(longest, 7, "\(a) \(b) \(c)")
                }
            }
        }
    }
}
