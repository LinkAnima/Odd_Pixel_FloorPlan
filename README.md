# Floor Plan Level Editor (desktop app)

The level editor as installable software for Windows, macOS and Linux, built with Electron.
Installers come out at roughly 80–120 MB.

## What you need

- **Node.js 24 or newer** (LTS) from https://nodejs.org
- For local builds: build the **Windows** installer on Windows and the **Mac** app on a Mac. GitHub Actions builds all three for you (see below).

## Try it

```
npm install
npm start
```

`npm install` downloads Electron (about 100 MB) the first time.

## Builds on GitHub (Windows, macOS and Linux)

`.github/workflows/build.yml` builds all three on GitHub's own machines, so you don't need a Mac or Linux PC.

- **Every push to `main`:** open the **Actions** tab, then the latest **Build** run. The installers are under **Artifacts** at the bottom. They're kept for 30 days.
- **A release:** raise `"version"` in `package.json` (for example to `1.0.1`) and commit. Then create the tag `v1.0.1` and push it (in GitHub Desktop: *History* › right-click the commit › *Create Tag…*, then *Push*). The workflow builds everything and publishes a **Release** with the installers attached. If the tag doesn't match the version, the build stops and says so.

| Platform | File |
| --- | --- |
| Windows | `Floor-Plan-Level-Editor-Setup-1.0.0-x64.exe` |
| macOS, Apple silicon | `Floor-Plan-Level-Editor-1.0.0-mac-arm64.dmg` |
| macOS, Intel | `Floor-Plan-Level-Editor-1.0.0-mac-x64.dmg` |
| Linux | `Floor-Plan-Level-Editor-1.0.0-linux-x86_64.AppImage` |

## Build an installer locally

```
npm run dist:win     # on Windows
npm run dist:mac     # on a Mac
npm run dist:linux   # on Linux
```

The output goes to `dist/`.

## First launch (the installers are unsigned)

- **Windows** SmartScreen: click *More info › Run anyway*.
- **macOS**: right-click the app › *Open*, or allow it in *System Settings › Privacy & Security*. If macOS says the app "is damaged", that's its quarantine flag on an unsigned download. Run `xattr -cr "/Applications/Floor Plan Level Editor.app"` once in Terminal.
- **Linux**: make the AppImage executable (`chmod +x Floor-Plan-Level-Editor-*.AppImage`), then run it.

Signing removes these warnings. That needs a code-signing certificate (Windows) or an Apple Developer account (Mac).

## Where your levels are

Each level is a JSON file in **Documents/Floor Plan Levels**.

- **File › Show Levels Folder** opens it.
- **File › Change Levels Folder…** moves the app to another folder, such as one in Dropbox, OneDrive or a Git repo, so you can use it on several computers.

These files are the editor's working copies. The game reads the files you export.

## Getting levels into Godot

Use **Export for Godot** (Ctrl/Cmd+E):

1. Choose your project folder, the one with `project.godot`.
2. Click **Save level to project**, or **Save all tiles** for a world.

This writes the level files to `res://levels`. It then checks that every part scene and texture folder the level uses exists in the project.

The Godot scripts are in the `godot/` folder: `level_loader.gd` and `world_loader.gd`.

## Moving levels over from the web version

In the web editor, open a level and use **Export for Godot › Copy JSON** or **Download**. In the app, use **File › Import Level…**.

## Updating the editor

The editor itself is `app/index.html`, the same file as the web version. Replace it with a newer copy and rebuild. Raise `"version"` in `package.json` first so installers replace the old version.

## Files

| File | What it does |
| --- | --- |
| `main.js` | App window, menus, and reading and writing level files |
| `preload.js` | Safe bridge between the editor page and the file system |
| `app/index.html` | The editor |
| `build/icon.png` | App icon (1024 × 1024; converted to .ico and .icns when building) |
| `godot/` | The Godot loader scripts |
| `tests/` | Logic tests: `npm test` |
| `CLAUDE.md` | Architecture and conventions, for Claude Code or anyone picking up the code |
