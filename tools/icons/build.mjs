// Rasterises tools/icons/svg/*.svg to 256x256 PNGs in tools/icons/png (white on transparent; the coin in colour).
// Run: node tools/icons/build.mjs   (needs `npm i @resvg/resvg-js` in a scratch folder: NODE_PATH points at it)
import { readdirSync, readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { createRequire } from "node:module";
const require = createRequire(process.env.RESVG_DIR + "/");
const { Resvg } = require("@resvg/resvg-js");
mkdirSync("tools/icons/png", { recursive: true });
for (const f of readdirSync("tools/icons/svg")) {
  const svg = readFileSync("tools/icons/svg/" + f);
  const png = new Resvg(svg, { fitTo: { mode: "width", value: 256 } }).render().asPng();
  writeFileSync("tools/icons/png/" + f.replace(".svg", ".png"), png);
}
