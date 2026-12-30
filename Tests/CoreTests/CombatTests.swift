import XCTest
@testable import Core

final class CombatTests: XCTestCase {
    private func run(_ w: inout World, _ frames: Int, _ c: Controls = Controls(), each: (World) -> Void = { _ in }) {
        for _ in 0..<frames { w.advance(1.0 / 60, c); each(w) }
    }
    /// Hush standing right next to Fume.
    private func upClose() -> World {
        var w = World()
        run(&w, 45, Controls(stick: Vec2(1, 0)))
        run(&w, 20)
        return w
    }
    /// Taps a button every few frames and lists the attacks that landed.
    private func mash(_ w: inout World, taps: Int, _ c: Controls, stick: Vec2 = .zero) -> [AttackKind] {
        var hits: [AttackKind] = []
        for _ in 0..<taps {
            run(&w, 4, c) { if let h = $0.hitEvent { hits.append(h) } }
            run(&w, 5, Controls(stick: stick)) { if let h = $0.hitEvent { hits.append(h) } }
        }
        run(&w, 30, Controls(stick: stick)) { if let h = $0.hitEvent { hits.append(h) } }
        return hits
    }

    func testPunchComboEndsInSlash() {
        var w = upClose()
        let x = w.dummy.x
        XCTAssertEqual(mash(&w, taps: 4, Controls(punch: true)).prefix(3), [.jab, .cross, .slash])
        XCTAssertGreaterThan(w.dummy.x, x + 60)
    }

    func testKickCanEndTheComboEarly() {
        var w = upClose()
        XCTAssertEqual(mash(&w, taps: 1, Controls(punch: true)), [.jab])
        w = upClose()
        var hits: [AttackKind] = []
        run(&w, 4, Controls(punch: true)) { if let h = $0.hitEvent { hits.append(h) } }
        run(&w, 40, Controls(kick: true)) { if let h = $0.hitEvent { hits.append(h) } }
        XCTAssertEqual(hits, [.jab, .highKick])
        XCTAssertEqual(w.dummy.combo, 2)
    }

    func testMissingNeverChainsAndLeavesAnOpening() {
        var w = World()
        var kinds: [AttackKind] = []
        for _ in 0..<8 {
            run(&w, 4, Controls(punch: true)) { if let k = $0.events.attacked { kinds.append(k) }; XCTAssertNil($0.hitEvent) }
            run(&w, 4) { if let k = $0.events.attacked { kinds.append(k) } }
        }
        XCTAssertGreaterThan(kinds.count, 1)
        XCTAssertTrue(kinds.allSatisfy { $0 == .jab })
        XCTAssertEqual(w.dummy.health, 150)

        w = World()
        run(&w, 2, Controls(kick: true))
        run(&w, 18, Controls(stick: Vec2(-1, 1), dash: true)) { XCTAssertEqual($0.player.state, .attack, "locked in") }
    }

    func testEachAttackHitsOnce() {
        for (c, expected) in [(Controls(kick: true), AttackKind.highKick), (Controls(stick: Vec2(0, -1), kick: true), .sweep),
                              (Controls(stick: Vec2(0, -1), punch: true), .uppercut)] {
            var w = upClose()
            if c.stick.y < 0 { run(&w, 6, Controls(stick: c.stick)) }
            var hits: [AttackKind] = []
            run(&w, 60, c) { if let h = $0.hitEvent { hits.append(h) } }
            XCTAssertEqual(hits, [expected])
            XCTAssertEqual(w.dummy.combo, 1)
        }
    }

    func testAirAttacksHitOncePerJump() {
        for (c, expected) in [(Controls(punch: true), AttackKind.airSlash), (Controls(kick: true), .flyingKick)] {
            var w = World()
            run(&w, 14, Controls(stick: Vec2(1, 0)))
            run(&w, 24, Controls(stick: Vec2(1, 1)))
            var hits: [AttackKind] = [], started = 0
            for _ in 0..<4 {
                run(&w, 3, c) { if let h = $0.hitEvent { hits.append(h) }; if $0.events.attacked != nil && !$0.player.grounded { started += 1 } }
                run(&w, 3) { if let h = $0.hitEvent { hits.append(h) } }
            }
            XCTAssertEqual(started, 1)
            XCTAssertEqual(hits.first, expected)
        }
    }

