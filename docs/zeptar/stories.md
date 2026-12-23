# Stories for Shadow Tower, without a script

In the Verdot dock's Mod tab, press **Story**. The Inspector shows the mod's story, and saves it as you change it.

- **Events**: when something happens, and the steps done then. Someone to talk to is an event `Creature Used` with a step `Say` or `Ask`.
- **Steps**: lists of steps with a name, which the step `Run` does from anywhere, such as a question to come back to.
- **Shops**: opened by the step `Shop`.
- **Quests**: what there is to do, in stages. The step `Quest` brings one to a stage, and the step `Journal` shows them all, from a key of
  the mod's for one.
- **Music**: your own `.ogg` or `.wav` files in the mod's folder, each with where and when it is heard. The step `Play` plays a sound of
  yours once, from a place if you give one.
- **Films**: the step `Film` shows the game from a place you choose, looking at another, and moves there in the seconds you give; the player
  stands still, unhurt, until `Film End`. Put `Wait` steps between for as long as each picture is to be seen.
- **People**: creatures that stand, walk a path, wander or follow the player, and fight only when you say so.

Things are named as you named them: `smith` is the creature with that id, or of that kind, in your mod. The game's own go by number, which
the Inspector lists with their names.

Of several events for one creature, the first whose conditions hold happens. Put what is said last at the bottom, without conditions.
Mark what has happened with the step `Mark` and ask for it with the condition `Marked`.

What is wrong with the story is said in the dock when it is saved. **Play Here** plays it.
All there is: `docs/MODS.md` "A story without code" in Zeptar.
