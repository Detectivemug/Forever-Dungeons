import XCTest
@testable import Core

final class ArenaTests: XCTestCase {
    func testSevenMapsWithTheirOwnNamesAndPictures() {
        XCTAssertEqual(Arena.allCases.count, 7)
        XCTAssertEqual(Set(Arena.allCases.map(\.name)).count, 7)
        XCTAssertEqual(Set(Arena.allCases.map(\.picture)).count, 7)
    }

    func testSteppingGoesAroundAtBothEnds() {
        XCTAssertEqual(Arena.vatWorks.next(-1), .inkTemple)
        XCTAssertEqual(Arena.inkTemple.next(1), .vatWorks)
        for a in Arena.allCases { for n in 1..<7 { XCTAssertNotEqual(a.next(n), a) } }
    }

    func testRunningDashingAndJumpingStopAtTheWallsOfEveryMap() {
        for arena in Arena.allCases {
            for who in Fighter.allCases {
                for way in [-1.0, 1] {
                    var w = World(player: who, opponent: .fume, arena: arena)
                    let edge = way < 0 ? arena.stage.left + w.player.tuning.halfWidth : arena.stage.right - w.player.tuning.halfWidth
                    for i in 0..<400 {
                        w.advance(1.0 / 60, Controls(stick: Vec2(way, 0), jump: i % 50 < 3, dash: i % 70 < 3))
                        XCTAssertTrue(w.player.x >= arena.stage.left + w.player.tuning.halfWidth - 0.01 && w.player.x <= arena.stage.right - w.player.tuning.halfWidth + 0.01)
                    }
                    if way < 0 { XCTAssertEqual(w.player.x, edge, accuracy: 0.5, "\(arena) \(who)") }
                }
            }
        }
    }

    func testInvisibleWallsKeepEveryoneOnTheRoof() {
        // The roof is drawn from 50 to 794.
        for a in [Arena.sunsetRooftop, .inkTemple] { XCTAssertTrue(a.stage.left >= 50 && a.stage.right <= 794 && a.stage.left < Stage.vatWorks.left) }
    }

    func testMatchesFinishOnEveryMapAndResetKeepsTheMap() {
        for arena in Arena.allCases {
            var m = Match(player: .snapdragon, opponent: .hush, level: .hard, seed: 11, watch: .hard, arena: arena)
            for _ in 0..<60 * 900 where m.phase != .matchOver {
                m.advance(1.0 / 60, Controls())
                for b in m.bodies { XCTAssertTrue(b.x > arena.stage.left && b.x < arena.stage.right) }
            }
            XCTAssertEqual(m.phase, .matchOver)
            var w = World(arena: arena)
            w.restart()
            XCTAssertEqual(w.arena, arena)
        }
    }
}