    func testReactionsAndGettingUp() {
        var w = upClose()
        run(&w, 6, Controls(punch: true))
        XCTAssertEqual(w.dummy.state, .reacting(.flinchHigh))
        run(&w, 60)
        XCTAssertEqual(w.dummy.state, .standing)

        w = upClose()
        run(&w, 6, Controls(stick: Vec2(0, -1)))
        run(&w, 55, Controls(stick: Vec2(0, -1), kick: true))
        XCTAssertEqual(w.dummy.state, .down)
        XCTAssertTrue(w.dummy.canBeHit)
        run(&w, 70)
        XCTAssertEqual(w.dummy.state, .standing)
    }

    /// Lands a sweep and waits until Hush can act again, still holding down.
    private func swept() -> World {
        var w = upClose()
        run(&w, 8, Controls(stick: Vec2(0, -1)))
        run(&w, 3, Controls(stick: Vec2(0, -1), kick: true))
        for _ in 0..<60 where w.hitEvent == nil { run(&w, 1) }
        XCTAssertEqual(w.hitEvent, .sweep)
        for _ in 0..<60 where w.dummy.state != .down { run(&w, 1, Controls(stick: Vec2(0, -1))); XCTAssertEqual(w.dummy.y, 0, "drops, never lifts off") }
        XCTAssertNil(w.player.attack)
        XCTAssertEqual(w.dummy.state, .down)
        return w
    }

    func testEveryGroundAttackPunishesAKnockdown() {
        for (c, expected) in [(Controls(punch: true), AttackKind.jab), (Controls(kick: true), .highKick),
                              (Controls(stick: Vec2(0, -1), punch: true), .uppercut), (Controls(stick: Vec2(0, -1), kick: true), .sweep)] {
            var w = swept()
            // Even with a slow reaction of about a fifth of a second.
            run(&w, 12, Controls(stick: c.stick))
            let health = w.dummy.health
            var hits: [AttackKind] = []
            run(&w, 3, c) { if let h = $0.hitEvent { hits.append(h) } }
            for _ in 0..<30 where hits.isEmpty { run(&w, 1, Controls(stick: c.stick)) { if let h = $0.hitEvent { hits.append(h) } } }
            run(&w, 6, Controls(stick: c.stick))
            XCTAssertEqual(hits, [expected])
            XCTAssertLessThan(w.dummy.health, health)
            XCTAssertEqual(w.dummy.combo, 2)
            XCTAssertEqual(w.dummy.state, .reacting(expected == .sweep ? .flinchLow : .flinchHigh))
            XCTAssertEqual(w.dummy.y, 0)
        }
    }

    func testPunchComboAfterASweepPutsHimBackOnHisFeet() {
        var w = swept()
        XCTAssertEqual(mash(&w, taps: 4, Controls(punch: true)), [.jab, .cross, .slash])      // the first tap stands up
        XCTAssertEqual(w.dummy.combo, 4)
        run(&w, 40) { XCTAssertNotEqual($0.dummy.state, .down) }
        XCTAssertEqual(w.dummy.state, .standing)
    }

    func testQuickHitCatchesHimWhileStillFalling() {
        var w = upClose()
        run(&w, 8, Controls(stick: Vec2(0, -1)))
        run(&w, 3, Controls(stick: Vec2(0, -1), kick: true))
        for _ in 0..<60 where w.hitEvent == nil { run(&w, 1) }
        var before = w.dummy.state, caught = false
        for i in 0..<40 {
            run(&w, 1, Controls(punch: i % 4 < 2))
            if w.hitEvent == .jab { caught = before == .reacting(.knockdown); break }
            before = w.dummy.state
        }
        XCTAssertTrue(caught)
        XCTAssertEqual(w.dummy.state, .reacting(.flinchHigh))
    }

