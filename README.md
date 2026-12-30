# Stick Fighter

A chempunk stick figure fighting game for iPhone. First pick one of seven maps (or Random),
then choose from nine playable fighters: Hush, Fume, Snapdragon, Ohm, Piston, Drip, Flashpoint, Cryo and Muzzle. Pick yours and an opponent on the selection screen. Both sides can be the same
fighter. Choose Easy, Normal or Hard to fight the computer, or Practice for a partner who stands, blocks or uses simple attacks.

## Matches

- First to win two rounds. A round ends with a knockout, or after 3 minutes, when whoever has more health wins.
  Equal health, or both falling at once, is a draw and the round is played again.
- The computer uses the same moves and rules as you. It presses buttons and sees you with a delay (0.40, 0.29 or 0.23 seconds).
- Health doesn't come back during a round. Each extra hit in a combo does a little less damage.

## Maps

Vat works, Alchemist lab, Undercity alley, Sludge works, Mutant greenhouse, Sunset rooftop and Ink temple.
The first five have walls. The rooftop and the temple have invisible walls at the edges of the rooftop, so they are slightly wider.
To add a map: add it to `Arena.swift`, put its art in `Playtest/maps`, add `Arena…` and `Thumb…` pictures to the asset catalog,
and list it in `Playtest/page.html`.

## Run it

1. On a Mac with Xcode 16 or newer, open `StickFighter.xcodeproj`.
2. Pick an iPhone simulator, or plug in your iPhone, and press Run.
3. For a real iPhone, first choose your team under the StickFighter target > Signing & Capabilities
   and change the bundle identifier to something of your own.

In the Simulator you can use the keyboard: arrows or WASD to move, space to jump, down plus left or right to roll, shift to block, J to punch, K to kick, L to dash, U for specials, I to grab, R to restart, T to change what the practice partner does, C to choose fighters, and again to choose the map. On the map screen, left or right changes the map, R picks a random one and return goes on to the fighters. On the fighter screen, left or right changes your fighter, up or down changes the opponent, T changes the difficulty, and return starts the fight or a rematch.

## Controls

- Left thumb: eight-way joystick. Left and right run, up and its diagonals jump, down crouches,
  down-left and down-right roll. Flick left or right twice to dash.
- Right thumb: Punch, Kick, Block, Dash, Special and Grab. Push the joystick up to jump.
- Grab: beats blocking up close. While holding on, push toward or away from the opponent to throw them that way, or tap Punch
  to jab them first. The bar shows your grip: it drains over time, and faster with each jab. If it runs out they break out
  and you flinch. If you get grabbed, press Grab quickly to break free, or hope they hold on for too long.
  Jumping, rolling or hitting first also beats it.
