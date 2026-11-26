# Patrick

A Roblox horror-comedy game in the style of Granny. You're lost in a maze: collect the lettuce and escape before **Patrick** the hare catches you. Every so often you'll hear "Patrick!" echo through the maze.

## Status

- [x] Patrick NPC: patrol, chase (line of sight + pathfinding), search, catch
- [x] "Patrick!" voice call (random interval + on spotting a player)
- [x] Sprint with stamina
- [ ] Maze
- [ ] Lettuce collection
- [ ] Exit door
- [ ] Menus

## Opening it

Open `Place2.rbxl` in Roblox Studio. The `.rbxl` is the source of truth; `src/` holds copies of the scripts so the code is readable on GitHub.

## Layout

```
ServerStorage/NPCs/Patrick                   Patrick template (tagged "Patrick")
ServerScriptService/NPC/PatrickController    gives every tagged Patrick in Workspace an AI
ServerScriptService/NPC/PatrickAI            Patrol / Chase / Search state machine
ReplicatedStorage/Config/PatrickConfig       Patrick's speeds, sight range, call timing...
ReplicatedStorage/Config/PlayerConfig        walk/sprint speeds, stamina
StarterPlayer/StarterPlayerScripts/Sprint    hold Shift to sprint
StarterGui/StaminaGui                        stamina bar
Workspace/Waypoints                          Patrick's patrol points (move/add parts freely)
Workspace/Map/TestArea                       temporary test walls
```

## Tweaking

All gameplay numbers are in the two config modules in `ReplicatedStorage/Config`.
