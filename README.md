<p align="center">
  <img src="docs/logo.png" alt="Double Cross: two spies shaking hands under crossing searchlights, one hiding a lit bomb behind his back, the other with his fingers crossed" width="760">
</p>

<p align="center">
  <b>Rival agents. One secret base. Only one gets out.</b><br>
  A two-to-four-player, one-device-each game of sneaking, booby traps and very bad manners.
</p>

<p align="center">
  <a href="../../actions/workflows/android.yml"><img src="../../actions/workflows/android.yml/badge.svg" alt="Build"></a>
  <img src="https://img.shields.io/badge/engine-Godot%204.3-478cbf" alt="Godot 4.3">
  <img src="https://img.shields.io/badge/platform-Android%20%7C%20macOS-3ddc84" alt="Android and macOS">
  <img src="https://img.shields.io/badge/licence-all%20rights%20reserved-red" alt="All rights reserved">
</p>

---

## The idea

Up to four agents, **Crimson**, **Cobalt**, **Amber** and **Jade**, have all
broken into the same secret base to steal the same intel. Each player has
their own phone, tablet or Mac on the same Wi-Fi, so nobody can see what the
others are up to. Or play alone against one to three bots.

- **Explore** a grid of isometric rooms: the Reactor Core, the Armoury, the Server Vault…
- **Search** desks, lockers, safes and crates for four pieces of intel.
- **Booby-trap** the furniture and doorways for your rivals to find the hard way.
- **Carry the right gadget** to disarm a trap before it disarms you.
- **Fight** when you meet: a cosh up close or a dart pistol across the room.
- **Escape** with all four pieces before your own clock runs out.

