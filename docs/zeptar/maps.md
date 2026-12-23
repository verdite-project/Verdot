# Changing the game's maps

An area of Shadow Tower is made of blocks, each 4.1 m wide and deep. In the editor they are nodes under Blocks.

1. Open the area and tick **Edit Map** in the dock. Until then the map cannot be picked by accident.
2. Pick a block in the view. Move it, turn it, copy it with Ctrl+D, or delete it. It stays on the 4.1 m grid by itself.
3. To take rooms from another area, open that area too, tick Edit Map, copy the blocks (Ctrl+C) and paste them under Blocks in yours.
   Creatures, objects and items can be pasted the same way.
4. **Add Map Piece From File** puts a glTF file's map into the area. How to model one is in [new-areas.md](new-areas.md).
5. Tick **Show Collision** to see floors and walls, save, and press **Play Here**.

**New Empty Area** adds an area without a map, to be put together from such pieces.

The dock counts the blocks: an area has room for 512. Above 271 corners to walk on round one place, a block is left out; the game's log
says which. The mod holds only which blocks of which area they are, never the game's own models.
