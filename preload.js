// Bridge between the editor page and the main process. The page sees window.floorplan.
const { contextBridge, ipcRenderer } = require("electron");
// Electron wraps errors as "Error invoking remote method 'x': Error: ENOENT: …". Strip that so the
// page sees the plain message and can match codes like EPERM / ECANCELED at the start.
const call = (channel, ...args) => ipcRenderer.invoke(channel, ...args).catch(e => {
  throw new Error(String(e && e.message || e).replace(/^Error invoking remote method '[^']*': (?:\w*Error: )?/, ""));
});

contextBridge.exposeInMainWorld("floorplan", {
  // level library (one JSON file per level)
  libList: () => call("lib:list"),
  libGet: id => call("lib:get", id),
  libSet: (id, body) => call("lib:set", id, body),
  libDelete: id => call("lib:delete", id),
  // Godot project files
  fsExists: p => call("fs:exists", p),
  fsMkdir: p => call("fs:mkdir", p),
  fsWrite: (p, data) => call("fs:writeFile", p, data),
  fsReaddir: p => call("fs:readdir", p),
  showItem: p => call("shell:show", p),
  // dialogs
  pickFolder: () => call("dialog:pickFolder"),
  saveFile: (name, data) => call("dialog:saveFile", name, data),
  // menu commands from the main process
  onMenu: callback => { ipcRenderer.on("menu", (_e, cmd) => callback(cmd)); }
});
