import XCTest
@testable import Core

final class SpecialTests: XCTestCase {
    private func run(_ w: inout World, _ frames: Int, _ c: Controls = Controls(), each: (World) -> Void = { _ in }) {
        for _ in 0..<frames { w.advance(1.0 / 60, c); each(w) }
    }
    private func upClose(_ mode: PracticeMode = .stands) -> World {
        var w = World(mode: mode)
        run(&w, 45, Controls(stick: Vec2(1, 0)))
        run(&w, 20)
        return w
    }
    private let down = Vec2(0, -1), up = Vec2(0, 1)

    // MARK: Throw

    func testThrowBeatsBothBlocks() {
        for mode in [PracticeMode.stands, .blocksHigh, .blocksLow] {
            var w = upClose(mode)
            let x = w.dummy.x
            var hits: [AttackKind] = [], blocked = false
            run(&w, 3, Controls(grab: true))
            run(&w, 60, Controls(stick: Vec2(1, 0))) { if let h = $0.hitEvent { hits.append(h) }; blocked = blocked || $0.blockEvent != nil }
            XCTAssertEqual(hits, [.grab])
            XCTAssertFalse(blocked)
            XCTAssertEqual(w.dummy.health, 138, accuracy: 0.01)
            XCTAssertGreaterThan(w.dummy.x, x + 60)
            run(&w, 120)
            XCTAssertEqual(w.dummy.state, .standing)
            XCTAssertEqual(w.dummy.y, 0)
        }
    }

    func testHoldingAwayThrowsBehindEvenOutOfTheCorner() {
        for corner in [false, true] {
            var w = upClose()
            if corner { run(&w, 240, Controls(stick: Vec2(1, 0))); run(&w, 10) }
            run(&w, 3, Controls(grab: true))
            run(&w, 50, Controls(stick: Vec2(-1, 0)))
            XCTAssertLessThan(w.dummy.x, w.player.x, "corner \(corner)")
            run(&w, 100)
            XCTAssertEqual(w.dummy.facing, 1)
            XCTAssertEqual(w.player.facing, -1)
        }
    }

    func testThrowMissesFromFarAwayAndCanBePunished() {
        var w = World()
        run(&w, 3, Controls(grab: true))
        run(&w, 22, Controls(stick: Vec2(-1, 0), jump: true)) { XCTAssertEqual($0.player.state, .attack); XCTAssertNil($0.hitEvent) }
        XCTAssertEqual(w.dummy.health, 150)
    }

    func testThrowNeverWorksInTheMiddleOfACombo() {
        var w = upClose()
        run(&w, 3, Controls(kick: true))
        for _ in 0..<20 where w.hitEvent == nil { run(&w, 1) }
        XCTAssertEqual(w.dummy.state, .reacting(.flinchHigh))
        run(&w, 24, Controls(grab: true)) { XCTAssertNotEqual($0.dummy.state, .held) }
    }

    /// Runs until Fume has grabbed Hush.
    private func grabbed() -> World {
        var w = World(mode: .attacks)
        for _ in 0..<1500 where w.player.state != .held { run(&w, 1, Controls(block: true)) }
        XCTAssertEqual(w.player.state, .held, "blocking doesn't stop a throw")
        return w
    }

    func testFumesThrowHurts() {
        var w = grabbed()
        let health = w.player.health
        run(&w, 50)
        XCTAssertEqual(w.player.health, health - 12, accuracy: 0.01)
        run(&w, 90, Controls(block: true)) { XCTAssertGreaterThanOrEqual($0.player.y, 0) }
        XCTAssertTrue(w.player.grounded)
        XCTAssertEqual(w.player.y, 0)
    }

    func testPressingThrowInTimeBreaksFree() {
        for (wait, free) in [(3, true), (12, true), (24, false)] {
            var w = grabbed()
            let health = w.player.health
            run(&w, wait)
            var escaped = false
            run(&w, 3, Controls(grab: true)) { escaped = escaped || $0.escapeEvent }
            run(&w, 25) { escaped = escaped || $0.escapeEvent }
            XCTAssertEqual(escaped, free)
            XCTAssertEqual(w.player.health == health, free)
            XCTAssertEqual(w.player.y == 0 || !w.player.grounded, true)
        }
    }

    func testJumpingRollingAndHittingFirstBeatFumesThrow() {
        for c in [Controls(jump: true), Controls(stick: Vec2(-1, -1)), Controls(punch: true)] {
            var w = World(mode: .attacks), tried = 0
            for _ in 0..<2500 {
                var now = Controls(block: true)
                if case .attacking(.grab) = w.dummy.state, w.dummy.attackTime > 0.2 {
                    now = w.dummy.attackTime < 0.38 && c.jump ? Controls() : c
                    tried += 1
                }
                run(&w, 1, now)
                XCTAssertNotEqual(w.player.state, .held, "\(c)")
            }
            XCTAssertGreaterThan(tried, 0)
        }
    }

    // MARK: Specials