- Hush: Special alone is Flash cut (dashes through), up + Special is Rising arc (beats air attacks), down + Special is
  Afterimage (a decoy: if an attack hits it, Hush reappears behind the attacker; throws aren't fooled).
  A punch or high kick that lands can go straight into a special.
- Crouching down or standing back up takes about a quarter of a second (`crouchTime` in `Tuning.swift`). Low attacks wait for the
  crouch and standing attacks wait until you're up, so a quick opponent can see the change and match it. Combos don't wait.
  Blocks change level sooner (`guardShift`). Sweeps (down + Kick) also wind up a little, with a scuff of dust.
- Block: hold it standing for a high block, or with down for a low block. Every attack is either high or low
  (`level` in `Attacks.swift`): crouching attacks are low, standing and air attacks are high. The wrong block does nothing.
- Tap the opponent's button to change what they do: stand, block high, block low, or attack. Tap Fighters to choose again.
- Hush standing: Punch, Punch, Punch ends in a sword slash. Kick is a high kick.
- Hush crouching: Punch is an uppercut that launches, Kick is a sweep that knocks down.
- Hush in the air: Punch is a downward slash. Kick depends on the jump: flying kick going forward,
  rising kick going straight up, backflip kick going back. One attack per jump.
- Fume standing: Punch, Punch, Punch ends in a haymaker. Kick is a big front kick. Crouching: Punch launches, Kick trips.
  In the air: Punch is a two-fisted hammer, Kick is a belly flop going forward and a stomp otherwise.
- Fume: Special alone is Barrel fist (slow and huge; one high attack during the wind-up hurts but doesn't stop it, low attacks
  and throws do). Up + Special is Gas leak (a cloud that hurts to stand in, even while blocking). Down + Special is
  Ground pound (trips anyone nearby on the floor; block low or jump).
- Snapdragon standing: Punch, Punch, Punch ends in a thrash with the vine. Kick is a thorn kick. Crouching: Punch launches,
  Kick is a long vine sweep. In the air: Punch bites downward, Kick is a pounce going forward and a pinwheel otherwise.
- Snapdragon: Special alone is Vine lash (the longest reach, but slow to pull back in). Up + Special is Sky bite (catches jumpers;
  misses anyone crouching). Down + Special is Root trap (thorns burst up at a distance; block low, jump, or get in close).
- Everyone from Ohm on has the same buttons: Punch, Punch, Punch and Kick standing, a launching punch and a sweep crouching, a punch and
  two kicks in the air, and a grab. Their specials (alone, up, down):
  - Ohm: Overload (one big punch that spends the charge built up by moving), Live wire (a rising fist that arcs to jumpers),
    Grounded (a shock along the floor; block low or jump).
  - Piston: Full stroke (the arm fires forward and shoves back), Pressure up (hold Special to make it stronger),
    Jackhammer (hits harder on someone lying down; block low).
  - Drip: Aerosol (a short burning cloud at head height; duck under it), Tag (paint that slows, even through Fume's charge),
    Fresh coat (a slick that makes the opponent slide and stings a little).
  - Flashpoint: Bad mix (a flask that bursts where it lands), Pilot light (a flaming uppercut), Boil over (steam all around; block low).
  - Cryo: Frostbite (a freezing grab that can't be blocked and slows), Cold shell (ice that takes one hit for six seconds),
    Deep freeze (ice along the floor; block low or jump).
  - Muzzle: Pounce (leaps half the arena), Howl (the next hit is stronger, for six seconds), Rip and tear (three swipes, if they land; block low).
- Rising arc and Pilot light pass over anyone lying on the floor.
- Use the same special over and over and the computer starts expecting it.
- Fume's forward dash is a shoulder charge that takes one high hit without stopping. Low attacks still stop it.
- Fume is slower, can't dash in midair, and is knocked back less. His hits are slower to start but hurt more.
- Hush's combos: the high kick leads into the slash or (holding down) the uppercut. After an uppercut lands,
  Kick keeps the opponent in the air and jumping chases them. Four air hits at most per launch.
- Low kicks drop the opponent to the floor. Any hit as they fall or lie there puts them back into a flinch.
  They can be hit off the floor three times per combo.
  They are only safe while getting up.
- Every hit you land pushes you back slightly, so long combos drift out of reach.
- Follow-ups only work after a hit, so a miss always leaves an opening.
- Jumps and rolls are commitments: the direction is locked until they finish.
- Hush can dash once in midair, left or right. It's the only way to change direction before landing.
- Jump during a dash to leap further.
- Running into the opponent pushes them slowly until they reach a wall. Tap Reset to put everyone back.

## Playing a friend online

`Online` is a small website: the browser version plus a server that connects two people. One makes a room and sends the code or link,
the other joins, and each picks a fighter. The person who made the room picks the map.

- Try it on one computer: in `Online`, run `npm install` and `npm start`, then open http://localhost:8080 in two windows.
- Put it on the internet: any host that runs Node or a Dockerfile and allows WebSockets. Point it at the `Online` folder.
  The start command is `npm start`. No database or settings are needed. Run one copy only, because rooms live in its memory.
- After changing the game, run `Playtest/build.sh` to refresh `Online/public`.
- `node test/simulate.js` plays two browsers against each other over a slowed and broken connection (needs Playwright).
- Both browsers run the whole fight and only swap buttons. `Game/Core/OnlineMatch.swift` guesses the other person's buttons and
  replays the last few frames when it guessed wrong.

## Where things are

- `World.pace` in `Game/Core/World.swift`: how fast the whole game runs (0.92 is 8% slower). The round timer keeps real seconds.
- `Game/Core/Tuning.swift`: every speed, jump and dash number. Start here to change the feel.
- `Game/Core/Arena.swift`: the maps and where their walls are.
- `Game/Core/Match.swift`: rounds, the timer and how two real fighters hit each other.
- `Game/Core/ComputerPlayer.swift`: how the computer thinks. The `skills` table sets each difficulty.
- `Game/Core/Fighter.swift`: who the fighters are and which attack each button gives them.
- `Game/Core/Attacks.swift`: speed, damage, reach and knockback of every attack of Hush, Fume and Snapdragon.
- `Game/Core/Moveset.swift`: the same for the six newer fighters. Each has one speed, power and reach setting for normal attacks, plus three specials.
- `Game/Core/Projectile.swift`: the floor shock, ice, paint, flask and slick.
- `Designs`: six more fighters, drawn and described but not in the game yet.
- `Game/Core`: movement rules, animation and fighter art. No Apple frameworks, so it can be tested anywhere.
- `Game/App`: the iPhone parts (screen, touch controls, drawing).
- `Tests`: movement checks. Run them with `swift test`.
- `Playtest`: a browser version that runs the same Core code.

## The dungeon guides

This repository used to hold the Forever Dungeons guides. All of them, with their history, are on the `dungeon-guides` branch.
