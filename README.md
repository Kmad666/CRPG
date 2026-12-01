# CRPG: Ogre

## ▶ [Play in your browser](https://kmad666.github.io/CRPG/play/)


A CRPG inspired by classic Fallout and modernized like Disco Elysium. Built in Godot 4.3 with the Compatibility renderer, low poly, and tuned for the browser on integrated graphics (Ryzen 5 PRO 8540U / Radeon 740M).

**Setting:** the apocalypse is still happening. The air is poison and the land wants you dead. You are an Ogre in a Horde that rules the waste, where might makes right. Psionic Ogres rule over the rest. Every ogre hides head to toe in a hooded robe with a rope belt.

## Controls
| Input | Action |
|---|---|
| Left click | Walk / interact (talk, take, use, open, go through) |
| Hold left click | Keep walking toward the cursor |
| Right click | Examine from anywhere (on doors: open/close) |
| WASD / arrows | Walk |
| Mouse wheel | Zoom |
| C / I / J | Character / Inventory / Journal |
| K / L | Quick save / quick load |
| 1-9 | Pick a dialogue option |

## Systems
- **Interaction:** hover to highlight, then examine, pick up, use, talk or open doors.
- **Pathfinding:** grid A* that keeps hulking ogres clear of furniture, with smoothed paths.
- **Areas & doors:** the desert and your hut. The hut has a door that opens and closes, and you walk through it to leave.
- **Stats:** Peace, Violence and Cunning. Everyone starts at 1.
- **Progression:** linear and quest-driven. Each quest ends with a violent, peaceful or cunning choice, which gives **+1 to that stat** plus perks from the experience. There's no perk micromanagement.
- **Checks (Fallout: New Vegas style):** options show their requirement, like `[VIOLENCE 2]`. If you don't meet it, the option stays visible but greyed out, with what you have.
- **Conflict (Disco Elysium style):** fights play out in dialogue, not a combat system.
- **Dialogue:** branching trees, with hidden conditions and visible threshold checks.
- **Quest journal**, **reputation** (Horde, Psion Masters, Strays), **simple list inventory**.
- **World-state flags:** see the example below.
- **NPCs:** they wander near home and can start a conversation themselves when you get close.
- **Save/load:** JSON in `user://`. In the browser it's kept in the browser's storage.

### World-state example: what happens to Bolg
Bolg demands the Glass Eye you dig out of the sand. How you settle it sets a flag the world remembers:

| Choice | Flag | Stat | What changes |
|---|---|---|---|
| Crush his throat | `bolg_dead` | +1 Violence | Bolg is gone and his rope belt lies in the sand to pick up |
| Leave him breathing | `bolg_spared` | +1 Peace | Bolg stays, and later points you to the Listening Stone |
| Tell him the glass is cursed | `bolg_tricked` | +1 Cunning | Bolg is buried to the chest in a far dune, waiting for sunset |
| Make him your informant | `bolg_informant` | +1 Cunning | Bolg "spies" for you |

Later, the Psion Master speaking through the **Listening Stone** in your hut says something different for each flag. That's the next quest, and it gives another stat point.

## Editors (from the title menu)

### Level Editor
Build levels for the story without touching code.
- **Palette (left):** Ogre NPC, Spawn Point, Doors (Door, Tent Flap, Exit Marker), Nature, Clutter, Structure, and **My Models** from the Model Editor.
- **Place:** pick from the palette, then click the ground (Esc goes back to Select).
- **Move and change:** click to select, drag to move. Q/E rotates (Shift: 90°), +/- scales, PgUp/PgDn raises or lowers, Del deletes, Ctrl+D duplicates, Ctrl+Z undoes, Ctrl+S saves. Pan with right-drag, middle-drag or WASD; zoom with the wheel.
- **Inspector (right):**
  - *Objects* have a name, a model, a description, and an **Action**: nothing, examine, pick up (becomes an item), **door**, or talk/read.
  - *NPCs* have a name, a body (ogre or any of your models), robe and eye colours, wander radius, **Calls out** (they start the conversation), and either a dialogue tree from the Dialogue Editor or simple **Says** text.
  - *Spawn points* are where doors drop the player. A level starts the player at `start`.
