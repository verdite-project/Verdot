# Stories for Holyland, without a script

In the Verdot dock's Mod tab, press **Story**. The Inspector shows the mod's story, and saves it as you change it.

- **Events**: when something happens, and the steps done then. Someone to talk to is an event `Creature Used` with a step `Say` or `Ask`.
- **Steps**: lists of steps with a name, which the step `Run` does from anywhere, such as a question to come back to.
- **Shops**: opened by the step `Shop`, and paid in gold, or in an item.
- **Quests**: what there is to do, in stages. The step `Quest` brings one to a stage, and the step `Journal` shows them all, from a key of
  the mod's for one.
- **Music**: your own `.ogg` or `.wav` files in the mod's folder, each with where and when it is heard. The step `Play` plays a sound of
  yours once, from a place if you give one.
- **Films**: the step `Film` shows the game from a place you choose, looking at another, and moves there in the seconds you give; the player
  stands still, unhurt, until `Film End`. Put `Wait` steps between for as long as each picture is to be seen.
- **People**: creatures that stand, walk a path, wander or follow the player, and fight only when you say so. They are kinds of your own
  with **Thinks** on.

`smith` is the kind with that name in your mod; `kind 107` is any creature of the game's kind 107; a number is the creature with that number
in its map, so say which **Map** the event is for.

Of several events for one creature, the first whose conditions hold happens. Put what is said last at the bottom, without conditions.
Mark what has happened with the step `Mark` and ask for it with the condition `Marked`.

What is wrong with the story is said in the dock when it is saved. **Play Here** plays it.
All there is: `docs/port/MOD_STORIES.md` in Holyland.
