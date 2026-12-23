# New areas for Shadow Tower

A mod can add up to 152 areas to the game, each with a map you make in Blender or any program that writes glTF.

1. Put the `.glb` file in the project's folder.
2. In the Verdot dock, press **New Area...** and choose it. The area gets the file's name (`hall.glb`:
   `hall`), and opens with a node called Start on its floor.
3. Move Start to where the player comes in, and turn it as you would a camera.
4. Add creatures, objects and items from the dock. **Add Creature From Area...** makes a kind of the
   game's a new kind of your mod's: change its name, strength and looks in Items and Kinds, and put it in any area.
5. Select the area's root node to change what players see it called (Title), its light, sounds and music in the Inspector. Light Colour, Brightness and
   Sight change the light you chose; Title File is a square picture on black that shows as the player comes in, in 16 colours.
6. **Add Light** adds a place with a light of its own: a room or a passage, lit so while the player is in it. It works in the game's areas too.
7. Save, then press **Play Here**.

When you change the `.glb` file, save the area again: the map is made again from it.

Players get to the area through a warp: add Object 1, 2 or 3 anywhere and choose the area under Leads To Area in the
Inspector. Leads To Place is where they come out, 0, 0, 0 being Start; an area of the game's needs a place. A script can take them
there too, `game.enter("my-mod/hall")` to Start or `game.warp("my-mod/hall", place)` to another
place in it, or, while testing, from the teleport list. `my-mod` is the mod's folder in `mods`.

An area is a folder, `areas/hall`, in the mod. An older project's areas with numbers (7, 16...) go on working as they are.

## Making the map

- One metre in the file is one metre in the game. The player's eyes are 1.6 m above the floor.
- The game shows a face from its front only. Turn walls to face into the room.
- Everything is both seen and walked on, unless a name says otherwise:

| In a node's name | |
| --- | --- |
| `-nocol` | seen, but the player walks through it |
| `-colonly` | not seen, but the player is stopped by it |
| `-noimp` | left out |

| In a floor material's name | |
| --- | --- |
| `water` | the player stands in it, on what is under it |
| `acid` | like water, and it hurts |
| `poison`, `lava`, `fire` | solid, and it hurts |

- A material that is see-through (Blend) shows half of what is behind it.
- Pictures may repeat over a face; the face is then cut into one piece for each repeat, so use big faces and few repeats.

## What the game has room for

The dock says which of these a map goes over.

- 512 cells of 4.096 m that have something in them, and 256 that differ. Pieces that repeat at steps of 4.096 m count once, also when
  they are turned by quarters.
- Four pictures of 256 by 256 pixels in all, or as many smaller ones. Larger ones are made smaller.
- 250 m to each side of the file's origin.

Objects of the game's that take their pictures from an area of the disc, such as its doors, cannot be put in a new area.
Give an object kind a model of your own instead (Items and Kinds, Drawn With).