    /// The way people really play: down stays held, or is let go early or late, while mashing either button.
    func testAnyFollowUpToASweepFlinchesAndNeverLaunches() {
        for letGo in [0, 10, 25, 45, 1000] {
            for side in [0.0, 1, -1] {
                for punching in [true, false] {
                    for rhythm in [7, 9, 12, 16] {
                        var w = upClose()
                        run(&w, 8, Controls(stick: Vec2(0, -1)))
                        run(&w, 3, Controls(stick: Vec2(0, -1), kick: true))
                        var hits = 0
                        for i in 0..<90 where hits < 2 {
                            let stick = i < letGo ? Vec2(i < 3 ? 0 : side * 0.3, -1) : .zero
                            let press = i > 6 && i % rhythm < 3
                            run(&w, 1, Controls(stick: stick, punch: press && punching, kick: press && !punching))
                            if w.hitEvent != nil { hits += 1 }
                            XCTAssertEqual(w.dummy.y, 0)
                        }
                        XCTAssertEqual(hits, 2)
                        switch w.dummy.state {
                        case .reacting(.flinchHigh), .reacting(.flinchLow): break
                        default: XCTFail("\(w.dummy.state) letGo \(letGo) side \(side) punching \(punching) rhythm \(rhythm)")
                        }
                    }
                }
            }
        }
    }

    func testLowKickNeverPopsHimHigher() {
        var w = launched()
        var top = 0.0, swept = false
        for i in 0..<80 {
            let y = w.dummy.y
            run(&w, 1, Controls(stick: Vec2(0, -1), kick: i % 8 < 3))
            if w.hitEvent == .sweep && w.dummy.state == .airborne { swept = true; top = y }
            if swept { XCTAssertLessThanOrEqual(w.dummy.y, top + 0.01) }
        }
    }

    func testLeftAloneHeLiesDownThenGetsUp() {
        var w = swept()
        run(&w, 30) { XCTAssertEqual($0.dummy.state, .down) }
        run(&w, 20)
        XCTAssertEqual(w.dummy.state, .gettingUp)
        run(&w, 25)
        XCTAssertEqual(w.dummy.state, .standing)
    }

    func testAirAttackHitsHimOnTheFloor() {
        var w = swept()
        run(&w, 6, Controls(stick: Vec2(1, 1)))
        var hit: AttackKind?
        run(&w, 3, Controls(punch: true)) { hit = $0.hitEvent ?? hit }
        run(&w, 25) { hit = $0.hitEvent ?? hit }
        XCTAssertEqual(hit, .airSlash)
    }

    func testKnockoutThenFullHealth() {
        var w = upClose()
        var lowest = 100.0
        for _ in 0..<15 where lowest > 0 {
            for _ in 0..<4 {
                run(&w, 3, Controls(punch: true)) { lowest = min(lowest, $0.dummy.health) }
                run(&w, 6) { lowest = min(lowest, $0.dummy.health) }
            }
            run(&w, 45, Controls(stick: Vec2(1, 0))) { lowest = min(lowest, $0.dummy.health) }
        }
        XCTAssertEqual(lowest, 0)
        run(&w, 200)
        XCTAssertEqual(w.dummy.health, 150)
        XCTAssertEqual(w.dummy.state, .standing)
    }

