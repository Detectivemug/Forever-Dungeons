import XCTest
@testable import Core

final class SnapdragonTests: XCTestCase {
    private let down = Vec2(0, -1), up = Vec2(0, 1)
    private func run(_ w: inout World, _ frames: Int, _ c: Controls = Controls(), each: (World) -> Void = { _ in }) {
        for _ in 0..<frames { w.advance(1.0 / 60, c); each(w) }
    }
    /// Right next to the opponent, or a good distance away.
    private func world(_ foe: Fighter, close: Bool, _ mode: PracticeMode = .stands) -> World {
        var w = World(player: .snapdragon, opponent: foe, mode: mode)
        run(&w, close ? 60 : 14, Controls(stick: Vec2(1, 0)))      // from far: a short step into the thorns' range
        run(&w, 20)
        return w
    }
    private func hits(_ w: inout World, _ c: Controls, hold: Controls = Controls(), frames: Int = 50) -> [AttackKind] {
        var out: [AttackKind] = []
        run(&w, 2, Controls(stick: c.stick)) { if let h = $0.hitEvent { out.append(h) } }
        run(&w, 3, c) { if let h = $0.hitEvent { out.append(h) } }
        run(&w, frames, hold) { if let h = $0.hitEvent { out.append(h) } }
        return out
    }

    func testEveryGroundMoveLandsOnEveryone() {
        for foe in Fighter.allCases {
            for (c, kind) in [(Controls(punch: true), AttackKind.snap), (Controls(kick: true), .thornKick), (Controls(stick: down, punch: true), .upBite),
                              (Controls(stick: down, kick: true), .vineSweep), (Controls(special: true), .vineLash), (Controls(stick: up, special: true), .skyBite)] {
                var w = world(foe, close: true)
                XCTAssertEqual(hits(&w, c), [kind], "\(foe)")
            }
        }
    }

    func testPunchComboEndsInAThrash() {
        for foe in Fighter.allCases {
            var w = world(foe, close: true), got: [AttackKind] = []
            for _ in 0..<8 { got += hits(&w, Controls(punch: true), frames: 4) }
            XCTAssertEqual(Array(got.prefix(3)), [.snap, .chomp, .thrash], "\(foe)")
        }
    }

    func testVineLashHasTheLongestReachOfAnySingleTarget() {
        for k in AttackKind.allCases where k != .vineLash && k != .groundPound && k != .rootTrap && !k.throwsSomething {
            XCTAssertLessThan(k.data.reach.upperBound, AttackKind.vineLash.data.reach.upperBound)
        }
    }

    func testRootTrapHitsFarAwayButNotUpClose() {
        for foe in Fighter.allCases {
            var far = world(foe, close: false), near = world(foe, close: true)
            let gap = far.dummy.x - far.player.x
            XCTAssertTrue(gap > 130 && gap < 300)
            XCTAssertEqual(hits(&far, Controls(stick: down, special: true)), [.rootTrap])
            XCTAssertEqual(hits(&near, Controls(stick: down, special: true)), [])
            for (mode, lands) in [(PracticeMode.blocksHigh, true), (.blocksLow, false)] {
                var w = world(foe, close: false, mode)
                XCTAssertEqual(hits(&w, Controls(stick: down, special: true)), lands ? [.rootTrap] : [])
            }
        }
    }

    func testSkyBiteGoesOverSomeoneCrouching() {
        for foe in [Fighter.hush, .snapdragon] {
            XCTAssertGreaterThan(AttackKind.skyBite.data.height.lowerBound, foe.crouchHeight)
        }
    }

    /// Fume's way in: a forward dash takes one high hit without stopping. Low hits still stop it.
    func testShoulderChargeShrugsOffOneHighHit() {
        for (kind, absorbed) in [(AttackKind.vineLash, true), (.vineSweep, false)] {
            var body = FighterBody(.fume, x: 400, facing: 1), none: Obstacle?
            body.inMatch = true
            var input = MoveInput()
            input.dashPressed = true
            input.move = 1
            _ = body.step(input, dt: World.tick, stage: .vatWorks, obstacle: &none)
            XCTAssertTrue(body.dashing)
            XCTAssertEqual(body.take(kind.data, kind: kind, direction: -1), absorbed ? .absorbed : .hit)
            XCTAssertEqual(body.dashing, absorbed)
            XCTAssertLessThan(body.health, FighterBody.fullHealth, "it still hurts")
            if absorbed { XCTAssertEqual(body.take(kind.data, kind: kind, direction: -1), .hit, "only one") }
        }
    }
}
