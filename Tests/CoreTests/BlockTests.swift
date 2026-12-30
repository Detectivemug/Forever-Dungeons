import XCTest
@testable import Core

final class BlockTests: XCTestCase {
    private func run(_ w: inout World, _ frames: Int, _ c: Controls = Controls(), each: (World) -> Void = { _ in }) {
        for _ in 0..<frames { w.advance(1.0 / 60, c); each(w) }
    }
    private func upClose(_ mode: PracticeMode) -> World {
        var w = World(mode: mode)
        run(&w, 45, Controls(stick: Vec2(1, 0)))
        run(&w, 20)
        return w
    }
    private let down = Vec2(0, -1)

    func testCrouchingAttacksAreLowAndTheRestAreHigh() {
        for k in AttackKind.allCases {
            XCTAssertEqual(k.data.level, k.isThrow || k == .frostbite ? .unblockable : ([.sweep, .uppercut, .liftPunch, .lowBoot, .groundPound, .upBite, .vineSweep, .rootTrap,
                                                                                              .grounded, .jackhammer, .freshCoat, .boilOver, .deepFreeze].contains(k) || k.isCrouching || k.isSweep || [.down, .ripTwo, .ripThree].contains(k.role) ? .low : .high))
        }
        XCTAssertEqual(PracticeAttack.high.data(by: .fume).level, .high)
        XCTAssertEqual(PracticeAttack.low.data(by: .fume).level, .low)
    }

    func testFumeBlocksOnlyTheMatchingLevel() {
        for mode in [PracticeMode.blocksHigh, .blocksLow] {
            for (c, level) in [(Controls(punch: true), Level.high), (Controls(kick: true), .high),
                               (Controls(stick: down, punch: true), .low), (Controls(stick: down, kick: true), .low)] {
                var w = upClose(mode)
                run(&w, 8, Controls(stick: c.stick))
                let x = w.player.x
                var hit = false, blocked = false
                run(&w, 3, c) { hit = hit || $0.hitEvent != nil; blocked = blocked || $0.blockEvent != nil }
                run(&w, level == .low && c.kick ? 24 : 12, Controls(stick: c.stick)) { hit = hit || $0.hitEvent != nil; blocked = blocked || $0.blockEvent != nil }
                let shouldBlock = (mode == .blocksHigh) == (level == .high)
                XCTAssertEqual(blocked, shouldBlock)
                XCTAssertEqual(hit, !shouldBlock)
                XCTAssertEqual(w.dummy.health == 150, shouldBlock)
                run(&w, 20, Controls(stick: c.stick))
                if shouldBlock { XCTAssertLessThan(w.player.x, x - 5, "blocked attacks push you back") }
            }
        }
    }

    func testJumpAttacksAreBlockedHighOnly() {
        for mode in [PracticeMode.blocksHigh, .blocksLow] {
            for kick in [true, false] {
                var w = World(mode: mode)
                run(&w, 6, Controls(stick: Vec2(1, 0)))
                run(&w, 28, Controls(stick: Vec2(1, 1)))
                var hit = false, blocked = false
                run(&w, 25, Controls(punch: !kick, kick: kick)) { hit = hit || $0.hitEvent != nil; blocked = blocked || $0.blockEvent != nil }
                XCTAssertEqual(blocked, mode == .blocksHigh)
                XCTAssertEqual(hit, mode == .blocksLow)
            }
        }
    }

    func testBlockedPunchDoesNotComboAndHitsStillDo() {
        for (mode, expected) in [(PracticeMode.blocksHigh, [AttackKind]()), (.blocksLow, [.jab, .cross, .slash])] {
            var w = upClose(mode)
            var kinds: [AttackKind] = [], hits: [AttackKind] = []
            for _ in 0..<3 {
                run(&w, 3, Controls(punch: true)) { if let k = $0.events.attacked { kinds.append(k) }; if let h = $0.hitEvent { hits.append(h) } }
                run(&w, 6) { if let k = $0.events.attacked { kinds.append(k) }; if let h = $0.hitEvent { hits.append(h) } }
            }
            run(&w, 25) { if let h = $0.hitEvent { hits.append(h) } }
            XCTAssertEqual(hits, expected)
            if mode == .blocksHigh { XCTAssertTrue(kinds.allSatisfy { $0 == .jab }) }
        }
    }

    /// Lets Fume attack while Hush does one thing, and lists what happened to each attack.
    private func defend(_ c: Controls, seconds: Int = 12) -> (blocked: [PracticeAttack], hurt: [PracticeAttack], world: World) {
        var w = World(mode: .attacks)
        var blocked: [PracticeAttack] = [], hurt: [PracticeAttack] = []
        run(&w, seconds * 60, c) {
            if let k = $0.guardEvent { blocked.append(k) }
            if let k = $0.hurtEvent { hurt.append(k) }
        }
        return (blocked, hurt, w)
    }

