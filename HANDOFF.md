# Handoff: Floor Plan Level Editor

Paste everything below the line into a new chat. Attach `floor-plan-level-editor.zip` too, or at least `CLAUDE.md` and `app/index.html` from inside it.

---

I'm continuing work on my **Floor Plan Level Editor**, a level editor for my Godot 4 games. Here's where it stands.

**What it is.** It's a top-down, tilemap-style editor for 3D levels. Modular parts snap to a 1 m grid, and the editor exports a JSON file. In Godot, my `LevelLoader` script reads that file and rebuilds the level from the same part scenes.

**What's built so far:**
- **Placing parts:** place, paint, erase, rotate, undo / redo, several floors, zoom and pan, and touch support.
- **Part sizes and shapes:** parts can span several cells and can be any shape on the grid (cross, L, T and so on) through a shape mask. Placement uses the real filled cells, so shapes interlock.
- **Per-piece settings:** each part type defines its fields (choice, number, on/off, text). Godot sets them on the scene's matching properties, or passes them to `apply_level_props()`.
- **PBR materials:** a texture-set library, with a default material per part and an override per piece. Godot loads `res://materials/<id>.tres`, or builds it from `res://textures/<id>/` by file-name suffix (`_albedo`, `_normal`, `_roughness`, `_metallic`, `_ao`, `_orm`, `_height`, `_emission`) and saves it. "World" mapping uses triplanar UVs so the texture runs seamlessly across pieces.
- **Worlds:** levels are capped at 256 × 256 m on purpose, and bigger maps are 256 m tiles joined into a world (for example 2 × 2 for 512 m). The editor shows the edge of each neighbouring tile and warns where pieces don't meet at a boundary. A `WorldLoader` in Godot loads or streams the tiles.
- **Where it runs:** as a web page (Claude artifact: https://claude.ai/artifact/U9hq6HwYSgBTw2XsC6TLHu), saving levels to my Claude account. Also as an Electron desktop app, saving levels as files in Documents/Floor Plan Levels, with "Save to Godot project" plus a check for missing scenes and textures.

**Files** (in `floor-plan-level-editor.zip`):
- `app/index.html` is the whole editor, the same file for web and desktop. Its pure logic is in `<script id="core">`.
- `main.js` and `preload.js` are the Electron app. `package.json` has electron-builder targets for Windows, Mac and Linux.
- `godot/level_loader.gd` and `godot/world_loader.gd` are the Godot side.
- `tests/` holds logic tests (`npm test`). All pass.
- `CLAUDE.md` has the full architecture, the file format (version 4) and the conventions. Read it first.

**Key conventions:**
- x is east (+X) and y is south (+Z).
- `rot` counts clockwise quarter turns, with 0 = front facing north (−Z).
- Part scenes have their origin on the north-west corner of their bounding box, at 1 unit = 1 m.

**Not yet tested for real:**
- the GDScript in Godot
- launching and packaging the Electron app

**What I want to do next:** [write your next goal here]
