import XCTest
@testable import Core

final class GrabTests: XCTestCase {
    private func run(_ w: inout World, _ frames: Int, _ c: Controls = Controls(), each: (World) -> Void = { _ in }) {
        for _ in 0..<frames { w.advance(1.0 / 60, c); each(w) }
    }
    private let pairs = Fighter.allCases.flatMap { a in Fighter.allCases.map { (a, $0) } }

    private func upClose(_ a: Fighter, _ b: Fighter) -> World {
        var w = World(player: a, opponent: b, mode: .blocksHigh)
        run(&w, 90, Controls(stick: Vec2(1, 0)))
        run(&w, 10)
        return w
    }
    /// Just grabbed, with nothing pressed.
    private func holding(_ a: Fighter = .hush, _ b: Fighter = .fume) -> World {
        var w = upClose(a, b)
        run(&w, 3, Controls(grab: true))
        for _ in 0..<20 where w.player.state != .holding { run(&w, 1) }
        XCTAssertEqual(w.player.state, .holding)
        XCTAssertEqual(w.dummy.state, .held)
        return w
    }

    func testPushingForwardOrBackThrowsThatWay() {
        for (a, b) in pairs {
            for side in [1.0, -1] {
                var w = holding(a, b), hits: [AttackKind] = []
                run(&w, 25)
                XCTAssertEqual(w.player.state, .holding, "waits for a choice")
                let x = w.player.x
                run(&w, 4, Controls(stick: Vec2(side, 0))) { if let h = $0.hitEvent { hits.append(h) } }
                run(&w, 40) { if let h = $0.hitEvent { hits.append(h) } }
                XCTAssertEqual(hits, [a.grab], "\(a) \(b)")
                XCTAssertGreaterThan((w.dummy.x - x) * side, 70)
                XCTAssertEqual(w.dummy.health, 150 - a.grab.data.damage, accuracy: 0.01)
            }
        }
    }

    func testStillWalkingInDoesNotThrowByAccident() {
        var w = upClose(.hush, .fume)
        run(&w, 3, Controls(stick: Vec2(1, 0), grab: true))
        run(&w, 40, Controls(stick: Vec2(1, 0)))
        XCTAssertEqual(w.player.state, .holding)
        run(&w, 2)
        var tossed = false
        run(&w, 30, Controls(stick: Vec2(1, 0))) { tossed = tossed || $0.hitEvent == .grab }
        XCTAssertTrue(tossed, "letting go and pushing again does")
    }

    func testDirectionPressedRightAfterGrabCounts() {
        for side in [1.0, -1] {
            var w = upClose(.hush, .fume), tossed = false
            run(&w, 2, Controls(grab: true))
            run(&w, 3, Controls(stick: Vec2(side, 0)))
            run(&w, 40) { tossed = tossed || $0.hitEvent == .grab }
            XCTAssertTrue(tossed)
            XCTAssertEqual(w.dummy.x > w.player.x, side > 0)
        }
    }

    func testJabsThenThrow() {
        for (a, b) in pairs {
            for jabs in 1...3 {
                var w = holding(a, b), hits: [AttackKind] = []
                for _ in 0..<jabs {
                    run(&w, 3, Controls(punch: true)) { if let h = $0.hitEvent { hits.append(h) } }
                    run(&w, a == .hush ? 14 : 19) { if let h = $0.hitEvent { hits.append(h) } }
                }
                run(&w, 30, Controls(stick: Vec2(1, 0))) { if let h = $0.hitEvent { hits.append(h) } }
                XCTAssertEqual(hits, Array(repeating: a.holdJab, count: jabs) + [a.grab], "\(a) \(b)")
                XCTAssertEqual(w.dummy.combo, jabs + 1)
            }
        }
    }

    func testHoldingTooLongMakesYouFlinch() {
        for (a, b) in pairs {
            var w = holding(a, b), waited = 0
            while !w.breakoutEvent && waited < 200 { run(&w, 1); waited += 1 }
            XCTAssertEqual(Double(waited) / 60, a.tuning.gripTime, accuracy: 0.1)
            XCTAssertEqual(w.player.state, .hurt)
            XCTAssertEqual(w.dummy.health, 150)
            XCTAssertEqual(w.dummy.y, 0)
            run(&w, 20, Controls(punch: true)) { XCTAssertNil($0.events.attacked); XCTAssertEqual($0.player.state, .hurt) }
            XCTAssertNotEqual(w.dummy.state, .held, "they're free first")
            run(&w, 30)
            XCTAssertEqual(w.player.state, .idle)
            XCTAssertGreaterThanOrEqual(abs(w.dummy.x - w.player.x), w.dummy.obstacle.halfWidth + a.tuning.halfWidth - 0.1)
        }
    }