It's a love letter to **Spy vs. Spy**, the 1984 split-screen classic where two
spies booby-trapped an embassy while hunting for a briefcase full of secrets.
Double Cross keeps that mischievous trap-and-sneak spirit but is built from
scratch: one device per player over Wi-Fi, an isometric secret base, and its
own characters, artwork, sound, music and code. See [Acknowledgements](#acknowledgements).

<p align="center">
  <img src="docs/screenshot-room.jpg" alt="All four agents, Crimson, Cobalt, Amber and Jade, in a lamp-lit server vault with steel tread-plate floors and riveted walls" width="49%">
  <img src="docs/screenshot-shock.jpg" alt="Agent Cobalt caught in a shock trap: an x-ray skeleton crackling with sparks under a BZZZT! caption" width="49%">
</p>
<p align="center">
  <img src="docs/screenshot-bomb.jpg" alt="A bomb going off in the Armoury: a fireball, sparks and a KABOOM! caption" width="49%">
  <img src="docs/screenshot-menu.png" alt="Title screen styled as a classified case file: stencilled DOUBLE CROSS title, TOP SECRET stamp, polaroids of the agents and typed mission orders" width="49%">
</p>

## How a match plays

**The goal.** Four pieces of intel, a PASSPORT, CASH, MICROFILM and a KEYCARD,
are hidden in the furniture, one of each. Collect all four and walk out of the
**EXIT** (green on the mini-map). First one out wins.

**Searching.** Stand by furniture until it glows and press SEARCH. Without a
**BRIEFCASE** you can carry only one item: search with full hands and you swap,
leaving yours behind for someone else to find. There's one briefcase fewer than
there are agents, so somebody always goes without.

**Traps** (up to three each unless the host says otherwise, and only you can
see your own, though they still work on you):

| Trap | Where | Beaten by |
|---|---|---|
| **Bomb** | in furniture | Extinguisher |
| **Spring trap** | in furniture | Toolkit |
| **Shock trap** (fries you, skeleton and all) | in furniture | Rubber gloves |
| **Tripwire** | across a doorway | Wire cutters |
| **Glue trap** (just slows you down) | in furniture | Nothing: you wade through it |

Getting caught knocks you out for a few seconds, costs **20 seconds** and sends
any intel you're carrying flying into the furniture around the room. A glue
trap is kinder: you lose nothing, but for six seconds you can barely move. A
gadget is used up when it saves you, then turns up somewhere else in the base.

**Gadgets you use when you choose.** Each base also hides one of each of these.
While you're carrying one, its button appears (or press <kbd>R</kbd>):

- **Smoke bomb:** a cloud of smoke, and for eight seconds nobody can see you.
  Rivals' screens don't show you, and bots and auto-aim can't pick you out.
- **Bug:** plant it in the room you're in. From then on that room is ringed in
  green on your map, with a dot for each agent in it, and you're told when a
  rival walks in.

**Decoy intel.** One "piece of intel" in every base is a fake. Whoever finds it
sees one of the pieces they're missing, and it looks just like the real thing
in their hands. They only find out when they reach the exit and it won't open:
the decoy is exposed, and it's gone.

**Fighting.** Swing your cosh up close or fire a dart (three per life,
auto-aimed at a rival roughly in front of you). Three hits take an agent out:
they drop their intel, lose **30 seconds** and wake up back in their starting
room.

**Clocks.** Every agent has their own clock: 3, 4, 6, 8 or 10 minutes for a
two-agent game (set by the host), scaled up for the bigger bases. Under 30 seconds the
room's alarm light starts beating. If your clock runs out you're out of the
mission and your intel scatters; the last agent still in wins. Once you're
out, the camera follows the agents still playing, room by room, until the
match ends: **NEXT AGENT** (or <kbd>Tab</kbd>) switches who you're watching.

**Bombs.** Every agent carries three bombs, and they're for throwing or
hiding as traps, so each one is a choice: lob it now (**THROW**, <kbd>B</kbd>)
or rig a cupboard for later. You get three more each time you're taken out.
A thrown bomb arcs through the air for a moment (long enough to dodge, if
you're quick) and auto-aims at a rival in front of you. Where it lands, a
direct hit takes you out (Nacho too); within a floor square and a half it's
two hits, within two and a half squares one. Mind your own blast: it hurts
the thrower too. Bots lob them in fights; medium and hard bots keep clear of
their own blast, but easy bots aren't that bright and now and then blow
themselves up.

**Air vents.** Some rooms have a crawl-through vent that joins a room two or
more rooms away. Stand at one and press CRAWL. The ones you've used appear on
your mini-map.

**Nacho the dog.** Somewhere in the base is a kennel with Nacho in it: a
scruffy, ginger, very good boy. Search the kennel and he's yours. He follows
you everywhere, through doors and air vents, and sniffs round each room as
you go. He **growls** at trapped furniture and wired doorways (he never sets
them off) and **barks and wags his tail** at furniture with something hidden
in it; a paw print over the furniture shows you which is which. Anyone who
attacks you, or him, gets chased and bitten (each bite counts like a blow
from a cosh) for as long as they keep attacking; once they leave off for a
few seconds, so does he. He can be hurt, though: three hits (his health
shows over him) and he limps home to his kennel. He goes home too if you're
taken out. Either way he's nobody's dog until someone finds him again. Bots
look for him too, and use his nose.

In three matches out of four (and sometimes more than once), while he's out
with an agent (never at home in his kennel), Nacho stops for a **poo**
("hnnng…"), which takes a few seconds. He won't go while he's fighting, and if anyone starts
on him or his agent mid-poo he stops and goes for them (and tries again
later). What he leaves behind stays put until someone treads in it,
his own agent included: they skid, go feet-up and land flat on their back
with a squelch and a bang, seeing stars, taken out, and everything they're
carrying (intel, briefcase, gadgets) goes flying. The turd's gone, but they
stay smeared in it, with flies buzzing round them, for a good while after.
Medium and hard bots walk round turds; easy bots blunder straight into them.

<p align="center"><img src="docs/nacho.png" alt="Nacho, a scruffy ginger dog with long ears and a red collar, standing, trotting, sitting, sniffing, barking, growling and biting" width="80%"></p>

**The secure room.** One room in every base has red laser bars across its
doorways and a padlock on the map. Its doors only let you in while you carry
the real **KEYCARD** (they turn green for you); without it you bump into the
bars. There's always a piece of intel inside, and never the KEYCARD itself,
which can't get stuck in there. Anyone inside can walk out, and an air vent
into it is a way round the lock. Bots keep out until they have the keycard.

**Mission rules.** Whoever hosts (or plays the bots) sets the rules under
**SETTINGS → MISSION RULES**: the clock, how many **traps each** agent may have
set at once (1, 3 or 5), **briefcases** (the usual one fewer than agents, or
just one for everybody to fight over), whether the **exit** is on the map
from the start or **hidden** until someone walks into its room, and whether
there's a **secure room**.

**Taunts.** Press **TAUNT** (<kbd>T</kbd>) to gloat. Your agent does a little
jig, a speech bubble pops up ("Ha! Too slow!", "Catch me if you can!"…) and
there's a laugh, on every screen. Bots like to gloat after taking someone out.

**Your case record.** Every mission you play is added to your record on the
device: wins, escapes and your fastest, takedowns, rivals caught in your traps,
traps defused, intel found, ducts crawled, slips in Nacho's mess and more.
There are 14 **commendations** to earn, from IN FROM THE COLD (win a mission)
and HOIST BY YOUR OWN PETARD (walk into your own trap) to MASTER OF DISGUISE
(win as every character). New ones are typed onto the debrief, and **CASE
RECORD** on the title screen shows the lot.

**The base** is generated from a random number shared by every device, so
everyone sees the same map, and it's different every match. It grows with the
party: 3×3 rooms for two agents, 4×3 for three, 4×4 for four.

### Playing against bots

**TAKE ON THE BOTS** puts you against one, two or three computer agents that
play by the same rules: they have to search to find things, can carry one
item until they find a briefcase, remember what they've searched and set traps
of their own. **EASY** bots are slow, forgetful, ignore the air vents and now
and then walk into their own traps; **MEDIUM** ones learn the vents as they go;
**HARD** ones know every vent from the start and are quickest to pick a fight
with anyone carrying intel.

**SOLO TRAINING** is a guided first mission on a small, fixed base. A card at
the top of the screen tells you what to do next, and moves on once you've done
it: walk to the glowing furniture, search it, set a trap, take out a training
dummy, gloat, find the rest of the intel next door, get into the secure room
with the KEYCARD, and walk out of the exit. It doesn't count towards your
record, and the title screen suggests it until you've done it once.

Each bot also has a personality, shown on its name tag: a **TRAPPER** rigs
far more furniture and strings tripwires across doorways; a **BRAWLER** picks
fights whether or not you're carrying anything, and chases hard; a **SNEAK**
knows every air vent, uses them all, slips away from fights and comes back to
search wherever it hears intel go flying. With several bots, each gets a
different one.

One-player games can be paused (**PAUSE**, <kbd>Esc</kbd> or <kbd>P</kbd>):
the clocks stop and nobody moves until you resume. They pause themselves when
you switch away from the app.

## Look and sound

- **Disguises:** play as the classic spy, or as an **alien** in a space
  suit, a **monster** squeezed into a trench coat and fedora (fooling
  nobody), a clanking **robot**, a **gorilla** in a tuxedo (armed with a
  banana), a **ghost** in a sheet (with a ball and chain) or a **cardboard
  box** with legs and a pair of eyes peering out (swatting with a rolled-up
  newspaper). Pick one with ◀ ▶ under your photo on the title screen (or tap
  the photo). Whoever you are, you're in your seat's colour: the alien's
  suit, the monster's coat and hat band, the robot's paintwork, the gorilla's
  bow tie and cummerbund, the ghost's whole sheet and the box's parcel tape
  and label change to match. Each sounds different too: the alien squeaks,
  the monster rumbles and the gorilla booms. Bots stay spies.

<p align="center"><img src="docs/disguises.png" alt="A spy, then aliens, monsters, robots, gorillas, ghosts and boxes in different team colours" width="90%"></p>

- **Art from Blender:** the agents, furniture, floors and walls are 3D models
  built and rendered entirely by script, with normal maps, so the rooms' real
  2D lights (ceiling lamps, wall strips, screens, the exit's daylight,
  explosions, the alarm) shade every surface.
- **Effects:** fireballs and soot, spring launches, lightning and an x-ray
  skeleton for the shock trap, a duct cut-away when you crawl through a vent,
  screen shake, a moment of slow motion on knockouts, film grain, and an iris
  wipe between rooms.
- **Sound:** every effect and the music are synthesised by `tools/make_audio.py`,
  with no samples: wooden knocks and drawer thuds when searching, heel-and-toe
  footsteps on steel, layered explosions, a stuttering mains buzz, typewriter
  keys and rubber stamps. Sounds from other rooms are muffled through the walls.
- **Room tone:** each room has its own quiet background (air-conditioning,
  server racks with clicking relays, or dripping pipes), crossfading as you move.
- **Voices:** agents grunt when hit, cry out when knocked down, shriek when
  electrocuted and crow "ha-HAH!" when they win, each at their own pitch.
- **Music that reacts:** the spy-jazz loop is three loops played together. A
  shaker, toms and a low swell come in while a rival is in your room; driving
  hats, brass stabs and a rising riff come in when your clock is nearly out.
- **Spy-file screens:** the title screen is a case-file dossier, each match
  opens with a briefing that self-destructs, and ends with a stamped debrief
  with a timeline clipped to it: who found what, who trapped or took out whom,
  who ran out of time, and when the winner got out.
- **First person:** the **1ST PERSON** button (or <kbd>Tab</kbd>)
  switches to seeing the room through your agent's eyes: real 3D walls,
  floor and Blender-modelled furniture, with the other agents as *Doom*-style
  cut-outs from their sprite sheets. Through each doorway you see the next
  room (though not who's in it, which stays hidden as it does overhead), and
  beyond that, dim corridors fading into the haze, so the base carries on. The
  walls carry the same screens, maps, clocks and posters as overhead.
  W/S walk, ←/→ turn, A/D sidestep, Q/Z look up and down; on a touch screen
  the stick walks and turns, and you can swipe the right half to look around,
  up and down too. Overhead there are ceiling tiles, steel beams, strip
  lights, pipes and an air duct.
  Explosions, shocks, flying paperwork and the comic-book words happen in 3D
  too, your trap markers and tripwires show, and when you're stunned the
  view reels (or drops to the floor when you're taken out). On slower phones,
  turn off **Detailed first person** in SETTINGS for a lighter version (no
  rooms next door, still screens); if first person runs slowly for a few
  seconds, the game switches to it by itself and tells you.
- **Readable for everyone:** each agent has a shape as well as a colour
  (● Crimson, ▲ Cobalt, ■ Amber, ◆ Jade) on their name tag and clock, and new
  players get a few one-off tips on the ticker tape.

## Playing it

### Download

No GitHub account needed. Every update to `main` publishes a new
[**release**](https://github.com/petherin/doublecross/releases/latest), and these links
always fetch the newest one:

| | |
|---|---|
| **Android** phones and tablets | [⬇ DoubleCross.apk](https://github.com/petherin/doublecross/releases/latest/download/DoubleCross.apk) |
| **Mac** with Apple Silicon (M1 and later) | [⬇ DoubleCross-macOS-AppleSilicon.zip](https://github.com/petherin/doublecross/releases/latest/download/DoubleCross-macOS-AppleSilicon.zip) |
| **Mac** with an Intel processor | [⬇ DoubleCross-macOS-Intel.zip](https://github.com/petherin/doublecross/releases/latest/download/DoubleCross-macOS-Intel.zip) |
| **Windows** PC (64-bit) | [⬇ DoubleCross-Windows.zip](https://github.com/petherin/doublecross/releases/latest/download/DoubleCross-Windows.zip) |
| **Linux** PC (64-bit) | [⬇ DoubleCross-Linux.tar.gz](https://github.com/petherin/doublecross/releases/latest/download/DoubleCross-Linux.tar.gz) |

Not sure which Mac you have? **Apple menu → About This Mac** shows *Chip: Apple M…* or *Processor: Intel…*.

Older builds are on the [releases page](https://github.com/petherin/doublecross/releases).
Each build has a higher version number, so a new APK installs over the old one.
**Everyone in a match needs the same version**: the host turns away a device
running a different one and says which version each side has.

### On Android phones and tablets

1. On each device, download [**DoubleCross.apk**](https://github.com/petherin/doublecross/releases/latest/download/DoubleCross.apk)
   and open it. Android will ask you to allow installs from that source the first time.
2. Put all the devices on **the same Wi-Fi network**.
3. On one, type a codename and choose **HOST A MISSION**.
4. On the others, tap **JOIN AGENT …** under **INTERCEPTED TRANSMISSIONS** when
   the host appears. **FIND HOST** looks again straight away; **TYPE IP** is the
   fallback (the host's screen shows its address).
5. Once everyone's in the lobby (two to four agents), the host presses
   **START MISSION**. With four it starts by itself. With fewer, the host can
   tick **Fill the empty seats with bots** to make up the numbers: the bots
   play at the difficulty picked under **TAKE ON THE BOTS**, and run on the
   host's device.

Phones and tablets can play together: wide screens get a wider view, and on
small screens the controls and text are scaled up.

> Some routers (guest networks, many office and hotel Wi-Fi networks) stop
> devices seeing each other. If the host doesn't show up, try **TYPE IP**, or
> a phone hotspot.

If a joining device's Wi-Fi drops out mid-mission, it shows **SIGNAL LOST**
and keeps trying to get back through to the host. Meanwhile, everyone else
sees that agent faded, marked **NO SIGNAL**, where they stood. Their clock is
stopped (they get back the seconds it took to notice they'd gone), and nobody
can hurt them. They have **60 seconds** to get back in, and then they carry on
as the same agent, with everything they were carrying. If they don't make it,
they're out of the mission. Leaving on purpose (**LEAVE**, the back button, or closing
the app) takes you out of the mission straight away.

**If the host's device drops out, or the host leaves, the match carries on.**
The host keeps every device told who would take over, in seat order, and
keeps them up to date with the referee's private dice and timers. When the
host goes, the next device in line becomes the new host after a few seconds:
it referees, runs the bots, and holds everyone else's agents while their
devices reconnect to it ("SIGNAL LOST" for a moment, then a note saying whose
device is running the mission now). The old host's agent is held for it, as
for any dropped player, unless it left on purpose, in which case it's out. A
host left with nobody for 20 seconds assumes it's the one that's lost the Wi-Fi
and goes looking for the others, so if that's what happened it simply rejoins
as an ordinary player. (A phone that's also the Wi-Fi hotspot takes the whole
network with it, though, and then nobody can carry on.)

### As a Mac app

1. Download the zip for your Mac from the [Download](#download) table
   and unzip it to get **Double Cross.app**.
2. Drag it into **Applications**.
3. The app isn't signed with an Apple developer certificate, so the first time you open it macOS will
   refuse. Open **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to the
   Double Cross message. Or run this once in Terminal:

   ```bash
   xattr -dr com.apple.quarantine "/Applications/Double Cross.app"
   ```
4. When macOS asks whether Double Cross may find devices on your local network, click **Allow**.
   It needs that to find and join games.

A Mac can play against phones and tablets on the same Wi-Fi.

### On a Windows PC

1. Download [**DoubleCross-Windows.zip**](https://github.com/petherin/doublecross/releases/latest/download/DoubleCross-Windows.zip)
   and unzip it to a folder of your choice. Keep **DoubleCross.exe** and
   **DoubleCross.pck** together: the `.pck` is the game's data.
2. Double-click **DoubleCross.exe**. The game isn't signed with a code-signing
   certificate, so the first time Windows may say it protected your PC: choose
   **More info → Run anyway**.
3. If Windows Firewall asks whether Double Cross may use **private networks**,
   allow it. It needs that to find and join games on your Wi-Fi.

### On a Linux PC

1. Download [**DoubleCross-Linux.tar.gz**](https://github.com/petherin/doublecross/releases/latest/download/DoubleCross-Linux.tar.gz)
   and unpack it (`tar -xzf DoubleCross-Linux.tar.gz`).
2. Run **DoubleCross.x86_64** (double-click it, or `./DoubleCross.x86_64`). It
   needs OpenGL 3.3 graphics, which any desktop from the last decade has.
3. If you run a firewall, let it accept UDP on ports 47810–47812 so other
   devices can find and join your games.

PCs, Macs, phones and tablets can all play together on the same network.

### From source in Godot (Mac, Windows or Linux)

1. Install **Godot 4.3** from [godotengine.org](https://godotengine.org/download/archive/4.3-stable/)
   (the standard version, not .NET).
2. In Godot, choose **Import** and pick this folder's `project.godot`.
3. **Solo:** press ▶ and choose **TAKE ON THE BOTS** or **SOLO TRAINING**.
4. **Several players on one computer:** go to **Debug → Customize Run Instances…**,
   tick **Enable Multiple Instances**, choose 2–4 and press ▶. In one window
   choose **HOST A MISSION**. In each of the others choose **TYPE IP**, enter
   `127.0.0.1` and press **JOIN**. Then press **START MISSION** in the host's window.

## Controls

| Action | Touch | Keyboard | Gamepad |
|---|---|---|---|
| Move | Drag on the left half of the screen | WASD / arrow keys | Left stick / D-pad |
| Search furniture (it glows) | **SEARCH** | <kbd>E</kbd> or <kbd>Space</kbd> | A |
| Set a trap | **TRAP**, then pick one | <kbd>1</kbd> bomb · <kbd>2</kbd> spring · <kbd>3</kbd> tripwire · <kbd>4</kbd> shock · <kbd>5</kbd> glue | LB bomb · RB spring · Back tripwire · right-stick click shock |
| Cosh | **ATTACK** | <kbd>F</kbd> | X |
| Fire a dart | **FIRE** | <kbd>G</kbd> | Y |
| Throw a bomb | **THROW** | <kbd>B</kbd> | Right trigger |
| Crawl through a vent | **CRAWL** (appears at a vent) | <kbd>V</kbd> | B |
| Use a smoke bomb / plant a bug | **SMOKE** / **PLANT BUG** (appears while you've one) | <kbd>R</kbd> | |
| Taunt | **TAUNT** | <kbd>T</kbd> | |
| Switch overhead / first person | **1ST PERSON** / **OVERHEAD** (top bar) | <kbd>Tab</kbd> | Start |
| First person: turn / sidestep | Stick left/right, or swipe the right half | <kbd>←</kbd>/<kbd>→</kbd> turn · <kbd>A</kbd>/<kbd>D</kbd> sidestep | Right stick turns · left stick sidesteps |
| First person: look up / down | Swipe up or down on the right half | <kbd>Q</kbd>/<kbd>Z</kbd> or <kbd>Page Up</kbd>/<kbd>Page Down</kbd> | Right stick up/down |
| Pause (one-player games) | **PAUSE** (top bar) | <kbd>Esc</kbd> or <kbd>P</kbd> | |
| Skip the briefing | Tap | Any key | |
| Leave the match | **LEAVE** / Android back | Close the window | |

The keys are Godot input actions (**Project → Project Settings → Input Map**), so
they're easy to change.

**SETTINGS** on the title screen has music and effects volume, vibration,
first-person detail, **reduced motion** (no screen shake, slow motion, film
grain, flicker or iris wipes, and softer flashes), the **mission rules** (clock
length, traps each, briefcases, a hidden exit), and a button to see the
new-player tips again. **HOW TO PLAY** is the field manual, and **CASE RECORD**
your record and commendations.

## Ideas for what's next

Suggestions, roughly in the order they'd pay off. Nothing here is promised.

### Top five

1. **Play over the internet** with a join code, through a small relay server
   (it needs somewhere to run). Handing over to a new host would then work
   for internet matches too.
2. **More locks:** a second secure room in the bigger bases, opened by a
   different card.
3. **Team mode:** two against two, sharing a briefcase and escaping together.
4. **Power cuts:** now and then the whole base goes dark for twenty seconds;
   torches only, and traps are harder to spot.
5. **Even more gadgets:** a grappling hook over a trapped doorway, a fake
   moustache that makes bots mistake you for one of their own.

### Gameplay

- **Bots that learn from you:** a bot that notices which rooms you favour and
  lays traps there.

### Look and feel

- **Doors and drawers that open:** animated doorways, and furniture doors that
  swing open when searched (a second Blender render of each piece).
- **More disguises:** a pirate, a penguin, a knight in armour.
- **More taunts:** a wave, a shrug or a shaken fist, picked from a wheel.
- **A guided first mission** with the bot, instead of tips alone.

### Reaching more players

- **Store releases:** Google Play (needs a release signing key and a developer
  account), and a signed, notarised Mac app so macOS stops warning about it
  (needs an Apple developer account).
- **More platforms:** Godot can also build for iPhone and iPad (it needs an
  Apple developer account to install them).
- **Remappable controls** in SETTINGS, full gamepad navigation of the menus,
  and **translations** of the on-screen text.

### Under the hood

- **Profiling on low-end Android** phones for frame rate and battery use.
- **Screenshot tests** in CI, comparing key screens against approved images so
  visual changes are caught in review.

## How it's built

- **[Godot 4.3](https://godotengine.org/)** using GDScript and the *Compatibility*
  renderer, so it runs on older devices too. Everything except the main scene is
  built in code.
- **Networking:** the host runs the match over ENet on UDP port `47810` and
  referees every search, trap, hit and escape, so all devices agree. Hosts
  announce themselves on UDP port `47811`, and joiners also probe every address
  on their subnet on port `47812` (many Android phones ignore broadcasts).
  Each device sends its agent's position 20 times a second, stamped with the
  time it was sent. Other devices draw that agent about a tenth of a second
  behind (more on a jittery line), gliding between updates, so a lost or late
  one doesn't show. A dropped connection is noticed within 4–10 seconds. A
  player is known by the id they started the match with, so a device that
  rejoins as a new connection gets its own agent back. If the host goes, the
  devices work through the same rota (the old host for a few seconds, then the
  takeover order the host shared); whoever's turn it is opens the game port and
  becomes the host (`scripts/game/handover.gd`).
- **Isometric projection:** the game logic happens on a flat floor plan and the
  renderer projects it to isometric. Controls are screen-relative.
- **Reproducible matches:** the base, the bots' decisions and the referee's dice
  all come from the match's seed, so a given match replays exactly (handy for tests).

```
scripts/
  main.gd               menu ⇄ lobby ⇄ match flow
  core/                 autoloads and shared data
    net.gd                hosting, joining, discovery, version check ("Net")
    settings.gd           saved player settings ("Settings")
    sound.gd              effects, music layers, room tone, audio buses ("Sound")
    world.gd              the seeded base: rooms, furniture, items, vents, exit
  game/                 one match
    game.gd               setup, input, shared match state, network endpoints
    referee.gd            the rules: searches, traps, doors, hits, clocks
    event_presenter.gd    shows each event on this device: animation, text, sound
    agent.gd              one spy: movement, sync, sprite drawing
    bot.gd                computer opponents (room routing + AStarGrid2D)
    tips.gd               one-off tips for new players
  render/               drawing the room
    room_view.gd          isometric renderer and depth sorting
    room_effects.gd       explosions, springs, sparks, hits, dust
    wall_decor.gd         screens, maps, clocks and posters on the walls
    room_lights.gd        real 2D lights; light_layer.gd adds glows and shafts
    art.gd, grain.gd      shared textures, film grain
  ui/                   menus and HUD
    menu.gd               the dossier title screen and lobby
    hud/                  in-match HUD, briefing, debrief, duct view, iris wipe
    style.gd, icons.gd    paper, stamps, fonts, drawn icons
    joystick.gd, action_button.gd, ui.gd   touch controls, screen sizing
tests/
  smoke.gd              every script compiles, inputs mapped, 300 seeds of base rules
  bot_match.gd          a full match against 1–3 hard bots must end in an escape
                        (--spectate: you're put out, and the camera must follow them)
  bombs.gd              thrown bombs: the shared supply of three, direct hits,
                        damage by distance, hurting the thrower, Nacho, refills
  nacho_poo.gd          his poo: squats, leaves a turd, stops if attacked, won't
                        start mid-fight or unowned; treading in it takes you out,
                        kit and all, and it's gone; easy bots blunder into them
  nacho.gd              Nacho: found in his kennel, sniffs out an item and a trap,
                        follows to the next room, bites an attacker until they stop,
                        taken out by three hits, goes home and is anyone's to find
  handover_match.gd     a host and two joiners (three processes); the host is
                        killed (--mode=crash) or leaves (--mode=leave) mid-match:
                        one joiner must take over and run the bot, the other
                        reconnect to it and see the bot moving
  net_match.gd          a real host and joiner (two processes) with bots in the
                        empty seats: the host runs them, the joiner sees them move
                        (--rough: through udp_proxy.py, which loses 10% of packets,
                        lags the rest and then cuts out for 14 s: the joiner must
                        rejoin as the same agent, with its clock held, and nobody
                        may jump about)
  udp_proxy.py          a bad network to put between a joiner and the host
  rules.gd              the host's rules: traps each, one briefcase, hidden exit
  locked.gd             the secure room: shut without the KEYCARD, open with it,
                        the keycard never locked in, bots keep out, rule turns it off
  training.gd           SOLO TRAINING: each step moves on once it's done
  gadgets.gd            glue slows you, smoke hides you, a bug watches a room,
                        decoy intel is exposed at the exit
  record.gd             taunts; your record and commendations, filed at the end
  skins.gd              every disguise has its art; players appear as what they
                        chose, in their colour; unknown choices fall back to the spy
  rejoin.gd             smooth movement despite lost and late updates; a dropped
                        player held, clock stopped, unhurtable; back as a new
                        connection; out if not back in time, or if they quit
tools/
  make_audio.py         synthesises every sound, voice, ambience and music loop
  blender/              models and renders agents, furniture and room surfaces
  thin_macos_template.py  splits Godot's universal Mac template per processor
```

### Tests and CI

Every push and pull request runs `gdlint` over the scripts, the smoke test, and
bot matches with two and four agents, and one where you're out and the camera
must follow the bots, and network matches between two processes, one over a
deliberately bad connection that drops out (GitHub Actions, `.github/workflows/android.yml`).
Only after a change reaches `main` are the APK, both Mac apps and the Windows and Linux builds built and
published as a release. To run the tests yourself:

```bash
godot --headless -s res://tests/smoke.gd
godot --headless --fixed-fps 60 -s res://tests/bot_match.gd -- --bots=3 --seed=7
godot --headless -s res://tests/net_match.gd -- --role=host &
godot --headless -s res://tests/net_match.gd -- --role=join
python3 tests/udp_proxy.py --blackout 20:14 &
godot --headless -s res://tests/net_match.gd -- --role=host --rough &
godot --headless -s res://tests/net_match.gd -- --role=join --rough --port=47820
```

### Re-rendering the art in Blender

Every piece of 3D art is built, posed and rendered by script, using Blender 4.2
as a Python module:

```bash
python3.11 -m venv .blendenv
.blendenv/bin/pip install bpy==4.2.0 pillow
.blendenv/bin/python tools/blender/build_agents.py                 # all four agents
.blendenv/bin/python tools/blender/build_agents.py --only amber    # just one
.blendenv/bin/python tools/blender/build_agents.py --only alien,monster,robot   # the disguises
.blendenv/bin/python tools/blender/build_crawl.py                  # duct-crawl sheets (disguises: one per colour)
.blendenv/bin/python tools/blender/build_dog.py                    # Nacho (sprites and duct sheet)
.blendenv/bin/python tools/blender/build_furniture.py --only safe  # furniture
.blendenv/bin/python tools/blender/build_rooms.py                  # floor and wall surfaces
```

`tools/blender/agent_model.py` sculpts each spy procedurally: a body skinned
around a jointed skeleton (so knees and elbows really bend), a head with a big
spy nose, brows, smirk and shades, a snap-brim fedora, a belted trench coat,
gloves and polished shoes. `build_agents.py` poses it and renders 8 directions
of every animation (idle, walk, run, search, crouching to set a trap, cosh
swing, a two-way flinch, a dizzy sway after a trap, falling and lying flat,
victory) with ink outlines from an orthographic camera at the game's isometric
angle, plus a normal map for every frame, then `pack_sprites.py` trims and packs
the frames into compact atlases. Add `--preview` for small, quick renders.

The disguises (`tools/blender/skins.py`) share the spy's skeleton and poses,
so they move just the same; only their bodies differ. The alien swings a ray
gun, the monster a bone and the robot a spanner. Each is rendered once, with
the parts that show whose it is (suit, coat, paintwork) in plain grey.
Alongside each frame, a mask of those parts goes into a third atlas
(`agent_<skin>_t.png`, at half size, like the normal maps), and the game draws that layer over the agent tinted
in the player's colour. Four colours of every disguise would have taken four
times the rendering and download size.

<p align="center"><img src="docs/agent-turnaround.png" alt="The crimson agent from eight directions, plus walk, search, swing, hurt and knocked-down poses" width="90%"></p>

`build_dog.py` does the same for Nacho (`dog_model.py`): skin-modifier body,
legs and tail over a posable dog skeleton, a sculpted head with beard, long
ears, brown nose and a jaw that opens to bark, and Blender's own rendered hair
(curled, clumped and roughened) for his wiry ginger coat. He's rendered with
the agents' camera in seven animations (idle, trot, sniff, sit, bark, growl,
bite), plus a side-on trot for the air-duct cut-away.

`build_furniture.py` models every piece (desk with monitor and mug, control
console, filing cabinet, lockers, TOP SECRET crate, bookcase, safe, potted plant,
gadget rack, sofa, and Nacho's kennel) in game units and renders it for each wall it can stand
against, at exactly the game's scale so the sprites line up with the collision
boxes. `build_rooms.py` renders the steel tread-plate floor and riveted wall
panels as tiling textures with normal maps.

### Regenerating the audio

```bash
python3 tools/make_audio.py              # everything
python3 tools/make_audio.py zap boom     # just these effects
python3 tools/make_audio.py music        # the three music loops
python3 tools/make_audio.py ambience     # the room-tone loops
```

It needs `numpy`, and `ffmpeg` for the Ogg loops.

### Building the apps yourself

Install the Android SDK and OpenJDK 17, set their paths in **Editor → Editor
Settings → Export → Android**, then use **Project → Export…**. The Mac presets
need the single-processor templates that CI makes with `tools/thin_macos_template.py`.
The **Windows** and **Linux** presets use Godot's standard 64-bit templates; on
Windows the game's data goes in `DoubleCross.pck` beside the `.exe`.

`android/debug.keystore` is a throwaway **debug-only** signing key (password
`android`). It's committed so every build is signed the same way and installs
over the previous one. Never use it for a store release.

## Fonts

- **Black Ops One** by James Grieshaber (SIL Open Font License 1.1)
- **Special Elite** by Astigmatic (Apache License 2.0)
- **Courier Prime** by Quote-Unquote Apps (SIL Open Font License 1.1)

The fonts and their licence files are in `assets/fonts/`. They're covered by
their own licences, not by this project's.

## Acknowledgements

Double Cross is inspired by **Spy vs. Spy** (1984), the computer game by
First Star Software based on Antonio Prohías's *Spy vs. Spy* comic strip in
*MAD* Magazine, and by the many happy hours spent playing it split-screen on
8-bit machines.

Double Cross is an independent, original fan project. It does not use any
artwork, characters, names, music or code from Spy vs. Spy, and is not
affiliated with, endorsed by or connected to First Star Software, *MAD*
Magazine, DC Comics or Warner Bros. *Spy vs. Spy* is a trademark of its
respective owners.

## Licence

Copyright © 2026 petherin. **All rights reserved.** The code is public so you can
look at it, but you may not copy, reuse, modify or distribute any of it without
written permission. See [LICENSE](LICENSE).
