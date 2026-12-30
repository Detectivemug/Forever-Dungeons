/// One frame of someone's buttons, packed small enough to send: the stick's direction and seven buttons.
struct PackedInput: Equatable {
    let bits: UInt16
    static let nothing = PackedInput(bits: 0)

    init(bits: UInt16) { self.bits = bits & 0x7FF }

    init(direction: Int?, buttons: Int) {
        bits = UInt16((buttons & 0x7F) << 4 | (direction.map { $0 + 1 } ?? 0))
    }

    var controls: Controls {
        func on(_ bit: UInt16) -> Bool { bits >> 4 & bit != 0 }
        let d = Int(bits & 15) - 1, x = [1.0, 1, 0, -1, -1, -1, 0, 1], y = [0.0, 1, 1, 1, 0, -1, -1, -1]
        return Controls(stick: d >= 0 && d < 8 ? Vec2(x[d], y[d]) : .zero, jump: on(1), dash: on(2), punch: on(4), kick: on(8),
                        block: on(16), special: on(32), grab: on(64))
    }
}

/// A match against someone far away. Both devices run the whole fight and only send each other buttons.
///
/// Waiting for the other person's buttons would make everything feel late, so this guesses they are still holding the
/// same ones and carries on. When the real buttons arrive and the guess was wrong, it goes back to that moment and
/// quickly replays up to now with the right ones.
struct OnlineMatch {
    /// Your own buttons take effect this many frames after you press them, which hides most of the delay.
    static let inputDelay = 2
    /// Never guess further ahead than this. Past it, the fight waits for the other person.
    static let maxGuess = 10
    static let frame = 1.0 / 60
    private static let kept = maxGuess + 2

    let me: Int                                 // the side played on this device
    private(set) var match: Match
    private(set) var frame = 0                  // the next frame to play
    private(set) var replayed = 0               // frames played again because of a wrong guess
    private(set) var longestReplay = 0
    /// The newest moment that can no longer change, for comparing the two devices.
    private(set) var check: (frame: Int, sum: UInt32) = (0, 0)

    private var inputs: [[PackedInput]]         // real buttons by side and frame
    private var guesses: [PackedInput]          // what was used for the other side
    private var saved: [Match]                  // the match at the start of recent frames, by frame % kept
    private var wrongFrom: Int?
    private var stick = EightWayStick()

    init(_ left: Fighter, _ right: Fighter, arena: Arena, me: Int) {
        self.me = me
        match = Match(left, right, arena: arena)
        let start = [PackedInput](repeating: .nothing, count: Self.inputDelay)
        inputs = [start, start]
        guesses = [PackedInput](repeating: .nothing, count: Self.kept)
        saved = [Match](repeating: match, count: Self.kept)
    }

    private var other: Int { 1 - me }
    /// How many frames of the other person's buttons have arrived.
    var received: Int { inputs[other].count }
    var mustWait: Bool { frame - received >= Self.maxGuess }

    /// Takes the buttons held right now and returns what to send. Call once before each `advance`.
    mutating func press(_ controls: Controls, buttons: Int) -> PackedInput {
        stick.update(controls.stick)
        let p = PackedInput(direction: stick.direction, buttons: buttons)
        inputs[me].append(p)
        return p
    }

    /// The other person's buttons for one frame. Repeats are ignored; a gap returns false.
    @discardableResult
    mutating func receive(_ input: PackedInput, frame f: Int) -> Bool {
        if f < received { return true }
        guard f == received else { return false }
        inputs[other].append(input)
        if f < frame && guesses[f % Self.kept] != input { wrongFrom = min(wrongFrom ?? f, f) }
        return true
    }

    /// Plays one frame, fixing any wrong guesses first. Does nothing while it has to wait.
    mutating func advance() {
        guard !mustWait, frame < inputs[me].count else { return }
        if let from = wrongFrom {
            let now = frame
            match = saved[from % Self.kept]
            frame = from
            while frame < now { play() }
            replayed += now - from
            longestReplay = max(longestReplay, now - from)
            wrongFrom = nil
        }
        play()
        // Once a second, note a moment both sides have all the real buttons for
        let settled = min(frame - 1, received) / 60 * 60
        if settled > check.frame && frame - settled < Self.kept { check = (settled, saved[settled % Self.kept].checksum) }
    }

    private mutating func play() {
        saved[frame % Self.kept] = match
        let theirs = frame < received ? inputs[other][frame] : inputs[other][received - 1]
        guesses[frame % Self.kept] = theirs
        var controls = [Controls(), Controls()]
        controls[me] = inputs[me][frame].controls
        controls[other] = theirs.controls
        match.advance(Self.frame, controls, pace: World.pace)
        frame += 1
    }
}
