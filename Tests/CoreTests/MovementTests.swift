import XCTest
@testable import Core

final class MovementTests: XCTestCase {
    private func run(_ w: inout World, _ seconds: Double, stick: Vec2 = .zero, jump: Bool = false, dash: Bool = false,
                     each: (World) -> Void = { _ in }) {
        for _ in 0..<Int((seconds * 60).rounded()) {
            w.advance(1.0 / 60, Controls(stick: stick, jump: jump, dash: dash))
            each(w)
        }
    }

    func testRunsForwardFasterThanBackward() {
        var a = World(), b = World()
        run(&a, 0.3, stick: Vec2(1, 0))
        run(&b, 0.3, stick: Vec2(-1, 0))
        XCTAssertEqual(a.player.vx, a.player.tuning.forwardSpeed, accuracy: 1)
        XCTAssertEqual(b.player.vx, -b.player.tuning.backwardSpeed, accuracy: 1)
    }

    func testStopsQuickly() {
        var w = World()
        run(&w, 0.3, stick: Vec2(1, 0))
        let x = w.player.x
        run(&w, 0.2)
        XCTAssertEqual(w.player.vx, 0)
        XCTAssertLessThan(w.player.x - x, 25)
    }

    func testRunningPushesTheDummySlowlyUntilTheWall() {
        var w = World()
        run(&w, 1.2, stick: Vec2(1, 0))
        let gap = w.dummy.obstacle.halfWidth + w.player.tuning.halfWidth
        let from = w.dummy.x
        XCTAssertGreaterThan(from, 545)
        run(&w, 0.5, stick: Vec2(1, 0)) { XCTAssertEqual($0.dummy.x - $0.player.x, gap, accuracy: 0.01) }
        XCTAssertEqual(w.dummy.x - from, w.dummy.obstacle.pushSpeed * 0.5, accuracy: 2)

        let stopped = w.dummy.x
        run(&w, 0.5)
        XCTAssertLessThan(w.dummy.x - stopped, 4, "stops when the player stops")

        run(&w, 4, stick: Vec2(1, 0))
        XCTAssertEqual(w.dummy.x, w.stage.right - w.dummy.obstacle.halfWidth, accuracy: 0.01)
        XCTAssertEqual(w.player.vx, 0, accuracy: 0.01)
        XCTAssertEqual(w.dummy.x - w.player.x, gap, accuracy: 0.01)
    }

    func testPushingWorksTowardTheLeftToo() {
        var w = World()
        run(&w, 1, stick: Vec2(1, 0))
        run(&w, 1.1, stick: Vec2(1, 1))
        run(&w, 0.2)
        XCTAssertGreaterThan(w.player.x, w.dummy.x)
        let from = w.dummy.x
        run(&w, 1, stick: Vec2(-1, 0))
        XCTAssertLessThan(w.dummy.x, from - 60)
    }

    func testBackingAwayDoesNotDragTheDummy() {
        var w = World()
        run(&w, 1, stick: Vec2(1, 0))
        let from = w.dummy.x
        run(&w, 0.5, stick: Vec2(-1, 0))
        XCTAssertEqual(w.dummy.x, from, accuracy: 2, "only the last bit of braking carries over")
    }

    func testDashingAndRollingIntoTheDummyNeverPassesThrough() {
        for down in [0.0, -1.0] {
            var w = World()
            for i in 0..<400 {
                run(&w, 1.0 / 60, stick: Vec2(1, i % 40 < 20 ? down : 0), dash: i % 30 < 4)
                XCTAssertLessThan(w.player.x, w.dummy.x)
                XCTAssertLessThanOrEqual(w.dummy.x, w.stage.right - w.dummy.obstacle.halfWidth)
            }
        }
    }

