const fs = require("fs");
const path = require("path");
const vm = require("vm");

const htmlPath = path.join(__dirname, "..", "index.html");
const html = fs.readFileSync(htmlPath, "utf8");
const scriptMatch = html.match(/<script>([\s\S]*?)<\/script>/i);

if (!scriptMatch) throw new Error("index.html has no inline script");
new vm.Script(scriptMatch[1], { filename: "index.html:inline-script" });

const requiredMarkers = [
  'viewport-fit=cover',
  'window.androidLifecycle',
  'class="math-form"',
  'class="seq-cell"',
  'class="react-pad',
];
requiredMarkers.forEach(marker => {
  if (!html.includes(marker)) throw new Error(`Missing expected marker: ${marker}`);
});

if (/target\s*=\s*["_']_blank/i.test(html)) {
  throw new Error('target="_blank" bypasses the Android external-link handler');
}
if (/sort\(\s*\(\)\s*=>\s*Math\.random\(\)\s*-\s*0\.5\s*\)/.test(html)) {
  throw new Error("Biased random sort is still present");
}

console.log("index.html syntax and integration checks passed");