    func testJabbingTooMuchBreaksTheGripSooner() {
        for (a, b) in pairs {
            var w = holding(a, b), jabs = 0, frames = 0, frozen = 0
            while !w.breakoutEvent && frames < 200 {
                run(&w, 1, Controls(punch: frames % 6 < 3))
                if w.hitEvent == a.holdJab { jabs += 1; frozen += Int(a.holdJab.data.freeze * 60) }
                XCTAssertNotEqual(w.hitEvent, a.grab)
                frames += 1
            }
            XCTAssertTrue(w.breakoutEvent)
            XCTAssertEqual(w.player.state, .hurt)
            XCTAssertTrue((3...4).contains(jabs), "\(a): \(jabs)")
            XCTAssertLessThan(Double(frames - frozen) / 60, a.tuning.gripTime - 0.2)
        }
    }

    func testTheOpponentFollowsTheSameRules() {
        for (a, b) in pairs {
            var w = World(player: a, opponent: b, mode: .attacks)
            var grabs = 0, broke = 0, thrownFrom: Set<Int> = [], jabbed = 0, was = MoveState.idle, side = 0.0
            for _ in 0..<9000 {
                // Blocks everything but throws.
                var c = Controls(block: true)
                if case .attacking(.low) = w.dummy.state { c.stick = Vec2(0, -1) }
                run(&w, 1, c)
                if was != .held && w.player.state == .held { grabs += 1; side = w.dummy.facing }
                if w.hurtEvent == .grab && w.player.state == .held { jabbed += 1 }
                if was == .held && w.player.state == .knocked { thrownFrom.insert(Int(w.dummy.facing * side)) }
                if w.breakoutEvent {
                    broke += 1
                    XCTAssertEqual(w.dummy.state, .reacting(.flinchHigh))
                    XCTAssertEqual(w.player.y, 0)
                }
                was = w.player.state
            }
            XCTAssertGreaterThan(broke, 0, "\(a) \(b)")
            XCTAssertGreaterThan(jabbed, 0)
            XCTAssertEqual(thrownFrom, [1, -1], "both directions")
            XCTAssertEqual(broke, grabs / 4, accuracy: 1, "only the greedy one in four loses its grip")
        }
    }

    func testBreakingOutLetsYouHitBack() {
        var w = World(mode: .attacks)
        for _ in 0..<9000 where !w.breakoutEvent { run(&w, 1, Controls(stick: Vec2(0, w.dummy.state == .attacking(.low) ? -1 : 0), block: true)) }
        XCTAssertTrue(w.breakoutEvent)
        run(&w, 12)
        var hit = false
        run(&w, 14, Controls(stick: Vec2(w.player.facing, 0), punch: true)) { hit = hit || $0.hitEvent != nil }
        XCTAssertTrue(hit)
    }

    func testJabsNeverKnockOut() {
        var w = holding()
        for _ in 0..<60 { w = { var v = w; v.advance(1.0 / 60, Controls(punch: true)); return v }() }
        var d = TrainingDummy(.fume)
        for _ in 0..<60 { d.takeHeldJab(4) }
        XCTAssertEqual(d.health, 1)
        var p = FighterBody(.hush, x: 200, facing: 1)
        for _ in 0..<60 { p.takeHeldJab(4) }
        XCTAssertEqual(p.health, 1)
    }

    func testGrabsInTheCornerStayInside() {
        for (a, b) in pairs {
            for side in [1.0, -1] {
                var w = upClose(a, b)
                run(&w, 330, Controls(stick: Vec2(1, 0)))
                run(&w, 3)
                run(&w, 3, Controls(grab: true))
                run(&w, 20)
                run(&w, 100, Controls(stick: Vec2(side, 0))) {
                    XCTAssertTrue($0.dummy.x > $0.stage.left && $0.dummy.x < $0.stage.right)
                    XCTAssertTrue($0.player.x > $0.stage.left && $0.player.x < $0.stage.right)
                }
                XCTAssertEqual(w.dummy.health, 150 - a.grab.data.damage, accuracy: 0.01)
            }
        }
    }
}