    func testAirDashWorksOnceThenComesBackAfterLanding() {
        var w = World()
        func jumpAndMash() -> Int {
            var dashes = 0
            run(&w, 0.15, stick: Vec2(0, 1))
            for _ in 0..<4 {
                run(&w, 0.05, stick: Vec2(-1, 0), dash: true) { if $0.events.dashed && !$0.player.grounded { dashes += 1 } }
                run(&w, 0.05) { if $0.events.dashed { dashes += 1 } }
            }
            run(&w, 1)
            return dashes
        }
        XCTAssertEqual(jumpAndMash(), 1)
        XCTAssertEqual(jumpAndMash(), 1)
    }

    func testAirDashIsFlatAndSetsTheNewDirection() {
        var w = World()
        run(&w, 0.2, stick: Vec2(1, 1))
        XCTAssertGreaterThan(w.player.vx, 0)
        run(&w, 0.034, stick: Vec2(-1, 0), dash: true)
        let y = w.player.y
        run(&w, 0.08, stick: Vec2(1, 0)) { XCTAssertEqual($0.player.y, y); XCTAssertLessThan($0.player.vx, -700) }
        run(&w, 0.1, stick: Vec2(1, 0))
        XCTAssertEqual(w.player.vx, -w.player.tuning.airDashExitSpeed, "locked again after the dash")
    }

    func testOnlyHushHasTheAirDash() {
        XCTAssertEqual(MovementTuning().airDashes, 0)
        XCTAssertEqual(MovementTuning.hush.airDashes, 1)
        var body = FighterBody(tuning: MovementTuning(), x: 300, facing: 1)
        var nobody: Obstacle?
        _ = body.step(MoveInput(jumpPressed: true), dt: World.tick, stage: .vatWorks, obstacle: &nobody)
        for _ in 0..<20 { _ = body.step(MoveInput(), dt: World.tick, stage: .vatWorks, obstacle: &nobody) }
        XCTAssertFalse(body.grounded)
        XCTAssertFalse(body.step(MoveInput(dashPressed: true), dt: World.tick, stage: .vatWorks, obstacle: &nobody).dashed)
    }

    func testWallsHoldFromEverySpeed() {
        var w = World()
        for i in 0..<60 {
            run(&w, 0.12, stick: Vec2(-1, i % 5 == 0 ? 0.9 : 0), dash: i % 2 == 0)
            XCTAssertGreaterThanOrEqual(w.player.x, w.stage.left + w.player.tuning.halfWidth)
        }
        XCTAssertEqual(w.player.x, w.stage.left + w.player.tuning.halfWidth, accuracy: 0.01)
    }

    func testJumpClearsDummyAndTurnsToFace() {
        var w = World()
        run(&w, 0.4, stick: Vec2(1, 0))
        run(&w, 0.9, stick: Vec2(1, 0), jump: true)
        XCTAssertGreaterThan(w.player.x, w.dummy.x)
        XCTAssertTrue(w.player.grounded)
        XCTAssertEqual(w.player.facing, -1)
    }

    func testEveryJumpIsTheSameHeightAndStaysOnScreen() {
        var tap = World(), hold = World()
        var tapTop = 0.0, holdTop = 0.0
        run(&tap, 0.05, jump: true) { tapTop = max(tapTop, $0.player.y) }
        run(&tap, 0.9, stick: Vec2(0, -1)) { tapTop = max(tapTop, $0.player.y) }
        run(&hold, 0.9, jump: true) { holdTop = max(holdTop, $0.player.y) }
        XCTAssertEqual(tapTop, holdTop, accuracy: 0.001)
        XCTAssertGreaterThan(holdTop, hold.dummy.obstacle.height + 30)
        XCTAssertLessThan(holdTop + 90 * HushArt.scale, World.floor)
    }

    func testJumpDirectionIsLockedUntilLanding() {
        for (takeoff, direction) in [(Vec2(-1, 1), -1.0), (Vec2(0, 1), 0), (Vec2(1, 1), 1)] {
            for later in [Vec2(-1, 0), Vec2(1, 0), Vec2(0, -1), Vec2(1, -1), .zero] {
                var w = World()
                run(&w, 0.1, stick: takeoff)
                XCTAssertFalse(w.player.grounded)
                let vx = w.player.vx
                XCTAssertEqual(vx == 0 ? 0 : (vx > 0 ? 1 : -1), direction)
                run(&w, 0.5, stick: later) {
                    if !$0.player.grounded && $0.player.x > 99 { XCTAssertEqual($0.player.vx, vx) }
                }
            }
        }
    }

