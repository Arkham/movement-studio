import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { root, validSlug } from "./movements.mjs";

const [slug, ...extra] = process.argv.slice(2);
if (!validSlug(slug) || extra.length) {
  console.error(
    "Usage: npm run new -- <slug> (lowercase words or numbers joined by hyphens)",
  );
  process.exit(1);
}
const pkg = JSON.parse(readFileSync(join(root, "package.json"), "utf8"));
if (
  [
    pkg.name,
    ...Object.keys(pkg.dependencies),
    ...Object.keys(pkg.devDependencies),
  ].includes(slug)
) {
  throw Error("Workspace name already in use: " + slug);
}

const template = join(root, "templates/movement");
const target = join(root, "movements", slug);
mkdirSync(target);
function copy(file) {
  const source = readFileSync(join(template, file), "utf8");
  writeFileSync(
    join(target, file),
    source.replaceAll("movement-template", slug),
    { flag: "wx" },
  );
}

for (const file of [
  ".gitignore",
  "CREDITS.md",
  "README.md",
  "elm.json",
  "index.html",
  "package.json",
])
  copy(file);
for (const dir of ["src", "cad", "tests"]) {
  mkdirSync(join(target, dir));
  for (const file of readdirSync(join(template, dir))) copy(join(dir, file));
}

execFileSync(
  "npm",
  [
    "install",
    "--package-lock-only",
    "--ignore-scripts",
    "--offline",
    "--no-audit",
    "--no-fund",
  ],
  { cwd: root, stdio: "inherit" },
);
console.log(
  "Created movements/" +
    slug +
    "/. Restart npm run dev and open /" +
    slug +
    "/.",
);
console.log(
  "For Nix, refresh the fetchNpmDeps hash with prefetch-npm-deps package-lock.json.",
);
