# Floorbreak (working title)

**Animal SWAT.** A first-person breach-and-clear game for Roblox: you're a
chunky low-poly duck cop working your way up a tower block floor by floor,
kicking doors and taking down the goat gang in slow motion.

So far there's the movement (walking, sprinting, crouching, sliding, camera
feel, kicking doors open with a burst of slow motion) and the **tower**: a run
of five floors, each one a freshly generated set of rooms.

## How a run works

1. You arrive on **Floor 1** in a corner room.
2. **Clear every room.** Goats stand guard in the rooms. A room is cleared
   when every goat in it is down (an empty room clears when you walk in). The
   top-left panel shows rooms cleared and goats left. Some doorways have doors
   to kick, some are open.
   - Goats that see you turn, take a moment, then shoot. Their bullets are
     slow enough to see, and crawl in slow motion.
   - Kicking a door makes nearby goats turn toward it, but the surprise
     slows them down. That's your slow-motion window.
   - If you go down, the floor restarts with the same layout.
3. When the last room is clear the **stairs** (the glowing pad, red while
   locked) turn green. Step on them to go up a floor.
4. Floors get bigger and have more doors as you climb. Each floor has its own
   look (offices, apartments, warehouse) and a timer at the top right. Office
   floors are big dim open-plan rooms with rows of desks, typewriters, old
   monitors, filing cabinets, plants and fluorescent strip lights.
5. Clear the **top floor** and you get your times and doors kicked, then a new
   random tower starts.

Everything here is original: our own name, look, and code.

## Controls

| Key | Action |
| --- | --- |
| W A S D | Move |
| Shift (hold) | Sprint |
| Ctrl (hold) or C (toggle) | Crouch |
| Crouch while sprinting | Slide |
| Space | Jump (jumping out of a slide keeps your speed) |
| F | Kick the door you're looking at (starts slow motion) |
| Left click | Shoot (hold to keep firing) |
| R | Reload |

To try movement on the old fixed test hallway instead, set
`Config.Levels.Mode = "Sandbox"`. There, the green **RESET DOORS** pad next to the
spawn puts every door back.

## Quickest way: copy and paste (no extra tools)

The `copy-paste/` folder has the whole game in three files. In Roblox Studio:

1. In **ReplicatedStorage**, add a **ModuleScript** named `Config` and paste in `copy-paste/1-Config.lua`.
2. In **ServerScriptService**, add a **Script** named `Server` and paste in `copy-paste/2-Server.lua`.
3. In **StarterPlayer > StarterPlayerScripts**, add a **LocalScript** named `Client` and paste in `copy-paste/3-Client.lua`.
4. Press **Play**.

These files are made from `src/` by `tools/bundle_copy_paste.py`. Rojo (below) is
nicer once you start editing a lot, because changes sync live.

## How to try it in Roblox Studio with Rojo

You only need to do steps 1 to 3 once.

1. **Get the code.** On this repo's GitHub page click the green **Code** button,
   then **Download ZIP**, and unzip it somewhere you'll find it again.
2. **Install VS Code and the Rojo extension.** Rojo is the free tool that copies
   this code into Studio.
   - Install [Visual Studio Code](https://code.visualstudio.com/).
   - In VS Code open the **Extensions** panel (the four squares on the left),
     search for **Rojo**, and install the one by *evaera*.
   - Open the unzipped folder in VS Code (**File > Open Folder**).
   - Click **Rojo** in the bottom bar (or press Ctrl+Shift+P and run
     *Rojo: Open menu*). If it asks to install Rojo, say yes. Then also choose
     **Install Roblox Studio plugin**.
3. **Restart Roblox Studio** so it picks up the new plugin.
4. **Start Rojo.** In VS Code open the Rojo menu again and click
   **default.project.json**. It now says Rojo is serving.
5. **Connect Studio.** In Studio create a new **Baseplate** place. Go to the
   **Plugins** tab, click **Rojo**, then **Connect**. The scripts appear under
   ReplicatedStorage, ServerScriptService and StarterPlayer.
6. **Press Play** (F5). Floor 1 of the tower builds itself when the game starts.

While Rojo is connected, any change you save in VS Code shows up in Studio right
away. Stop the game and press Play again to try it.

## Tuning the feel

Every number that shapes the feel lives in
[`src/shared/Config.luau`](src/shared/Config.luau): walk and sprint speed,
slide length, head bob, camera tilt, field of view, slow-motion strength and
length, how hard doors fly. The tower lives in `Config.Levels`: how many
floors, how many rooms each has, how many doorways get doors, room sizes, and a
`Seed` (set it to any number other than 0 to get the same tower every time).
`Config.PlayerAnimal` picks your animal ("Duck", "Monkey", "Sheep" or
"Squirrel"), `Config.Gun` tunes your pistol, and `Config.Enemies` tunes the
goats: how many per room, how far they see, how fast they react and shoot.
Change a value, save, and press Play again.

## How it's put together

```
src/
  shared/              -> ReplicatedStorage.Shared
    Config.luau          all tuning values
    TimeScale.luau       shared slow-motion clock
    Animals.luau         the low-poly animals (duck, goat, monkey, sheep, squirrel)
  server/              -> ServerScriptService.Server
    Main.server.luau     starts everything, sets first-person camera
    Levels.luau          the tower run: rooms cleared, stairs, next floor, restarts
    Avatar.luau          dresses each player as their animal
    Enemies.luau         the goat gang: guarding, spotting you, shooting, falling over
    Combat.luau          checks your shots and deals damage
    FloorGen.luau        builds one random floor (rooms, doorways, props)
    Build.luau           shared building pieces: walls, doors, lamps, signs
    Furniture.luau       office furniture: desks, chairs, cabinets, plants, strip lights
    TestMap.luau         the fixed test hallway (Sandbox mode)
    Doors.luau           checks kicks, flies doors, starts slow motion
    SlowMo.luau          drops time scale, holds, eases back
  client/              -> StarterPlayer.StarterPlayerScripts.Client
    Main.client.luau     starts every client system
    Movement.luau        walk, sprint, crouch, slide, landing
    CameraFeel.luau      head bob, tilt, landing dip, FOV, kick punch
    SlowMoEffects.luau   colour, blur and sound pitch during slow motion
    Breach.luau          door targeting and the F key
    Hud.luau             crosshair, kick prompt, controls hint
    LevelHud.luau        floor, rooms, goats left, health, timer, banners, results
    Gun.luau             your pistol: paws in first person, shots, reload, hit marker
```

**Slow motion.** Roblox can't slow down its own physics, so the server keeps a
`TimeScale` attribute on ReplicatedStorage (1 = normal, 0.25 = slow motion).
Anything that moves over time multiplies its time step by it: flying doors now,
enemies and bullets later. The player slows a little less than the world so a
breach still feels in your control.

## Known limits (for now)

- Crouching lowers the camera but not the body's collision box yet, so you
  can't crawl under things.
- Slow motion is shared by everyone in the server, which suits single player
  and small co-op.
- Goats stand still and turn; they don't walk around or take cover yet.
- The animals are rigid (no walk animation yet).
- Floors are grey-box: plain blocks and colours, no textures yet.
