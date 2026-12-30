/// Every number that decides how a fighter moves. This is the file to edit when
/// the movement feels off. Distances are in arena units (the arena is 844 wide
/// and Hush is about 117 tall). Times are in seconds.
struct MovementTuning {
    // Running
    var forwardSpeed = 330.0        // top speed toward the opponent
    var backwardSpeed = 235.0       // top speed when backing away
    var groundAcceleration = 2900.0 // how quickly top speed is reached
    var groundBraking = 3600.0      // how quickly the fighter stops or turns

    // Changing stance. Low attacks need a full crouch and standing attacks need to be fully up, so both can be seen coming.
    // Blocks switch sooner than attacks do, which is what gives the other player time to react.
    var crouchTime = 0.24           // to get all the way down, or back up
    var guardShift = 0.05           // for a block to change between high and low

    // Jumping. The direction is locked at takeoff and can't be changed until landing.
    var jumpWindup = 0.05           // brief crouch before takeoff, when the direction is read
    var jumpSpeed = 860.0           // higher = taller jump
    var gravity = 2250.0            // higher = less floaty
    var fallGravityBoost = 1.3      // makes coming down quicker than going up
    var maxFallSpeed = 1000.0
    var jumpForwardSpeed = 330.0    // how far a jump toward the opponent travels
    var jumpBackwardSpeed = 290.0
    var dashJumpSpeed = 460.0       // a jump out of a dash goes further

    // Rolling (down-left or down-right). Also locked in once it starts.
    var rollSpeed = 500.0
    var rollTime = 0.36
    var rollRecovery = 0.10         // stuck in place for a moment afterwards

    // Dashing
    var dashSpeed = 780.0
    var dashTime = 0.15
    var dashCooldown = 0.28         // wait after a dash ends
    var airDashes = 0               // how many dashes are allowed per jump
    var airDashExitSpeed = 260.0    // sideways speed after an air dash, locked until landing

    // Grabbing. The grip drains while you hold on, and each jab drains it more. At zero they break out and you flinch.
    var gripTime = 1.4
    var jabGripCost = 0.15
    var throwTime = 0.2             // from choosing a direction to letting go
    var breakoutStun = 0.45         // how long you flinch when they break out
    var escapeWindow = 0.28         // press Grab this soon after being grabbed to break free

    // Specials
    var flashCutSpeed = 1150.0
    var risingArcSafeTime = 0.28    // can't be hit this long, so it beats attacks from above
    var afterimageTime = 0.45       // how long the decoy can fool an attack
    var afterimageRecovery = 0.32   // stuck afterwards if nothing took the bait

    // Forgiveness: a press slightly too early still counts
    var inputBuffer = 0.11
    var attackBuffer = 0.18         // longer, so tapping out a combo is easy
    var hitPushback = 130.0         // every hit you land nudges you back; higher = combos run out of reach sooner
    var blockedPushback = 150.0     // a blocked attack pushes you back further
    var missedAirAttackLanding = 0.14   // stuck on landing after an air attack that didn't hit

    // Body
    var halfWidth = 20.0
    var weight = 1.0                // how much of a hit's knockback is felt; lower = harder to move

    var pilotLightSafeTime = 0.18

    // Fume's specials
    var barrelFistSpeed = 430.0     // steps in as the punch flies

    static let hush: MovementTuning = {
        var t = MovementTuning()
        t.airDashes = 1             // only Hush can dash in midair
        return t
    }()

    /// Slow and heavy: he gives up speed for reach, damage and standing his ground.
    static let fume: MovementTuning = {
        var t = MovementTuning()
        t.forwardSpeed = 245
        t.backwardSpeed = 185
        t.groundAcceleration = 1900
        t.groundBraking = 2700
        t.jumpWindup = 0.075
        t.jumpSpeed = 830
        t.jumpForwardSpeed = 285
        t.jumpBackwardSpeed = 235
        t.dashJumpSpeed = 380
        t.rollSpeed = 400
        t.rollTime = 0.42
        t.rollRecovery = 0.14
        t.dashSpeed = 600           // a shoulder charge
        t.dashTime = 0.18
        t.dashCooldown = 0.36
        t.hitPushback = 145
        t.missedAirAttackLanding = 0.20
        t.halfWidth = 36
        t.weight = 0.7
        t.jabGripCost = 0.10        // stronger hands, slower jabs
        return t
    }()

    /// In between: too slow to chase Hush, too light to trade with Fume. The vine does the work from a distance.
    static let snapdragon: MovementTuning = {
        var t = MovementTuning()
        t.forwardSpeed = 285
        t.backwardSpeed = 215
        t.groundAcceleration = 2500
        t.groundBraking = 3300
        t.jumpWindup = 0.06
        t.jumpSpeed = 850
        t.jumpForwardSpeed = 305
        t.jumpBackwardSpeed = 265
        t.dashJumpSpeed = 420
        t.rollSpeed = 460
        t.rollRecovery = 0.12
        t.dashSpeed = 680
        t.dashTime = 0.16
        t.halfWidth = 22
        t.jabGripCost = 0.13
        return t
    }()

    /// Quick on the ground, because running is what charges the coils.
    static let ohm: MovementTuning = {
        var t = MovementTuning()
        t.forwardSpeed = 305
        t.backwardSpeed = 225
        t.groundAcceleration = 2700
        t.jumpSpeed = 850
        t.jumpForwardSpeed = 310
        t.dashJumpSpeed = 430
        t.dashSpeed = 720
        t.halfWidth = 21
        t.weight = 0.95
        return t
    }()

    /// A little lighter on his feet than Fume.
    static let piston: MovementTuning = {
        var t = MovementTuning.fume
        t.forwardSpeed = 255
        t.backwardSpeed = 190
        t.dashSpeed = 640
        t.dashTime = 0.16
        t.halfWidth = 32
        t.weight = 0.75
        return t
    }()

    static let drip: MovementTuning = {
        var t = MovementTuning.snapdragon
        t.forwardSpeed = 290
        t.backwardSpeed = 225
        return t
    }()

    static let flashpoint: MovementTuning = {
        var t = MovementTuning()
        t.forwardSpeed = 295
        t.backwardSpeed = 230
        t.groundAcceleration = 2600
        t.jumpWindup = 0.055
        t.jumpSpeed = 850
        t.jumpForwardSpeed = 305
        t.dashJumpSpeed = 425
        t.dashSpeed = 700
        t.halfWidth = 21
        return t
    }()

    static let cryo: MovementTuning = {
        var t = MovementTuning.fume
        t.forwardSpeed = 235
        t.dashSpeed = 580
        t.halfWidth = 33
        return t
    }()

    /// Nearly as fast as Hush in a straight line, but can't dash in midair.
    static let muzzle: MovementTuning = {
        var t = MovementTuning()
        t.forwardSpeed = 325
        t.backwardSpeed = 215
        t.jumpSpeed = 840
        t.dashSpeed = 760
        t.rollSpeed = 480
        t.halfWidth = 24
        return t
    }()
}

struct Stage {
    var left: Double
    var right: Double
    /// Inner faces of the two walls in the art. All five walled maps are drawn to these.
    static let vatWorks = Stage(left: 78, right: 766)
    /// Invisible walls, just inside the edges of the rooftop.
    static let open = Stage(left: 56, right: 788)
}

/// A fighter in the way. Running into them pushes them back until they reach a wall.
struct Obstacle {
    var x: Double
    var halfWidth: Double
    var height: Double
    var pushSpeed: Double       // how fast they slide when pushed; lower = heavier
    var solid = true            // false while knocked down
}
