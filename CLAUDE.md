# FloorPlan

FloorPlan is a floor-plan level editor for modular Godot 4 levels, plus the Godot scripts that rebuild those levels in-game.
Parts sit on a 1 m grid like tiles in a 2D tilemap editor. The editor exports a JSON file that `LevelLoader` turns back into a level made of the same part scenes.

The same editor runs in three places:
1. **Web**: a Claude artifact, https://claude.ai/artifact/U9hq6HwYSgBTw2XsC6TLHu. Levels are saved to the owner's Claude account.
2. **Desktop app**: Electron, from this folder. Levels are saved as files in Documents/FloorPlan Levels (or the old Documents/Floor Plan Levels if it exists; the app was called "Floor Plan Level Editor" before, and `main.js` migrates its settings).
3. **Plain browser** (opening `app/index.html` directly): levels are saved in localStorage only.

The owner is a solo game developer (studio: Odd Pixel) who works in Godot 4.x (4.7) and models in Maya.

## Commands

```
npm install          # first time; downloads Electron
npm start            # run the desktop app
npm test             # logic tests (node tests/run.js), no install needed
npm run dist:win     # Windows installer (build on Windows)
npm run dist:mac     # macOS dmg (build on a Mac)
npm run dist:linux   # AppImage
```

CI is `.github/workflows/build.yml`. It builds Windows (NSIS x64), macOS (dmg, arm64 and x64) and Linux (AppImage) on every push to `main`. A `v*` tag that matches `package.json` `version` also publishes a GitHub Release. Builds are unsigned (`CSC_IDENTITY_AUTO_DISCOVERY=false`). Installer names come from `artifactName` in `package.json`, with no spaces.

## Layout

| Path | What it is |
| --- | --- |
| `app/index.html` | The whole editor: HTML, CSS and JS in one file (~1950 lines). The same file is published as the web artifact. |
| `main.js` | Electron main process: window, menus, IPC for the level library, project files and dialogs. |
| `preload.js` | `contextBridge` exposing `window.floorplan` (contextIsolation and sandbox on, no nodeIntegration). |
| `godot/level_loader.gd` | `LevelLoader` (Node3D, `@tool`): builds one level from JSON. |
| `godot/world_loader.gd` | `WorldLoader` (Node3D): loads or streams all tiles of a world. |
| `tests/` | Node tests for the pure logic. `run.js` extracts `<script id="core">` from the HTML and runs `*.test.js`. |
| `build/icon.png` | 1024 px app icon. electron-builder converts it per platform. |

## How `app/index.html` is organised

Scripts, in order:
1. **`<script id="claude-artifacts-manifest">`**: JSON permissions for the Claude desktop-artifact runtime. Leave it alone.
2. **`<script id="desktop-bridge">`**: runs only when `window.floorplan` exists (Electron). It recreates the Claude capability API on top of local files: `window.claude.use("db" | "user" | "desktop" | "downloads")`. This keeps the editor code identical for web and desktop, so **don't fork the editor per platform; extend the bridge instead**.
3. **`<script id="core">`**: the `Core` module. Pure logic with no DOM, unit-tested: footprints, rotation, shape masks, placement and overlap, settings (props), materials, worlds and seams, and `toFile` / `fromFile` / `normalize`. Put new rules here and test them.
4. **Main script** (IIFE), in `/* ---------- name ---------- */` sections: default content, state, history (undo stack of JSON snapshots, max 150), storage, worlds, rendering, canvas drawing, editing actions, pointer input, keyboard, modals, part editor, material editor, export / import, desktop app, wiring, boot.