    func testDirectionPicksTheSpecial() {
        for (stick, kind) in [(Vec2.zero, AttackKind.flashCut), (Vec2(1, 0), .flashCut), (Vec2(-1, 0), .flashCut), (up, .risingArc), (Vec2(1, 1), .risingArc)] {
            var w = World(), got: AttackKind?
            run(&w, 6, Controls(stick: stick, special: true)) { got = $0.events.attacked ?? got }
            XCTAssertEqual(got, kind)
        }
        var w = World()
        run(&w, 6, Controls(stick: down, special: true))
        XCTAssertEqual(w.player.state, .afterimage)
    }

    func testRisingArcWorksWithSloppyTiming() {
        // Up first, by up to about a tenth of a second.
        for early in 0...7 {
            var w = World(), got: AttackKind?
            run(&w, early, Controls(stick: up))
            run(&w, 4, Controls(stick: up, special: true)) { got = $0.events.attacked ?? got }
            XCTAssertEqual(got, .risingArc, "\(early)")
        }
    }

    func testFlashCutCrossesTheArenaAndPassesThrough() {
        var w = World()
        run(&w, 3, Controls(special: true))
        XCTAssertEqual(w.player.vx, 0, "winds up first, so it can be seen coming")
        var hits = 0
        run(&w, 45) { if $0.hitEvent == .flashCut { hits += 1 } }
        XCTAssertGreaterThan(w.player.x, 440)
        XCTAssertEqual(hits, 1, "reaches Fume from the starting positions")
        hits = 0
        w = World()
        run(&w, 20, Controls(stick: Vec2(1, 0)))
        run(&w, 3, Controls(special: true))
        run(&w, 45) { if $0.hitEvent == .flashCut { hits += 1 } }
        XCTAssertEqual(hits, 1)
        XCTAssertGreaterThan(w.player.x, w.dummy.x, "ends up behind him")
    }

    func testFlashCutStopsWhenBlockedAndIsPunishable() {
        var w = World(mode: .blocksHigh)
        run(&w, 20, Controls(stick: Vec2(1, 0)))
        run(&w, 3, Controls(special: true))
        for _ in 0..<40 where w.blockEvent == nil { run(&w, 1) }
        XCTAssertEqual(w.blockEvent, .flashCut)
        run(&w, 17)     // Fume can act again after the block
        XCTAssertEqual(w.dummy.state, .standing)
        XCTAssertEqual(w.player.state, .attack, "Hush is still stuck")
        run(&w, 40)
        XCTAssertLessThan(w.player.x, w.dummy.x)
    }

    func testFlashCutInTheCornerStaysInside() {
        var w = upClose()
        run(&w, 240, Controls(stick: Vec2(1, 0)))
        run(&w, 3, Controls(special: true))
        run(&w, 90) { XCTAssertLessThanOrEqual($0.player.x, $0.stage.right - 20 + 0.01) }
        XCTAssertGreaterThanOrEqual(abs(w.player.x - w.dummy.x), 61)
    }

    func testRisingArcLaunchesAndAlwaysLeavesAnOpening() {
        var w = upClose()
        run(&w, 3, Controls(stick: up, special: true))
        var hits: [AttackKind] = [], landed = false
        for _ in 0..<80 where !landed { run(&w, 1) ; if let h = w.hitEvent { hits.append(h) }; landed = w.events.landed }
        XCTAssertEqual(hits, [.risingArc])
        XCTAssertTrue(landed)
        run(&w, 10, Controls(punch: true)) { XCTAssertNil($0.events.attacked) }
    }

    func testRisingArcCannotBeHitOnTheWayUp() {
        var w = World(mode: .attacks), beaten = 0
        for _ in 0..<2500 {
            var c = Controls(block: true)
            if case .attacking(let k) = w.dummy.state, w.dummy.attackTime > k.data(by: .fume).startup - 0.04, w.dummy.attackTime < k.data(by: .fume).startup { c = Controls(stick: up, special: true) }
            run(&w, 1, c)
            XCTAssertNil(w.hurtEvent)
            if w.hitEvent == .risingArc { beaten += 1 }
        }
        XCTAssertGreaterThan(beaten, 2)
    }

    func testAfterimageFoolsAttacksButNotThrows() {
        var fooled: Set<String> = [], held = false
        var w = World(mode: .attacks)
        for _ in 0..<3000 {
            var c = Controls(block: true)
            if case .attacking(let k) = w.dummy.state, w.dummy.attackTime > k.data(by: .fume).startup - 0.15, w.dummy.attackTime < k.data(by: .fume).startup { c = Controls(stick: down, special: true) }
            let x = w.player.x, foe = w.dummy.x
            run(&w, 1, c)
            XCTAssertTrue(w.hurtEvent == nil || w.hurtEvent == .grab)
            if let k = w.dodgeEvent {
                fooled.insert("\(k)")
                if foe > 180 && foe < 660 { XCTAssertLessThan((w.player.x - foe) * (x - foe), 0, "appears on the other side") }
                XCTAssertGreaterThan(abs(w.player.x - w.dummy.x), 55)
            }
            held = held || w.player.state == .held
        }
        XCTAssertEqual(fooled, ["high", "low"])
        XCTAssertTrue(held)
    }

