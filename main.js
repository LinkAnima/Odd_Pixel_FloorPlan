// FloorPlan: desktop app (Electron main process).
// Levels are stored as one JSON file each in the levels folder (Documents/FloorPlan Levels by default).
const { app, BrowserWindow, ipcMain, dialog, shell, Menu } = require("electron");
const path = require("path");
const fs = require("fs/promises");
const fssync = require("fs");
const os = require("os");

const APP_NAME = "FloorPlan";
// Before the rename the app was "Floor Plan Level Editor": its settings and levels folder are
// picked up on first start so existing levels don't go missing.
const OLD_APP_NAME = "Floor Plan Level Editor";
app.setName(APP_NAME);

/* ---------- settings ---------- */
let settings = {};
const settingsFile = () => path.join(app.getPath("userData"), "settings.json");
const oldSettingsFile = () => path.join(app.getPath("appData"), OLD_APP_NAME, "settings.json");
function loadSettings() {
  try { settings = JSON.parse(fssync.readFileSync(settingsFile(), "utf8")); }
  catch {
    try { settings = JSON.parse(fssync.readFileSync(oldSettingsFile(), "utf8")); } catch { settings = {}; }
  }
  if (!settings.libraryDir) {
    const docs = app.getPath("documents");
    const oldDir = path.join(docs, "Floor Plan Levels");
    settings.libraryDir = fssync.existsSync(oldDir) ? oldDir : path.join(docs, "FloorPlan Levels");
  }
}
function saveSettings() {
  fssync.mkdirSync(path.dirname(settingsFile()), { recursive: true });
  fssync.writeFileSync(settingsFile(), JSON.stringify(settings, null, 2));
}

/* ---------- file helpers ---------- */
// "~/Godot/Game" and relative paths start at the home folder, like the web version.
function expand(p) {
  p = String(p || "");
  if (p === "~" || p.startsWith("~/") || p.startsWith("~\\")) p = path.join(os.homedir(), p.slice(1));
  return path.resolve(os.homedir(), p);
}
const ID_RE = /^[A-Za-z0-9_-][A-Za-z0-9_.-]{0,99}$/;
function levelFile(id) {
  if (!ID_RE.test(String(id))) throw new Error("EINVAL: bad level id");
  return path.join(settings.libraryDir, id + ".json");
}
async function writeAtomic(file, text) {
  await fs.mkdir(path.dirname(file), { recursive: true });
  const tmp = file + "." + process.pid + ".tmp";
  await fs.writeFile(tmp, text, "utf8");
  await fs.rename(tmp, file);
}
async function readJson(file) {
  try { return JSON.parse(await fs.readFile(file, "utf8")); }
  catch (e) { if (e.code === "ENOENT") return null; throw e; }
}

/* ---------- level library ---------- */
ipcMain.handle("lib:list", async () => {
  await fs.mkdir(settings.libraryDir, { recursive: true });
  const out = [];
  for (const name of await fs.readdir(settings.libraryDir)) {
    if (!name.endsWith(".json")) continue;
    const id = name.slice(0, -5);
    if (!ID_RE.test(id)) continue;
    try {
      const body = await readJson(path.join(settings.libraryDir, name));
      if (body && body.level) out.push({ id, body });
    } catch { /* skip unreadable files */ }
  }
  return out;
});
ipcMain.handle("lib:get", (_e, id) => readJson(levelFile(id)));
ipcMain.handle("lib:set", (_e, id, body) => writeAtomic(levelFile(id), JSON.stringify(body, null, 2)));
ipcMain.handle("lib:delete", async (_e, id) => {
  const file = levelFile(id);
  if (fssync.existsSync(file)) await shell.trashItem(file);
});

/* ---------- Godot project files ---------- */
ipcMain.handle("fs:exists", async (_e, p) => { try { await fs.access(expand(p)); return true; } catch { return false; } });
ipcMain.handle("fs:mkdir", (_e, p) => fs.mkdir(expand(p), { recursive: true }));
ipcMain.handle("fs:writeFile", (_e, p, data) => writeAtomic(expand(p), String(data)));
ipcMain.handle("fs:readdir", async (_e, p) => {
  const entries = await fs.readdir(expand(p), { withFileTypes: true });
  return entries.map(d => ({ name: d.name, isFile: d.isFile(), isDirectory: d.isDirectory(), isSymbolicLink: d.isSymbolicLink() }));
});
ipcMain.handle("shell:show", (_e, p) => shell.showItemInFolder(expand(p)));