The UI follows the **Odd Pixel brand** (`E:\OneDrive\showreel\02_ODD_PIXEL_Branding\OddPixel-Brand`, see `07-Guidelines`):
- **Themes:** `:root` is Void (dark), the brand default. `[data-theme="light"]` is Bone. The top-bar sun / moon button (and View ▸ Toggle Light / Dark Mode, Ctrl+Shift+L, in the desktop app) toggles between them. The choice is saved in localStorage as `floorplan-editor:theme` and applied by a small inline script in `<head>` before first paint.
- **Tokens:** the canvas reads colours through `tokens()`. `--accent` is the brand `signal` (#FF5A1F). Signal-coloured text uses `--accent-text` (signal-text), because plain signal fails contrast on Bone.
- **One odd pixel:** signal is reserved for the logo pixel, the Export for Godot button, and functional warnings and selection on the canvas. Active states (tools, floor tabs, selected part, current world tile) use ink, not signal.
- **Type and shape:** Space Grotesk (UI, display) and JetBrains Mono (labels, numbers, uppercase section labels), from Google Fonts with fallback stacks. Corners are square everywhere except the modal card (16 px).
- **Icons:** `build/icon.png` is the brand `app-icon-1024.png`. `makeIcon()` draws the same icon, and the favicon is the mark.

### Editor state (`S`)

```
{ name, grid: {w, h}, floorHeight,
  parts: {id: {name, w, d, mask|null, color, scene, material, props: [{key, type, default, options?}]}}, partOrder: [...],
  materials: {id: {name, color, folder, uvScale, mapping: "world"|"uv", height}}, materialOrder: [...],
  floors: [[{part, x, y, rot, props: {...overrides}, material?}]],
  world: {name, x, y} | null }
```
`cur` holds UI state: `part`, `rot`, `tool` (place / select / material / erase / pan), `floor`, `material`, `colorBy`. Every edit goes through `commit(fn)`, which pushes history, re-renders and schedules a save.

### Storage flow

- **Web and desktop:** `flush()` writes one document per level at `data/users/<uid>/<levelId>` with the fields `{name, updated, level: <file format>, world, tx, ty, gw, gh}`. The extra fields index the level list and the world tile map.
- **Desktop:** the bridge maps each document to `<levelsFolder>/<levelId>.json`. Deleting moves the file to the OS trash.
- **All modes:** localStorage keeps a copy of the open level (`floorplan-editor:v1`) with `synced: true | false`. On start the account / library copy wins, unless the local copy holds newer edits that were never synced.

## Conventions you must keep

- **Coordinates:** x is east (Godot +X) and y is south (Godot +Z). A piece's `x,y` is the north-west cell of its rotated bounding box.
- **Rotation:** `rot` counts clockwise quarter turns seen from above. At 0 the part's front faces north (Godot −Z). In Godot this is `Basis(Vector3.UP, -rot * PI / 2)`. The editor's rotated cell mapping for shapes, `(i, j) → [(i, j), (d-1-j, i), (w-1-i, d-1-j), (j, w-1-i)][rot]`, was checked cell by cell against the Godot transform. If you touch either side, re-check both.
- **Part scenes:** 1 unit = 1 m = 1 cell. The origin is on the north-west corner of the full bounding box, or the centre when `Pivot.CENTER` is set. Non-rectangular parts (cross, L, T) are still modelled inside their full box.
- **Shapes:** `mask` is `d` strings of `w` characters, each `"0"` or `"1"`. `null` means a full rectangle. A shape must touch all four sides of its box (`Core.cleanMask` enforces this). Overlap, picking and seams use the filled cells only. Grid bounds use the box.
- **Settings (props):** a part defines the fields; a piece stores only values that differ from the default (`Core.pruneProps`). Keys match `/^[a-z_][a-z0-9_]*$/`.
- **Materials:** a part has a default material and a piece can override it (`Core.materialOf`). Material ids follow the same key rule.
- **IDs** (parts, materials): lowercase letters, digits and `_`.

## Export file format (version 4)

```jsonc
{
  "format": "floorplan-level", "version": 4, "name": "Example level",
  "cell_size": 1.0, "floor_height": 3,
  "grid": {"width": 256, "height": 256},
  "world": {"name": "Main world", "tile": [1, 0], "tile_size": [256, 256]},   // only if in a world
  "materials": {"concrete": {"name": "Concrete", "folder": "res://textures/concrete", "uv_scale": 0.5,
                             "mapping": "world", "height": false, "color": "#a19e97"}},
  "parts": {"cross_3x3": {"name": "Crossroads", "size": [3, 3], "shape": ["010","111","010"],   // shape omitted when full
                          "scene": "res://parts/cross_3x3.tscn", "color": "#a3a86b", "material": "concrete",
                          "props": [{"key": "opens", "type": "choice", "default": "inward", "options": ["inward","outward","locked"]}]}},
  "floors": [{"index": 0, "pieces": [{"part": "cross_3x3", "x": 15, "y": 9, "rot": 1,
                                       "material": "tiles", "props": {"opens": "outward"}}]}]   // material/props only when overridden
}
```
`Core.fromFile` accepts versions 1–4; older files simply lack the newer fields. If you change the format, bump `version`, keep `fromFile` backward-compatible, and update both Godot scripts.

## Godot side

`LevelLoader`:
- Instances each part's `scene` (or `scene_overrides`, or `scene_dir/<id>.tscn`) under `Floor<N>` nodes. Each floor is raised by `index * floor_height` and shifted by the world tile offset when `apply_world_offset` is on.
- **Settings:** each is set on the scene root's property of the same name before `add_child`, so `_ready` already sees it. Enum properties accept the choice text. Afterwards it calls `apply_level_props(props)` if the root has it, and stores everything in `get_meta("level_props")`.
- **Materials:** uses `material_dir/<id>.tres` if it exists. Otherwise it builds a `StandardMaterial3D` (or `ORMMaterial3D` when an `_orm` map exists) from textures in the material's folder, matched by file-name suffix (`_albedo/_basecolor/_diffuse`, `_normal`, `_roughness`, `_metallic`, `_ao`, `_height`, `_emission`, `_orm`; size suffixes like `_2k` are ignored). When running from the editor it saves the result as `.tres`. **World** mapping uses world triplanar UVs.
- **Material targets:** the material becomes `material_override` on every `GeometryInstance3D`. If any mesh is in group `level_material`, only those meshes get it; meshes in group `keep_material` keep their own.

`WorldLoader` scans `levels_dir` for tile files of one world. It loads all of them, or streams them by distance to `stream_target` (`load_distance` 150 m, `unload_margin` 50 m). Loading is synchronous, so expect a hitch per tile.

The editor's texture matcher (`texMaps` in `app/index.html`) mirrors `_find_textures` in `level_loader.gd`. **Keep the two in sync.**

## Gotchas already hit

- A global `canvas{position:absolute}` rule broke every other canvas. The rule is now scoped to `#cv`.
- `.btn{display:inline-flex}` overrode the `hidden` attribute. `[hidden]{display:none!important}` is at the top of the CSS.
- The web artifact's per-level storage document is capped at 256 KiB, roughly 4–5k pieces. That's why the grid is capped at 256 × 256 m, and bigger maps are made as world tiles. The owner chose this deliberately; keep the cap.
- npm 11 blocks install scripts unless they're allowed. `package.json` has `"allowScripts": {"electron@45.5.0": true}`, so Electron's binary download runs, and `electron` is pinned to that exact version to match. When you upgrade Electron, update both, or the binary won't download and `npm start` fails.
- `ipcRenderer.invoke` wraps errors as "Error invoking remote method …". `preload.js` strips that prefix so the page sees plain `ENOENT…` / `EPERM…` / `ECANCELED…`.
- In Electron, Undo / Redo menu items use `registerAccelerator: false`, because the page already handles Ctrl/Cmd+Z and they would otherwise fire twice.

## Not yet verified

- Neither GDScript file has been run in Godot. They were written against the Godot 4 API and the transform maths was checked numerically.
- Verified on Windows (2026-11-29, Electron 45.5.0): `npm install`, `npm start`, `npm run dist:win`, and the packaged `win-unpacked` exe. Checked: level library save, reload and restart, "Save level to project" with the scene and texture check, and IPC error messages. Not yet checked by hand: native dialogs (pick folder, Save .json…, Change Levels Folder), menu accelerators, delete to the Recycle Bin, and running the NSIS installer itself. The macOS and Linux builds are untested.
- The installers are unsigned (Windows SmartScreen and macOS Gatekeeper warnings).

## Ideas the owner may ask for next

- Live preview: re-export to the Godot project automatically on every save (an option in the desktop app).
- Rectangle / line fill tool, copy-paste of a selection, and moving placed pieces.
- Height or terrain layer, and props that aren't on the grid.
- Merge or MultiMesh repeated parts on load for performance; threaded tile loading in `WorldLoader`.
- Code signing for the installers.

## Updating the web version

The web artifact is published from Claude chat (claude.ai), not from Claude Code. After changing `app/index.html`, open a Claude chat, attach the file, and ask to republish it to the "Floor Plan Level Editor" artifact (slug `dbdddb18-89de-42c8-b7b3-b753f4b9ed40`). Its declared capabilities are `db` (root read: view / write: owner; `data/users/{self}` write: interact), `user`, `downloads` and `desktop`.
