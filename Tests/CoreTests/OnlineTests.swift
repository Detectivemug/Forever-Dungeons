import XCTest
@testable import Core

final class OnlineTests: XCTestCase {
    private struct Dice { var s: UInt64; mutating func roll(_ n: Int) -> Int { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Int(s >> 33) % n } }

    /// Someone mashing: holds a random stick direction and buttons for a few frames at a time.
    private struct Masher {
        var dice: Dice, held = 0, left = 0
        var controls = Controls(), buttons = 0
        mutating func next(_ side: Int) {
            left -= 1
            guard left < 0 else { return }
            left = 2 + dice.roll(14)
            let toward = side == 0 ? 1.0 : -1
            let sticks = [Vec2(toward, 0), Vec2(toward, 0), Vec2(-toward, 0), Vec2(0, 1), Vec2(0, -1), Vec2(toward, 1), .zero]
            controls = Controls(stick: sticks[dice.roll(sticks.count)])
            buttons = dice.roll(3) == 0 ? 0 : 1 << (1 + dice.roll(6))
        }
    }

    /// Plays both devices with late, uneven delivery and returns them with everything each side pressed.
    private func play(_ a: Fighter, _ b: Fighter, seed: UInt64, delay: Int, jitter: Int, frames: Int) -> ([OnlineMatch], [[PackedInput]]) {
        var devices = [OnlineMatch(a, b, arena: .vatWorks, me: 0), OnlineMatch(a, b, arena: .vatWorks, me: 1)]
        var people = [Masher(dice: Dice(s: seed &* 77 &+ 1)), Masher(dice: Dice(s: seed &* 991 &+ 5))]
        var dice = Dice(s: seed &+ 12345), sent: [[PackedInput]] = [[.nothing, .nothing], [.nothing, .nothing]]
        var mail: [[(due: Int, frame: Int, input: PackedInput)]] = [[], []], lastDue = [0, 0]
        var now = 0
        while devices.contains(where: { $0.frame < frames }) && now < frames * 4 {
            for i in 0..<2 {
                while let m = mail[i].first, m.due <= now { XCTAssertTrue(devices[i].receive(m.input, frame: m.frame)); mail[i].removeFirst() }
                guard devices[i].frame < frames, !devices[i].mustWait else { continue }
                people[i].next(i)
                let p = devices[i].press(people[i].controls, buttons: people[i].buttons)
                lastDue[i] = max(lastDue[i], now + delay + (jitter > 0 ? dice.roll(jitter + 1) : 0))      // late, but in order
                mail[1 - i].append((lastDue[i], sent[i].count, p))
                sent[i].append(p)
                devices[i].advance()
            }
            now += 1
        }
        return (devices, sent)
    }

    func testBothDevicesSeeTheSameFight() {
        var replays = 0
        for (n, setup) in [(1, 0), (3, 2), (6, 4), (9, 8), (14, 6)].enumerated() {
            for pair in 0..<9 {
                let a = Fighter.allCases[pair], b = Fighter.allCases[(pair * 2 + n) % 9], frames = 1800
                let (devices, sent) = play(a, b, seed: UInt64(n * 10 + pair + 1), delay: setup.0, jitter: setup.1, frames: frames)
                XCTAssertEqual(devices.map(\.frame), [frames, frames])
                // The same buttons played with no delay at all
                var plain = Match(a, b, arena: .vatWorks), sums: [Int: UInt32] = [:], landed = 0
                for f in 0..<frames {
                    if f % 60 == 0 { sums[f] = plain.checksum }
                    plain.advance(OnlineMatch.frame, [sent[0][f].controls, sent[1][f].controls], pace: World.pace)
                    landed += plain.hits.count
                }
                for d in devices {
                    XCTAssertGreaterThan(d.check.frame, frames - 130)
                    XCTAssertEqual(d.check.sum, sums[d.check.frame], "\(a) \(b) delay \(setup)")
                    XCTAssertLessThanOrEqual(d.longestReplay, OnlineMatch.maxGuess)
                    replays += d.replayed
                }
                XCTAssertGreaterThan(landed, 0, "nobody got hit, so this proves little")
            }
        }
        XCTAssertGreaterThan(replays, 1000)
    }

    func testWaitsWhenTheOtherSideGoesQuiet() {
        var d = OnlineMatch(.hush, .fume, arena: .vatWorks, me: 0)
        for _ in 0..<100 where !d.mustWait { _ = d.press(Controls(), buttons: 0); d.advance() }
        XCTAssertEqual(d.frame, OnlineMatch.inputDelay + OnlineMatch.maxGuess)
        XCTAssertTrue(d.mustWait)
        XCTAssertTrue(d.receive(.nothing, frame: 2))
        XCTAssertFalse(d.mustWait)
        XCTAssertTrue(d.receive(.nothing, frame: 2), "repeats after reconnecting are harmless")
        XCTAssertFalse(d.receive(.nothing, frame: 9), "a gap is refused")
    }

    func testButtonsSurvivePacking() {
        for direction in [nil, 0, 1, 2, 3, 4, 5, 6, 7] as [Int?] {
            for bit in 0..<7 {
                let c = PackedInput(bits: PackedInput(direction: direction, buttons: 1 << bit).bits).controls
                XCTAssertEqual([c.jump, c.dash, c.punch, c.kick, c.block, c.special, c.grab].firstIndex(of: true), bit)
                var s = EightWayStick(); s.update(c.stick)
                XCTAssertEqual(s.direction, direction)
            }
        }
    }

    func testNoComputerPlaysInAnOnlineMatch() {
        var m = Match(.hush, .fume, arena: .vatWorks)
        for _ in 0..<600 { m.advance(OnlineMatch.frame, [Controls(), Controls()], pace: World.pace) }
        XCTAssertEqual(m.bodies.map(\.health), [150, 150])
        XCTAssertEqual(m.bodies.map(\.x), [280, 564])
        XCTAssertTrue(m.hits.isEmpty)
    }
}
