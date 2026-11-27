# Patrick

A Roblox jump-scare horror game in the style of Granny. You're trapped in a pitch-dark, backrooms-style maze full of broken furniture and things that shouldn't float. Find 4 pieces of lettuce to unlock the exit before **Patrick** the hare finds you. Every so often you'll hear "Patrick!" echo through the halls.

## Features

- **Patrick's AI**
  - **Patrol:** he hunts. He keeps heading for spots near players, routing through the maze layout itself.
  - **Chase:** line-of-sight vision plus pathfinding.
  - **Search:** he goes to where he last saw you and looks around.
  - **Hearing:** he hears players sprinting.
  - **Catch:** a full-screen jump scare.
- **The maze:** a 17×19 layout taken from a design image, with dark walls lined with RGB LED strips and graffiti. Above it is a backrooms drop ceiling with dead and flickering lights, and the whole place is filled with haze.
- **Decoration:**
  - broken desks, torn couches, toppled chairs and filing cabinets, and TVs that play static
  - paradoxical props: floating chairs, chairs on the ceiling, impossible chair towers, desks sunk into walls, doors to nowhere
  - blood and broken glass
- **Horror effects:**
  - tunnel vision that tightens as Patrick approaches
  - a "PATRICK CAN SEE YOU" banner with red screen edges while he's chasing you
  - layered music that crossfades from calm to tension to chase by distance
- **Safe rooms:** green-lit rooms where Patrick can't see, catch or enter.
- **Movement:**
  - sprint with stamina
  - crawl through vents (Patrick can't fit, and it's harder for him to spot you)
  - climb through smashed gaps in walls
- **Objective:** a shared lettuce counter, an exit door that opens at 4/4, and an escape screen.

## Controls

| Key | Action |
|---|---|
| WASD | Move |
| Shift (hold) | Sprint |
| C / Ctrl | Crawl (toggle) |
| E (hold) | Climb through a gap |

Mobile and gamepad get on-screen buttons and equivalents.

## Status

- [x] Patrick NPC, hunting, hearing, jump scare
- [x] Maze, decoration, lighting, music
- [x] Lettuce, exit door, escape
- [x] Sprint, crawl, climb
- [ ] Round reset (lettuce and door currently stay collected/open until the server restarts)
- [ ] Menus
- [ ] Sound effects (pickups, door)

## Opening it

Open `Place2.rbxl` in Roblox Studio. The `.rbxl` is the source of truth. `src/` holds copies of every script, so the code is readable on GitHub.

## Layout

```
ReplicatedStorage/Config/        PatrickConfig, PlayerConfig, MusicConfig  <- all the tuning numbers
ReplicatedStorage/Shared/        SafeZones (shared server/client check)
ReplicatedStorage/Remotes/       Jumpscare, SetCrawl
ServerScriptService/NPC/         PatrickController, PatrickAI, MazeNav
ServerScriptService/Game/        ObjectiveService (lettuce/exit), MovementService (crawl/climb)
ServerStorage/NPCs/Patrick       Patrick template
ServerStorage/Maze/              MazeLayout (data), MazeBuilder, PropFactory  <- level generator
StarterPlayer/StarterPlayerScripts/
                                 Sprint, Crawl, HUD, TunnelVision, Jumpscare, Music, MazeAmbience
StarterGui/                      HUD, StaminaGui
```

## Changing the maze

The level is generated. Edit `ServerStorage/Maze/MazeLayout` to move the lettuce, safe rooms, shortcuts or patrol points, or the decoration settings at the top of `MazeBuilder`. Then run this in the Studio command bar:

```lua
require(game.ServerStorage.Maze.MazeBuilder:Clone()).Build()
```

## Updating `src/`

After saving in Studio, re-export the scripts from the place file:

```sh
python3 -m venv .venv && .venv/bin/pip install -r tools/requirements.txt
.venv/bin/python tools/export_scripts.py Place2.rbxl src
```

## Credits

Music: free Roblox-licensed tracks from the Creator Store ("Low Drone 19" and "The Fear Within" by APM, and "Horror Chase").
