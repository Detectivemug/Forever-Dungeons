import XCTest
@testable import Core

/// Changing between high and low has to be visible in time to answer, but only just. Reaction times here are real seconds, as played.
final class StanceTests: XCTestCase {
    private let down = Vec2(0, -1)

    /// The attacker holds one stance, then switches and attacks in the same instant. The defender starts on the matching
    /// block and switches `delay` real seconds after the attacker first moves. Says what happened when it landed.
    private func mix(_ attacker: Fighter, at defender: Fighter, punch: Bool, low: Bool, delay: Double) -> Outcome? {
        var a = FighterBody(attacker, x: 400, facing: 1), d = FighterBody(defender, x: 455, facing: -1), none: Obstacle?
        a.inMatch = true
        d.inMatch = true
        func tick(_ i: MoveInput, _ j: MoveInput) {
            _ = a.step(i, dt: World.tick, stage: .vatWorks, obstacle: &none)
            _ = d.step(j, dt: World.tick, stage: .vatWorks, obstacle: &none)
        }
        for _ in 0..<60 { tick(MoveInput(down: !low), MoveInput(down: !low, block: true)) }
        for i in 0..<240 {
            let reacted = Double(i) * World.tick / World.pace >= delay
            tick(MoveInput(down: low, punchPressed: punch && i == 0, kickPressed: !punch && i == 0), MoveInput(down: reacted ? low : !low, block: true))
            if let kind = a.strike { return d.take(kind.data, kind: kind, direction: 1) }
        }
        return nil
    }

    func testAQuickReactionBlocksEverySwitchAndASlowOneDoesNot() {
        for attacker in Fighter.allCases {
            for defender in Fighter.allCases {
                for punch in [true, false] {
                    for low in [true, false] {
                        let what = "\(attacker) at \(defender), \(punch ? "punch" : "kick") \(low ? "low" : "high")"
                        XCTAssertEqual(mix(attacker, at: defender, punch: punch, low: low, delay: 0.24), .blocked, what)
                        XCTAssertEqual(mix(attacker, at: defender, punch: punch, low: low, delay: 0.46), .hit, what)
                    }
                }
            }
        }
    }

    func testStayingInOneStanceKeepsAttacksFast() {
        for (stick, want) in [(Vec2.zero, AttackKind.jab), (down, .uppercut)] {
            var w = World()
            for _ in 0..<30 { w.advance(1.0 / 60, Controls(stick: stick)) }
            w.advance(1.0 / 60, Controls(stick: stick, punch: true))
            w.advance(1.0 / 60, Controls(stick: stick, punch: true))
            XCTAssertEqual(w.player.attack?.kind, want)
        }
    }

    func testCrouchAttackFromStandingComesOutOnceEvenIfTheStickIsLetGo() {
        for f in Fighter.allCases {
            var w = World(player: f), seen: [AttackKind] = []
            for i in 0..<60 {
                w.advance(1.0 / 60, i < 3 ? Controls(stick: down, kick: true) : Controls())
                if let k = w.player.attack?.kind, seen.last != k { seen.append(k) }
                if i == 6 { XCTAssertNil(w.player.attack, "still on the way down"); XCTAssertEqual(w.player.state, .crouch) }
            }
            XCTAssertEqual(seen, [f.groundAttack(punch: false, down: true)])
        }
    }

    func testCombosDoNotWaitForTheCrouch() {
        // Jab, then the launching punch, without a gap.
        var w = World()
        for _ in 0..<45 { w.advance(1.0 / 60, Controls(stick: Vec2(1, 0))) }
        for _ in 0..<20 { w.advance(1.0 / 60, Controls()) }
        var hits: [AttackKind] = []
        for i in 0..<45 {
            w.advance(1.0 / 60, i < 3 ? Controls(punch: true) : Controls(stick: down, punch: (8..<11).contains(i)))
            if let h = w.hitEvent { hits.append(h) }
        }
        XCTAssertEqual(hits, [.jab, .uppercut])
    }

    func testABlockedSweepCanBePunished() {
        for f in Fighter.allCases {
            let a = f.groundAttack(punch: false, down: true).data
            for foe in Fighter.allCases {
                XCTAssertGreaterThan(a.active + a.recovery - Attack.blockStun, foe.groundAttack(punch: true, down: true).data.startup + 0.04)
            }
        }
    }

    func testTheTimerKeepsRealSecondsWhenTheGameRunsSlower() {
        var m = Match(player: .hush, opponent: .fume, level: .easy, seed: 3)
        while m.phase != .fighting { m.advance(1.0 / 60, Controls(), pace: World.pace) }
        let start = m.clockLeft
        for _ in 0..<120 { m.advance(1.0 / 60, Controls(block: true), pace: World.pace) }
        XCTAssertEqual(start - m.clockLeft, 2, accuracy: 0.35)      // hits freeze the clock for a moment
    }
}
