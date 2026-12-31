// Joins the library and everything in hub/ into one script: dist/hub.luau
// Run it with: node hub/build.mjs
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const root = join(import.meta.dirname, "..");
// Wrapping each file in a function keeps its local variables to itself.
const wrap = (...path) => `(function()\n${readFileSync(join(root, ...path), "utf8").trimEnd()}\nend)()`;

const seen = new Map();
const games = readdirSync(join(root, "hub", "games"))
  .filter((file) => file.endsWith(".luau"))
  .map((file) => {
    const id = file.match(/^\d+/)?.[0];
    if (!id) throw new Error(`"${file}" must start with the game's universe id or place id`);
    if (seen.has(id)) throw new Error(`"${file}" and "${seen.get(id)}" are for the same id`);
    seen.set(id, file);
    return `options.Games[${id}] = ${wrap("hub", "games", file)}`;
  });

const output = [
  `local Ather = ${wrap("src", "Ather.luau")}`,
  `local options: any = ${wrap("hub", "config.luau")}`,
  `options.Shared = ${wrap("hub", "shared.luau")}`,
  `options.Default = ${wrap("hub", "default.luau")}`,
  "options.Games = {}",
  ...games,
  "return Ather:LoadGame(options)",
].join("\n\n");

mkdirSync(join(root, "dist"), { recursive: true });
writeFileSync(join(root, "dist", "hub.luau"), output + "\n");
console.log(`dist/hub.luau: ${games.length} game(s), ${Math.round(output.length / 1024)} KB`);