/* ---------- dialogs ---------- */
ipcMain.handle("dialog:pickFolder", async e => {
  const r = await dialog.showOpenDialog(BrowserWindow.fromWebContents(e.sender), {
    title: "Choose your Godot project folder", properties: ["openDirectory", "createDirectory"]
  });
  return r.canceled ? null : r.filePaths[0];
});
ipcMain.handle("dialog:saveFile", async (e, name, data) => {
  const r = await dialog.showSaveDialog(BrowserWindow.fromWebContents(e.sender), {
    defaultPath: path.join(app.getPath("documents"), path.basename(String(name))),
    filters: [{ name: "Level", extensions: ["json"] }]
  });
  if (r.canceled || !r.filePath) throw new Error("ECANCELED: save cancelled");
  await writeAtomic(r.filePath, String(data));
});

/* ---------- menus ---------- */
const send = cmd => { const w = BrowserWindow.getFocusedWindow() || BrowserWindow.getAllWindows()[0]; if (w) w.webContents.send("menu", cmd); };
async function changeLibrary() {
  const r = await dialog.showOpenDialog({ title: "Choose a folder for your levels", defaultPath: settings.libraryDir, properties: ["openDirectory", "createDirectory"] });
  if (r.canceled) return;
  settings.libraryDir = r.filePaths[0];
  saveSettings();
  for (const w of BrowserWindow.getAllWindows()) w.reload();
}
function buildMenu() {
  const isMac = process.platform === "darwin";
  const template = [
    ...(isMac ? [{ role: "appMenu" }] : []),
    {
      label: "File",
      submenu: [
        { label: "New Level", accelerator: "CmdOrCtrl+N", click: () => send("new-level") },
        { label: "Import Level…", accelerator: "CmdOrCtrl+O", click: () => send("import") },
        { label: "Export for Godot…", accelerator: "CmdOrCtrl+E", click: () => send("export") },
        { type: "separator" },
        { label: "Show Levels Folder", click: () => shell.openPath(settings.libraryDir) },
        { label: "Change Levels Folder…", click: changeLibrary },
        { type: "separator" },
        isMac ? { role: "close" } : { role: "quit" }
      ]
    },
    {
      label: "Edit",
      submenu: [
        // Shown for reference; the editor handles Ctrl/Cmd+Z itself, so these don't register the keys.
        { label: "Undo", accelerator: "CmdOrCtrl+Z", registerAccelerator: false, click: () => send("undo") },
        { label: "Redo", accelerator: "CmdOrCtrl+Shift+Z", registerAccelerator: false, click: () => send("redo") },
        { type: "separator" },
        { role: "cut" }, { role: "copy" }, { role: "paste" }, { role: "selectAll" }
      ]
    },
    {
      label: "View",
      submenu: [
        { label: "Toggle Light / Dark Mode", accelerator: "CmdOrCtrl+Shift+L", click: () => send("theme") },
        { type: "separator" },
        { role: "reload" }, { role: "toggleDevTools" }, { type: "separator" },
        { role: "resetZoom" }, { role: "zoomIn" }, { role: "zoomOut" }, { type: "separator" },
        { role: "togglefullscreen" }
      ]
    },
    { role: "windowMenu" }
  ];
  Menu.setApplicationMenu(Menu.buildFromTemplate(template));
}

/* ---------- window ---------- */
function createWindow() {
  const win = new BrowserWindow({
    width: 1440, height: 900, minWidth: 900, minHeight: 600,
    title: APP_NAME,
    backgroundColor: "#0E0E10",   // Odd Pixel Void, the editor's default theme
    icon: path.join(__dirname, "build", "icon.png"),
    webPreferences: {
      preload: path.join(__dirname, "preload.js"),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: true
    }
  });
  win.loadFile(path.join(__dirname, "app", "index.html"));
  // Links open in the browser; the window never navigates away from the editor.
  win.webContents.setWindowOpenHandler(({ url }) => {
    if (url.startsWith("https://")) shell.openExternal(url);
    return { action: "deny" };
  });
  win.webContents.on("will-navigate", (e, url) => {
    if (!url.startsWith("file://")) { e.preventDefault(); if (url.startsWith("https://")) shell.openExternal(url); }
  });
}

if (!app.requestSingleInstanceLock()) {
  app.quit();
} else {
  app.on("second-instance", () => {
    const w = BrowserWindow.getAllWindows()[0];
    if (w) { if (w.isMinimized()) w.restore(); w.focus(); }
  });
  app.whenReady().then(() => {
    loadSettings();
    buildMenu();
    createWindow();
    app.on("activate", () => { if (BrowserWindow.getAllWindows().length === 0) createWindow(); });
  });
  app.on("window-all-closed", () => { if (process.platform !== "darwin") app.quit(); });
}
