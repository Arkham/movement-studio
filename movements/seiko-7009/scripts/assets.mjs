import { fileURLToPath } from "node:url";
import { cpSync, mkdirSync } from "node:fs";

mkdirSync("public", { recursive: true });
cpSync("LICENSE", "public/LICENSE.txt");
cpSync("CREDITS.md", "public/CREDITS.md");
const wasm = new URL("../wasm/", import.meta.resolve("pdfjs-dist"));
cpSync(fileURLToPath(wasm), "public/wasm", { recursive: true });
