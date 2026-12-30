import XCTest
@testable import Core

final class MatchTests: XCTestCase {
    private let frame = 1.0 / 60
    private let pairs = Fighter.allCases.flatMap { a in Fighter.allCases.map { (a, $0) } }

    /// The computer on both sides, until `stop` or the match ends.
    private func watch(_ a: Fighter, _ b: Fighter, seed: UInt64 = 3, level: ComputerPlayer.Level = .normal, _ look: (Match) -> Void) {
        var m = Match(player: a, opponent: b, level: level, seed: seed, watch: level)
        for _ in 0..<(60 * 700) {
            m.advance(frame, Controls())
            look(m)
            if m.phase == .matchOver { return }
        }
        XCTFail("the match never ended")
    }

    func testNobodyMovesBeforeTheRoundStarts() {
        var m = Match(player: .hush, opponent: .fume, seed: 1)
        XCTAssertEqual(m.message, "Round 1")
        let x = m.bodies[0].x
        for _ in 0..<50 { m.advance(frame, Controls(stick: Vec2(1, 0), punch: true)) }
        XCTAssertEqual(m.bodies[0].x, x)
        for _ in 0..<20 { m.advance(frame, Controls(stick: Vec2(1, 0))) }
        XCTAssertEqual(m.phase, .fighting)
        XCTAssertGreaterThan(m.bodies[0].x, x)
    }

    func testEveryPairingPlaysToTwoWinsWithCleanRounds() {
        for (a, b) in pairs {
            var last = Match.Phase.intro, before = [0, 0], layers: Int?
            watch(a, b) { m in
                if m.phase == .intro && last == .roundOver {
                    XCTAssertEqual(m.bodies.map(\.health), [150, 150])
                    XCTAssertEqual(m.secondsLeft, 180)
                    XCTAssertFalse(m.gas[0].active || m.gas[1].active)
                }
                if m.phase == .roundOver && last == .fighting {
                    XCTAssertEqual(m.wins[0] + m.wins[1], before[0] + before[1] + (m.roundWinner == nil ? 0 : 1))
                    if let w = m.roundWinner { XCTAssertGreaterThan(m.bodies[w].health, m.bodies[1 - w].health) }
                }
                for body in m.bodies { XCTAssertTrue(body.x > m.stage.left && body.x < m.stage.right && body.y >= 0 && body.y < 330) }
                let n = m.layers().count
                XCTAssertEqual(n, layers ?? n)
                layers = n
                before = m.wins; last = m.phase
                if m.phase == .matchOver { XCTAssertEqual(m.wins.max(), 2) }
            }
        }
    }

    func testTheLoserStaysDownAndTheWinnerCelebrates() {
        var seen = false
        watch(.hush, .fume) { m in
            guard m.phase == .roundOver, m.banner == .youWin || m.banner == .computerWins, let w = m.roundWinner, m.bodies[1 - w].health == 0 else { return }
            seen = true
            XCTAssertTrue(m.bodies[w].celebrating)
            XCTAssertTrue([.down, .knocked].contains(m.bodies[1 - w].state))
        }
        XCTAssertTrue(seen)
    }

    /// An idle player loses, and nothing they'd get in practice (healing, getting back up) happens here.
    func testTheComputerBeatsSomeoneWhoDoesNothing() {
        var m = Match(player: .hush, opponent: .fume, level: .easy, seed: 5)
        var health = 150.0
        for _ in 0..<(60 * 400) where m.phase != .matchOver {
            m.advance(frame, Controls())
            if m.phase == .fighting { XCTAssertLessThanOrEqual(m.bodies[0].health, health) }
            health = m.phase == .intro ? 150 : m.bodies[0].health
        }
        XCTAssertEqual(m.wins, [0, 2])
        XCTAssertEqual(m.message, "Computer wins")
    }

    func testCombosAreLimited() {
        for (a, b) in pairs {
            watch(a, b, level: .hard) { m in for body in m.bodies { XCTAssertLessThanOrEqual(body.combo, TrainingDummy.maxCombo + 2) } }
        }
    }

    func testSameSeedPlaysTheSame() {
        var ends: [[Double]] = []
        for _ in 0..<2 {
            var end: [Double] = []
            watch(.fume, .hush, seed: 9) { end = [$0.clockLeft] + $0.bodies.map(\.x) + $0.bodies.map(\.health) }
            ends.append(end)
        }
        XCTAssertEqual(ends[0], ends[1])
    }

    /// Walking forward and pressing one button over and over must not beat the computer.
    func testMashingLosesToHard() {
        for button in [Controls(punch: true), Controls(kick: true)] {
            var wins = [0, 0]
            for seed in 1...6 {
                var m = Match(player: seed % 2 == 0 ? .hush : .fume, opponent: seed % 3 == 0 ? .hush : .fume, level: .hard, seed: UInt64(seed))
                for f in 0..<(60 * 400) where m.phase != .matchOver {
                    var c = f % 14 < 4 ? button : Controls()
                    c.stick.x = m.bodies[1].x > m.bodies[0].x ? 1 : -1
                    m.advance(frame, c)
                }
                for i in 0..<2 { wins[i] += m.wins[i] }
            }
            XCTAssertGreaterThan(wins[1], wins[0])
        }
    }

    /// The same move holds the opponent for less each time it lands in one combo.
    func testOneMoveCannotChainIntoItselfForever() {
        var body = FighterBody(.fume, x: 400, facing: -1)
        body.inMatch = true
        var held: [Int] = []
        for _ in 0..<4 {
            _ = body.take(AttackKind.highKick.data, kind: .highKick, direction: 1)
            var steps = 0
            var copy = body, none: Obstacle?
            while copy.state == .hurt { _ = copy.step(MoveInput(), dt: World.tick, stage: Stage.vatWorks, obstacle: &none); steps += 1 }
            held.append(steps)
        }
        for i in 1..<4 { XCTAssertLessThanOrEqual(held[i], held[i - 1]) }
        XCTAssertLessThan(held[1], held[0])
        let again = AttackKind.highKick.data
        XCTAssertLessThan(Double(held[2]) * World.tick, again.active + again.recovery + again.startup - 0.02)
    }
}