    func testRunningThenJumpingStraightUpGoesStraightUp() {
        var w = World()
        run(&w, 0.2, stick: Vec2(1, 0))
        run(&w, 0.1, stick: Vec2(0, 1))
        XCTAssertFalse(w.player.grounded)
        XCTAssertEqual(w.player.vx, 0)
    }

    func testSloppyDiagonalThatTouchesUpFirstStillJumpsForward() {
        var w = World()
        run(&w, 0.017, stick: Vec2(0, 1))
        run(&w, 0.1, stick: Vec2(0.7, 0.7))
        XCTAssertGreaterThan(w.player.vx, 100)
    }

    func testCloseJumpCrossesOverTheDummy() {
        var w = World()
        run(&w, 1.5, stick: Vec2(1, 0))
        run(&w, 1, stick: Vec2(1, 1))
        XCTAssertGreaterThan(w.player.x, w.dummy.x)
    }

    func testStickHasExactlyEightDirections() {
        for degrees in stride(from: 0.0, to: 360, by: 1) {
            var s = EightWayStick()
            s.update(Vec2(1, 0).rotated(degrees))
            XCTAssertEqual(s.direction, Int((degrees / 45).rounded()) % 8, "\(degrees)")
        }
        var s = EightWayStick()
        s.update(Vec2(0.2, 0.1))
        XCTAssertNil(s.direction)
        // A thumb wobbling on the line between two directions doesn't flicker.
        s.update(Vec2(1, 0))
        for d in [21.0, 24, 21, 25] { s.update(Vec2(1, 0).rotated(d)); XCTAssertEqual(s.direction, 0) }
        for d in [-21.0, -24, -26] { s.update(Vec2(1, 0).rotated(d)); XCTAssertEqual(s.direction, 0) }
    }

    func testDownDiagonalsRollThatWayAndLockIn() {
        for side in [-1.0, 1] {
            var w = World()
            run(&w, 0.1, stick: Vec2(side, -1))
            XCTAssertEqual(w.player.state, .roll)
            run(&w, 0.2, stick: Vec2(-side, 0), jump: true, dash: true) { XCTAssertEqual($0.player.state, .roll) }
            XCTAssertGreaterThan((w.player.x - 250) * side, 100)
        }
    }

    func testHoldingTheDiagonalRollsOnce() {
        var w = World()
        var rolls = 0
        run(&w, 1.5, stick: Vec2(-1, -1)) { if $0.events.rolled { rolls += 1 } }
        XCTAssertEqual(rolls, 1)
        XCTAssertEqual(w.player.state, .crouch)
    }

    func testSweepingThroughTheDiagonalToDownOnlyCrouches() {
        var w = World()
        run(&w, 0.2, stick: Vec2(1, 0))
        run(&w, 0.017, stick: Vec2(1, -1))
        run(&w, 0.4, stick: Vec2(0, -1)) { XCTAssertFalse($0.events.rolled) }
        XCTAssertEqual(w.player.state, .crouch)
    }

    func testHoldingJumpDoesNotBounceButEarlyPressCounts() {
        var held = World()
        run(&held, 2, jump: true)
        XCTAssertTrue(held.player.grounded)

        var w = World()
        run(&w, 0.05, jump: true)
        while w.player.vy > -1 || w.player.y > 25 { run(&w, 1.0 / 60) }
        var jumpedAgain = false
        run(&w, 0.15, jump: true) { jumpedAgain = jumpedAgain || $0.events.jumped }
        XCTAssertTrue(jumpedAgain)
    }