    func testNothingComboesForeverEvenInTheCorner() {
        // Deterministic random mashing: many different ways of playing, all in the corner.
        var seed: UInt64 = 7
        func roll(_ n: UInt64) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int((seed >> 33) % n) }
        var longest = 0
        for _ in 0..<60 {
            var w = upClose()
            run(&w, 60 * 3, Controls(stick: Vec2(1, 0)))
            for _ in 0..<160 {
                let stick = [Vec2(1, 0), Vec2(1, 0), .zero, Vec2(0, -1), Vec2(0, 1), Vec2(1, 1)][roll(6)]
                let punch = roll(2) == 0
                run(&w, 2 + roll(4), Controls(stick: stick, punch: punch, kick: !punch)) { longest = max(longest, $0.dummy.combo) }
                run(&w, 1 + roll(6), Controls(stick: stick)) { longest = max(longest, $0.dummy.combo) }
            }
        }
        XCTAssertGreaterThanOrEqual(longest, 5)
        XCTAssertLessThanOrEqual(longest, TrainingDummy.maxCombo + TrainingDummy.maxAirHits + 1)
    }

    /// Crouches and lands an uppercut.
    private func launched() -> World {
        var w = upClose()
        run(&w, 8, Controls(stick: Vec2(0, -1)))
        run(&w, 3, Controls(stick: Vec2(0, -1), punch: true))
        for _ in 0..<20 where w.hitEvent == nil { run(&w, 1) }
        XCTAssertEqual(w.hitEvent, .uppercut)
        return w
    }

    func testUppercutThrowsFumeIntoTheAir() {
        var w = launched()
        var top = 0.0
        run(&w, 90) { top = max(top, $0.dummy.y) }
        XCTAssertGreaterThan(top, 100)
        XCTAssertLessThan(top, 140)
        XCTAssertEqual(w.dummy.y, 0)
        run(&w, 60)
        XCTAssertEqual(w.dummy.state, .standing)
    }

    func testHighKickKeepsHimUpAfterAnUppercut() {
        // Works whether the kick is tapped right away or as he comes down.
        for wait in [2, 10, 18, 26] {
            var w = launched()
            run(&w, wait)
            var hits: [AttackKind] = []
            run(&w, 3, Controls(kick: true)) { if let h = $0.hitEvent { hits.append(h) } }
            run(&w, 30) { if let h = $0.hitEvent { hits.append(h) } }
            XCTAssertEqual(hits, [.highKick], "wait \(wait)")
            XCTAssertEqual(w.dummy.combo, 2)
        }
    }

    func testJumpingAfterAnUppercutChasesHim() {
        var w = launched()
        run(&w, 14, Controls(jump: true))
        XCTAssertFalse(w.player.grounded)
        var hits: [AttackKind] = []
        run(&w, 3, Controls(kick: true)) { if let h = $0.hitEvent { hits.append(h) } }
        run(&w, 25) { if let h = $0.hitEvent { hits.append(h) } }
        XCTAssertEqual(hits, [.risingKick])
    }

    func testHighKickLeadsIntoUppercutOrSlash() {
        for (stick, expected) in [(Vec2(0, -1), AttackKind.uppercut), (.zero, .slash)] {
            var w = upClose()
            var hits: [AttackKind] = []
            run(&w, 3, Controls(kick: true)) { if let h = $0.hitEvent { hits.append(h) } }
            run(&w, 8, Controls(stick: stick)) { if let h = $0.hitEvent { hits.append(h) } }
            run(&w, 6, Controls(stick: stick, punch: true)) { if let h = $0.hitEvent { hits.append(h) } }
            run(&w, 25, Controls(stick: stick)) { if let h = $0.hitEvent { hits.append(h) } }
            XCTAssertEqual(hits, [.highKick, expected])
        }
    }

    func testJumpKickDependsOnJumpDirection() {
        for (x, expected) in [(1.0, AttackKind.flyingKick), (0, .risingKick), (-1, .flipKick)] {
            var w = World(), kind: AttackKind?
            run(&w, 10, Controls(stick: Vec2(x, 1)))
            // Pushing the stick another way must not change the kick.
            run(&w, 5, Controls(stick: Vec2(-x, 0), kick: true)) { kind = $0.events.attacked ?? kind }
            XCTAssertEqual(kind, expected)
        }
    }

    func testBackflipKickHitsWhileRetreating() {
        var w = upClose()
        let gap = w.dummy.x - w.player.x
        var hit: AttackKind?
        run(&w, 5, Controls(stick: Vec2(-1, 1)))
        run(&w, 3, Controls(stick: Vec2(-1, 1), kick: true)) { hit = $0.hitEvent ?? hit }
        run(&w, 60) { hit = $0.hitEvent ?? hit }
        XCTAssertEqual(hit, .flipKick)
        XCTAssertGreaterThan(w.dummy.x - w.player.x, gap + 80)
    }

    func testEveryHitPushesHushBackALittle() {
        for (c, kind) in [(Controls(punch: true), AttackKind.jab), (Controls(kick: true), .highKick),
                          (Controls(stick: Vec2(0, -1), punch: true), .uppercut), (Controls(stick: Vec2(0, -1), kick: true), .sweep)] {
            var w = upClose()
            run(&w, 8, Controls(stick: c.stick))
            run(&w, 3, c)
            for _ in 0..<30 where w.hitEvent == nil { run(&w, 1, Controls(stick: c.stick)) }
            XCTAssertEqual(w.hitEvent, kind)
            let x = w.player.x
            run(&w, 30, Controls(stick: c.stick))
            XCTAssertLessThan(w.player.x, x - 3)
            XCTAssertGreaterThan(w.player.x, x - 15)
        }
        var miss = World()
        run(&miss, 40, Controls(punch: true))
        XCTAssertGreaterThanOrEqual(miss.player.x, 250, "no pushback without a hit")
    }

    func testRepeatedJabsAndKicksDriftOutOfReachEvenInTheCorner() {
        for corner in [false, true] {
            for c in [Controls(punch: true), Controls(kick: true)] {
                var w = upClose()
                if corner { run(&w, 240, Controls(stick: Vec2(1, 0))) }
                // Spaced so each press is a fresh attack, without walking forward.
                var inARow = 0, best = 0
                for _ in 0..<20 {
                    var hit = false
                    run(&w, 3, c) { hit = hit || $0.hitEvent != nil }
                    run(&w, 27) { hit = hit || $0.hitEvent != nil }
                    inARow = hit ? inARow + 1 : 0
                    best = max(best, inARow)
                }
                XCTAssertGreaterThanOrEqual(best, 2)
                XCTAssertLessThanOrEqual(best, 4, "corner \(corner)")
            }
        }
    }

    func testFullComboStillConnectsInTheCorner() {
        var w = upClose()
        run(&w, 240, Controls(stick: Vec2(1, 0)))
        XCTAssertEqual(mash(&w, taps: 3, Controls(punch: true)), [.jab, .cross, .slash])
    }

    func testHitsWorkFacingLeft() {
        var w = upClose()
        run(&w, 60, Controls(stick: Vec2(1, 1)))
        run(&w, 10)
        XCTAssertEqual(w.player.facing, -1)
        run(&w, 20, Controls(stick: Vec2(-1, 0)))
        let x = w.dummy.x
        XCTAssertEqual(mash(&w, taps: 1, Controls(kick: true)), [.highKick])
        XCTAssertLessThan(w.dummy.x, x)
    }

    func testDashCanFlowIntoAnAttack() {
        var w = World()
        run(&w, 22, Controls(stick: Vec2(1, 0)))
        run(&w, 4, Controls(stick: Vec2(1, 0), dash: true))
        var hit = false
        run(&w, 25, Controls(stick: Vec2(1, 0), kick: true)) { hit = hit || $0.hitEvent != nil }
        XCTAssertTrue(hit)
    }

    func testPictureStaysDrawableThroughAFight() {
        var w = upClose()
        let count = w.layers().count
        for i in 0..<1500 {
            w.advance(1.0 / 60, Controls(stick: Vec2(i / 60 % 5 == 4 ? -1 : 1, i / 45 % 4 == 0 ? -1 : (i / 45 % 7 == 1 ? 1 : 0)),
                                         punch: i % 9 < 3, kick: i % 31 < 3))
            let layers = w.layers()
            XCTAssertEqual(layers.count, count)
            XCTAssertTrue(layers.allSatisfy { $0.position.length.isFinite && $0.alpha >= 0 })
        }
    }
}