    func testHushBlocksOnlyTheMatchingLevel() {
        let high = defend(Controls(block: true)), low = defend(Controls(stick: down, block: true)), none = defend(Controls())
        XCTAssertGreaterThan(high.blocked.count, 1)
        XCTAssertGreaterThan(high.hurt.count, 1)
        XCTAssertTrue(high.blocked.allSatisfy { $0 == .high } && high.hurt.allSatisfy { $0 != .high })
        XCTAssertGreaterThan(low.blocked.count, 1)
        XCTAssertGreaterThan(low.hurt.count, 1)
        XCTAssertTrue(low.blocked.allSatisfy { $0 == .low } && low.hurt.allSatisfy { $0 != .low })
        XCTAssertTrue(none.blocked.isEmpty)
        XCTAssertTrue(none.hurt.contains(.high) && none.hurt.contains(.low))
    }

    func testCrouchingWithoutBlockDoesNotDodge() {
        let r = defend(Controls(stick: down))
        XCTAssertTrue(r.blocked.isEmpty)
        XCTAssertTrue(r.hurt.contains(.high) && r.hurt.contains(.low))
    }

    func testWatchingAndReactingBlocksEverything() {
        // Reacts a quarter of a second after each attack starts, like a person would.
        var w = World(mode: .attacks), seen = 0, blocks = 0
        for _ in 0..<1500 {
            var c = Controls(block: true)
            if case .attacking(let k) = w.dummy.state {
                seen += 1
                if seen > 15 && k == .low { c.stick = down }
                if seen == 26 && k == .grab { c = Controls(jump: true) }       // blocking can't stop a throw, jumping can
            } else { seen = 0 }
            run(&w, 1, c)
            XCTAssertNil(w.hurtEvent)
            if w.guardEvent != nil { blocks += 1 }
        }
        XCTAssertGreaterThan(blocks, 5)
        XCTAssertEqual(w.player.health, 150)
    }

    func testBlockingLetsYouPunish() {
        var w = World(mode: .attacks)
        for _ in 0..<600 where w.guardEvent == nil { run(&w, 1, Controls(block: true)) }
        XCTAssertEqual(w.guardEvent, .high)
        run(&w, 16)
        var hit: AttackKind?
        run(&w, 10, Controls(stick: Vec2(1, 0))) { hit = $0.hitEvent ?? hit }
        run(&w, 3, Controls(kick: true)) { hit = $0.hitEvent ?? hit }
        run(&w, 8) { hit = $0.hitEvent ?? hit }
        XCTAssertEqual(hit, .highKick)
    }

    func testHushCannotMoveRollOrJumpWhileBlocking() {
        var w = World()
        for stick in [Vec2(1, 0), Vec2(-1, 0), Vec2(1, -1), Vec2(-1, -1), Vec2(0, 1), Vec2(1, 1)] {
            run(&w, 4, Controls(stick: stick, block: true))     // a moment to change stance
            run(&w, 20, Controls(stick: stick, block: true)) {
                XCTAssertTrue($0.player.grounded)
                XCTAssertEqual($0.player.guarding, stick.y < 0 ? .low : .high)
            }
        }
        XCTAssertEqual(w.player.x, 250, accuracy: 0.01)
    }

    func testNoBlockingInTheAirOrMidAttack() {
        var w = World()
        run(&w, 10, Controls(stick: Vec2(0, 1)))
        run(&w, 10, Controls(block: true)) { XCTAssertNil($0.player.guarding) }
        w = World()
        run(&w, 2, Controls(kick: true))
        run(&w, 10, Controls(block: true)) { XCTAssertNil($0.player.guarding) }
    }

    func testHitOutOfTheAirLandsAndRecovers() {
        var w = World(mode: .attacks), air = false
        for _ in 0..<2400 {
            // Jumps too late to clear the hook.
            var late = false
            if case .attacking = w.dummy.state { late = w.dummy.attackTime > 0.3 }
            run(&w, 1, Controls(jump: late))
            if w.hurtEvent != nil && !w.player.grounded { air = true }
            XCTAssertGreaterThanOrEqual(w.player.y, 0)
        }
        XCTAssertTrue(air)
        run(&w, 100, Controls(block: true))
        XCTAssertGreaterThan(w.player.health, 0)
    }

    func testHushKnockoutThenFullHealth() {
        var w = World(mode: .attacks), out = false
        for _ in 0..<60 * 60 where !out { run(&w, 1); out = w.player.health == 0 }
        if !out { return XCTFail("standing still should lose") }
        run(&w, 170)
        XCTAssertGreaterThan(w.player.health, 130)
    }

    func testResetKeepsTheMode() {
        var w = World()
        w.nextMode()
        XCTAssertEqual(w.dummy.mode, .blocksHigh)
        XCTAssertEqual(World(mode: w.dummy.mode).dummy.mode, .blocksHigh)
        for _ in 0..<3 { w.nextMode() }
        XCTAssertEqual(w.dummy.mode, .stands)
    }

    func testFumeStaysInsideTheStageWhileAttacking() {
        var w = World(mode: .attacks)
        for i in 0..<3000 {
            run(&w, 1, Controls(stick: Vec2(i / 90 % 2 == 0 ? 1 : -1, i % 200 < 5 ? 1 : 0), punch: i % 37 < 3, block: i % 300 > 200))
            XCTAssertGreaterThanOrEqual(w.dummy.x, w.stage.left)
            XCTAssertLessThanOrEqual(w.dummy.x, w.stage.right)
            XCTAssertLessThanOrEqual(w.dummy.health, 150)
        }
    }
}
