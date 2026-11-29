// Runs the editor's logic tests: node tests/run.js
// Pulls the pure logic (<script id="core">) out of app/index.html, then runs every *.test.js.
const fs = require("fs"), path = require("path");
const html = fs.readFileSync(path.join(__dirname, "..", "app", "index.html"), "utf8");
const m = html.match(/<script id="core">([\s\S]*?)<\/script>/);
if (!m) { console.error("No <script id=\"core\"> found in app/index.html"); process.exit(1); }
fs.writeFileSync(path.join(__dirname, ".core.js"), m[1]);
let failed = 0;
for (const f of fs.readdirSync(__dirname).filter(f => f.endsWith(".test.js")).sort()) {
  try { require(path.join(__dirname, f)); }
  catch (e) { failed++; console.error(`FAIL ${f}\n${e.message}\n`); }
}
if (failed) { console.error(`${failed} test file(s) failed`); process.exit(1); }
console.log("All tests passed");