    func testDashDistanceAndCooldown() {
        var w = World()
        var dashes = 0
        run(&w, 0.05, stick: Vec2(-1, 0), dash: true) { if $0.events.dashed { dashes += 1 } }
        run(&w, 0.3) { if $0.events.dashed { dashes += 1 } }
        XCTAssertEqual(dashes, 1)
        XCTAssertGreaterThan(250 - w.player.x, 100)
        XCTAssertEqual(w.player.facing, 1, "a back dash keeps facing the opponent")
    }

    func testDoubleFlickDashesButSingleAndSlowDoNot() {
        func flicks(gap: Double, second: Double) -> Bool {
            var w = World(), dashed = false
            let see: (World) -> Void = { dashed = dashed || $0.events.dashed }
            run(&w, 0.06, stick: Vec2(1, 0), each: see)
            run(&w, gap, each: see)
            run(&w, 0.1, stick: Vec2(second, 0), each: see)
            return dashed
        }
        XCTAssertTrue(flicks(gap: 0.08, second: 1))
        XCTAssertFalse(flicks(gap: 0.4, second: 1))
        XCTAssertFalse(flicks(gap: 0.08, second: -1))
    }

    func testDiagonalStickJumpsWhileRunning() {
        var w = World()
        run(&w, 0.1, stick: Vec2(0.7, 0.7))
        XCTAssertFalse(w.player.grounded)
        XCTAssertGreaterThan(w.player.vx, 100)
    }

    func testCrouchStopsMovement() {
        var w = World()
        run(&w, 0.4, stick: Vec2(0, -1))
        XCTAssertEqual(w.player.state, .crouch)
        XCTAssertEqual(w.player.vx, 0)
    }

    func testFallingStraightOntoDummySlidesOff() {
        for facing in [-1.0, 1.0] {
            var body = FighterBody(.hush, x: 545, facing: facing)
            body.y = 200
            var dummy: Obstacle? = Obstacle(x: 545, halfWidth: 30, height: 104, pushSpeed: 110)
            var nobody: Obstacle?
            _ = body.step(MoveInput(jumpPressed: true), dt: World.tick, stage: .vatWorks, obstacle: &nobody)
            var biggestHop = 0.0
            for _ in 0..<240 {
                let x = body.x
                _ = body.step(MoveInput(), dt: World.tick, stage: .vatWorks, obstacle: &dummy)
                biggestHop = max(biggestHop, abs(body.x - x))
            }
            XCTAssertGreaterThanOrEqual(abs(body.x - 545), 50 - 0.01)
            XCTAssertLessThan(biggestHop, 9, "slides instead of teleporting")
        }
    }

    func testSameResultAt60And120FramesPerSecond() {
        func play(_ fps: Int) -> FighterBody {
            var w = World()
            for i in 0..<fps * 3 {
                let t = Double(i) / Double(fps)
                w.advance(1 / Double(fps), Controls(stick: Vec2(t < 1.5 ? 1 : -1, 0), jump: t >= 0.5 && t < 0.75, dash: t >= 2 && t < 2.25))
            }
            return w.player
        }
        XCTAssertEqual(play(60).x, play(120).x, accuracy: 0.001)
    }

    func testPictureIsAlwaysDrawable() {
        var w = World()
        let count = w.layers().count
        for i in 0..<900 {
            let a = Double(i)
            w.advance(1.0 / 60, Controls(stick: Vec2(i / 40 % 2 == 0 ? 1 : -1, i / 25 % 4 == 0 ? 1 : (i / 25 % 4 == 2 ? -1 : 0)), dash: i % 50 < 4))
            let layers = w.layers()
            XCTAssertEqual(layers.count, count)
            for l in layers { XCTAssertTrue(l.position.x.isFinite && l.position.y.isFinite && l.alpha >= 0, "frame \(a)") }
            for case .line(let p) in layers.flatMap({ $0.shapes }).flatMap({ $0.path.steps }) {
                XCTAssertTrue(p.length.isFinite && p.length < 400)
            }
        }
    }
}