    func testAfterimageSetsUpAPunish() {
        var w = World(mode: .attacks)
        for _ in 0..<600 where w.dodgeEvent == nil {
            var c = Controls()
            if case .attacking(let k) = w.dummy.state, w.dummy.attackTime > k.data(by: .fume).startup - 0.15 { c = Controls(stick: down, special: true) }
            run(&w, 1, c)
        }
        XCTAssertNotNil(w.dodgeEvent)
        run(&w, 8)      // an eighth of a second to notice
        var hits: [AttackKind] = []
        for _ in 0..<3 { run(&w, 3, Controls(punch: true)) { if let h = $0.hitEvent { hits.append(h) } }; run(&w, 6) { if let h = $0.hitEvent { hits.append(h) } } }
        XCTAssertEqual(hits.first, .jab)
    }

    func testAfterimageWithNoAttackLeavesAnOpening() {
        var w = World()
        run(&w, 3, Controls(stick: down, special: true))
        run(&w, 27)
        XCTAssertFalse(w.player.fading)
        run(&w, 12, Controls(stick: Vec2(1, 0), punch: true, block: true)) { XCTAssertEqual($0.player.state, .afterimage) }
    }

    func testPunchesAndHighKickCancelIntoSpecialsOnlyOnHit() {
        for (mode, combos) in [(PracticeMode.stands, true), (.blocksHigh, false)] {
            var w = upClose(mode)
            var hits: [AttackKind] = []
            run(&w, 3, Controls(punch: true)) { if let h = $0.hitEvent { hits.append(h) } }
            run(&w, 5) { if let h = $0.hitEvent { hits.append(h) } }
            run(&w, 3, Controls(special: true)) { if let h = $0.hitEvent { hits.append(h) } }
            run(&w, 30) { if let h = $0.hitEvent { hits.append(h) } }
            XCTAssertEqual(hits, combos ? [.jab, .flashCut] : [])
            if combos { XCTAssertEqual(w.dummy.combo, 2) }
        }
    }

    // MARK: Everything together

    /// Random play with every button. Nothing may last forever, leave the arena or get stuck.
    private func randomPlay(_ mode: PracticeMode, seed start: UInt64) {
        var seed = start
        func roll(_ n: UInt64) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int((seed >> 33) % n) }
        var longest = 0, stuck = 0, last = MoveState.idle, lastDummy = TrainingDummy.State.standing, stuckDummy = 0
        for _ in 0..<12 {
            var w = World(mode: mode)
            let count = w.layers().count
            for _ in 0..<250 {
                let sticks = [Vec2(1, 0), Vec2(1, 0), .zero, down, up, Vec2(1, 1), Vec2(-1, 0), Vec2(-1, 1), Vec2(1, -1)]
                let b = roll(7)
                let c = Controls(stick: sticks[roll(9)], jump: b == 0, dash: b == 1, punch: b == 2, kick: b == 3, block: b == 4, special: b == 5, grab: b == 6)
                run(&w, 2 + roll(5), c) {
                    longest = max(longest, $0.dummy.combo)
                    XCTAssertTrue($0.player.x >= $0.stage.left && $0.player.x <= $0.stage.right && $0.player.y >= 0 && $0.player.y < 330)
                    XCTAssertTrue($0.dummy.x >= $0.stage.left && $0.dummy.x <= $0.stage.right && $0.dummy.y >= 0 && $0.dummy.y < 200)
                    let s = $0.player.state, d = $0.dummy.state
                    stuck = s == last && [.attack, .held, .holding, .hurt, .knocked, .down, .afterimage, .windup].contains(s) ? stuck + 1 : 0
                    stuckDummy = d == lastDummy && d != .standing ? stuckDummy + 1 : 0
                    last = s; lastDummy = d
                    // A new attack or hit restarts the count, so only a real freeze is caught.
                    if $0.events.attacked != nil || $0.hurtEvent != nil || $0.hitEvent != nil { stuck = 0 }
                    if $0.hurtEvent != nil || $0.hitEvent != nil || $0.blockEvent != nil { stuckDummy = 0 }
                    XCTAssertLessThan(stuck, 110, "\(s)"); XCTAssertLessThan(stuckDummy, 110, "\(d)")
                }
                XCTAssertEqual(w.layers().count, count)
            }
        }
        XCTAssertLessThanOrEqual(longest, TrainingDummy.maxCombo + TrainingDummy.maxAirHits + 1)
    }
    func testRandomPlayAgainstAttacks() { randomPlay(.attacks, seed: 11) }
    func testRandomPlayAgainstStanding() { randomPlay(.stands, seed: 23) }
    func testRandomPlayAgainstBlocking() { randomPlay(.blocksHigh, seed: 5) }
}