- **Doors:** set any object's Action to **Door**, then pick the level and arrival spawn. That can be a built-in area (desert, hut) or any saved level.
- **Show only if (world state):** objects and NPCs can carry conditions like `bolg_dead`, `!bolg_tricked`, `has:glass_eye` or `quest_done:the_call`. They appear or vanish to match, and this is re-checked after every conversation. That's how the desert shows Bolg's belt if you killed him, or Bolg buried in a dune if you tricked him.
- **Pickups** can give a new item you name, or a story item from the game's item list (like the Glass Eye that quests check for).
- **The desert is a level too:** open *The Bleached Waste* to add doors into your own levels. Your saved copy overrides the built-in one.
- **Level settings** (nothing selected): name, size, ground (mud, sand, ash, stone, planks), mood (waste, night, interior), camera zoom.
- **▶ Playtest** saves and drops you into the level. *◂ Back to Level Editor* returns.

### Model Editor
Build your own low-poly models from **Box, Cylinder, Cone, Sphere and Ring** parts.
- Click a part to select it and drag it around. Right-drag orbits, middle-drag pans, the wheel zooms.
- Arrows / PgUp / PgDn nudge the part (Shift for bigger steps). Q/E, R/F and T/G rotate it, +/- resizes it.
- **Mirror** copies a part to the other side. Build one half, mirror the rest.
- The inspector covers shape, colour, glow, exact position/rotation/size, sides (fewer = chunkier), and top width (taper).
- A triangle counter keeps it low poly, and a grey ogre stands in for scale. Models face the gold arrow.
- Saved models appear in the Level Editor under **My Models**, as props or as NPC bodies.

### Dialogue Editor
Write branching conversations, then assign them to NPCs (or talking objects) in the Level Editor under **Dialogue**.
- **Nodes (left):** each node is one beat of the conversation. ⚑ marks nodes a conversation can open on.
- **Start rules:** the first rule whose conditions are true picks the opening node. For example, Bolg opens differently if you were spared, tricked, or carrying the Glass Eye.
- **Node:** speaker (empty = the NPC), text, *extra paragraphs* that only appear if their conditions are true, and effects that fire when the node opens.
- **Options:**
  - Each option has the line you say and where it leads (another node, a new node, or End).
  - A **Check** (Peace / Violence / Cunning at a level, or a Perk) is New Vegas style: visible but locked until you meet it.
  - *Only if* hides the option completely unless its conditions are met.
  - **Effects** run when you pick it: set/clear flags, give/take items, reputation, start a quest, set a quest stage, or **finish a quest your way** (+1 to that stat, plus the quest's perks).
- **▶ Test / Test from here** plays it in the real dialogue panel, using the stats, flags, items and perks under **TEST AS**. The game state is restored afterwards.
- Bundled dialogues live in `dialogues/` (Bolg and the Listening Stone are there to learn from).

### Saving and sharing
- **Save** keeps your work in the browser (or the user folder on desktop).
- **Export** downloads a `.level` / `.model` / `.dialogue` file, and **Import** loads one back.
- To **ship** something with the game, commit the exported file to `levels/`, `models/` or `dialogues/` in this repo.
- Examples included: `levels/demo_camp.level` (Psion Camp) and `models/bone_totem.model`.

## Code map
```
scripts/
  world.gd            camera, clicks, interaction, area loading, barks, save/load
  ui.gd               HUD, dialogue, level-up popup, character/inventory/journal
  game_state.gd       autoload: stats, perks, items, flags, rep, quests, save/load
  data/content.gd     stats, factions, items, perks, quests (+ outcomes)
  dialogues/          dialogue trees (edit in the Dialogue Editor)
  ogre_model.gd       the low-poly robed Ogre
  lowpoly.gd          flat-shaded mesh + material helpers (cached)
  walker.gd / player.gd / npc.gd
  nav_grid.gd         AStarGrid2D pathfinding
  interactable.gd     clickable things
  areas/              area_base.gd, desert.gd, hut.gd, custom_area.gd (levels from data)
  app.gd              title menu + mode switching
  library.gd          autoload: saved levels/models, export/import
  prefabs.gd          built-in props for the Level Editor
  models.gd           part-based model builder
  editor/             level_editor.gd, model_editor.gd, dialogue_editor.gd, form.gd
levels/ models/ dialogues/   bundled content made in the editors (desert.level = the main map)
```

## Running
- **Desktop:** open the folder in Godot 4.3+ and press F5.
- **Browser:** every push to `main` builds and publishes to GitHub Pages. Turn it on once under Settings → Pages → Source: **GitHub Actions**.
