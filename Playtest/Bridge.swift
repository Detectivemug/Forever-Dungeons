// Lets a web page run the exact same Swift game code as the iPhone app.
nonisolated(unsafe) private var world = World()
nonisolated(unsafe) private var buffer = UnsafeMutableBufferPointer<Float>.allocate(capacity: 65536)

/// A real match, or nil while practicing or choosing fighters.
nonisolated(unsafe) private var match: Match?
nonisolated(unsafe) private var seed: UInt64 = 1

@_cdecl("sf_reset") public func sfReset() {
    guard online == nil else { return }
    guard let m = match else { return world.restart() }
    seed &+= 1
    match = Match(player: m.bodies[0].who, opponent: m.bodies[1].who, level: m.level, seed: seed, arena: m.arena)
}

/// Starts a match. `level` is in ComputerPlayer.Level's order.
@_cdecl("sf_match") public func sfMatch(_ player: Int32, _ opponent: Int32, _ level: Int32, _ newSeed: Double, _ arena: Int32) {
    online = nil
    seed = UInt64(max(1, newSeed))
    match = Match(player: Fighter(rawValue: Int(player)) ?? .hush, opponent: Fighter(rawValue: Int(opponent)) ?? .fume,
                  level: ComputerPlayer.Level(rawValue: Int(level)) ?? .normal, seed: seed, arena: Arena(rawValue: Int(arena)) ?? .vatWorks)
}

/// Picks both fighters by their number in Fighter. `showcase` is 1 for the selection screen. `arena` is in Arena's order.
@_cdecl("sf_pick") public func sfPick(_ player: Int32, _ opponent: Int32, _ mode: Int32, _ showcase: Int32, _ arena: Int32) {
    match = nil; online = nil
    world = World(player: Fighter(rawValue: Int(player)) ?? .hush, opponent: Fighter(rawValue: Int(opponent)) ?? .fume,
                  mode: PracticeMode(rawValue: Int(mode)) ?? .stands, showcase: showcase == 1, arena: Arena(rawValue: Int(arena)) ?? .vatWorks)
}

@_cdecl("sf_advance")
public func sfAdvance(_ dt: Double, _ x: Double, _ y: Double, _ buttons: Int32) {
    func on(_ bit: Int32) -> Bool { buttons & bit != 0 }
    let c = Controls(stick: Vec2(x, y), jump: on(1), dash: on(2), punch: on(4), kick: on(8), block: on(16),
                     special: on(32), grab: on(64))
    if match != nil { match!.advance(dt, c, pace: World.pace) } else { world.advance(dt, c, pace: World.pace) }
}

// MARK: Playing a friend

nonisolated(unsafe) private var online: OnlineMatch?

/// Starts a match against someone on another device. `me` is the side played here, 0 on the left.
@_cdecl("sf_net_start") public func sfNetStart(_ left: Int32, _ right: Int32, _ arena: Int32, _ me: Int32) {
    online = OnlineMatch(Fighter(rawValue: Int(left)) ?? .hush, Fighter(rawValue: Int(right)) ?? .fume,
                         arena: Arena(rawValue: Int(arena)) ?? .vatWorks, me: me == 1 ? 1 : 0)
    match = online!.match
}

/// Plays one frame with these buttons and returns what to send, or -1 when it has to wait for the other person.
@_cdecl("sf_net_step") public func sfNetStep(_ x: Double, _ y: Double, _ buttons: Int32) -> Int32 {
    guard online != nil, !online!.mustWait else { return -1 }
    let sent = online!.press(Controls(stick: Vec2(x, y)), buttons: Int(buttons))
    online!.advance()
    match = online!.match
    return Int32(sent.bits)
}

/// The other person's buttons for one frame. 0 means some are missing and must be sent again.
@_cdecl("sf_net_receive") public func sfNetReceive(_ frame: Int32, _ bits: Int32) -> Int32 {
    online?.receive(PackedInput(bits: UInt16(truncatingIfNeeded: bits)), frame: Int(frame)) == true ? 1 : 0
}

/// 0: frames played, 1: frames of theirs received, 2 and 3: the frame and number for comparing devices, 4: frames replayed, 5: longest replay.
@_cdecl("sf_net_info") public func sfNetInfo(_ item: Int32) -> Double {
    guard let o = online else { return 0 }
    switch item {
    case 0: return Double(o.frame)
    case 1: return Double(o.received)
    case 2: return Double(o.check.frame)
    case 3: return Double(o.check.sum)
    case 4: return Double(o.replayed)
    default: return Double(o.longestReplay)
    }
}

/// 0 to 7 counting up from right, or -1 when the stick is centered.
@_cdecl("sf_stick") public func sfStick() -> Int32 { Int32((match == nil ? world.stickDirection : match!.stickDirection) ?? -1) }

/// Changes what the opponent does and returns the new mode, in PracticeMode's order.
@_cdecl("sf_mode") public func sfMode() -> Int32 { world.nextMode(); return Int32(world.dummy.mode.rawValue) }

/// 5: seconds left, 6: the Banner number, 7 and 8: rounds won by you and the computer, 9: the opponent's combo, 10: round number.
/// 3 and 4 are the same for the player. 0: the opponent's health, 1: the slower bar behind it, 2: combo count.
@_cdecl("sf_hud") public func sfHUD(_ item: Int32) -> Double {
    if let m = match {
        switch item {
        case 0: return m.bodies[1].health / FighterBody.fullHealth
        case 1: return m.trailing[1] / FighterBody.fullHealth
        case 2: return Double(m.shownCombo(0))
        case 3: return m.bodies[0].health / FighterBody.fullHealth
        case 4: return m.trailing[0] / FighterBody.fullHealth
        case 5: return Double(m.secondsLeft)
        case 6: return Double(m.banner.rawValue)
        case 7: return Double(m.wins[0])
        case 8: return Double(m.wins[1])
        case 9: return Double(m.shownCombo(1))
        default: return Double(m.round)
        }
    }
    switch item {
    case 0: return world.dummy.health / TrainingDummy.fullHealth
    case 3: return world.player.health / FighterBody.fullHealth
    case 4: return world.playerTrailingHealth / FighterBody.fullHealth
    case 1: return world.trailingHealth / TrainingDummy.fullHealth
    case 2: return Double(world.shownCombo)
    default: return 0
    }
}

@_cdecl("sf_buffer") public func sfBuffer() -> UnsafeMutablePointer<Float> { buffer.baseAddress! }

@_cdecl("sf_draw")
public func sfDraw() -> Int32 {
    var n = 0
    func put(_ v: Double) { if n < buffer.count { buffer[n] = Float(v); n += 1 } }
    func put(_ v: Vec2) { put(v.x); put(v.y) }
    let layers = match?.layers() ?? world.layers()
    put(Double(layers.count))
    for l in layers {
        put(l.position); put(l.scale); put(l.alpha); put(Double(l.shapes.count))
        for s in l.shapes {
            put(s.fill.map(Double.init) ?? -1); put(s.stroke.map(Double.init) ?? -1)
            put(s.width); put(s.alpha); put(Double(s.path.steps.count))
            for step in s.path.steps {
                switch step {
                case .move(let a): put(0); put(a)
                case .line(let a): put(1); put(a)
                case .quad(let c, let a): put(2); put(c); put(a)
                case .cubic(let c, let d, let a): put(3); put(c); put(d); put(a)
                case .close: put(4)
                }
            }
        }
    }
    return Int32(n)
}
