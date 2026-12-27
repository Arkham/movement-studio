import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import {
  cpSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from "node:fs";
import { join } from "node:path";
import { test } from "node:test";

test("private CAD edits rebuild only their owner; shared solids invalidate both consumers", (t) => {
  mkdirSync("elm-stuff", { recursive: true });
  const root = mkdtempSync("elm-stuff/isolation-");
  t.after(() => rmSync(root, { recursive: true, force: true }));
  cpSync("shared", join(root, "shared"), { recursive: true });
  cpSync("package-lock.json", join(root, "package-lock.json"));
  const apps = ["alpha", "beta"].map((slug) => {
    const dir = join(root, "movements", slug);
    for (const input of ["src", "cad", "elm.json"])
      cpSync(join("templates/movement", input), join(dir, input), {
        recursive: true,
      });
    return dir;
  });
  const edit = (file, from, to) => {
    const source = readFileSync(file, "utf8");
    assert.ok(source.includes(from), from);
    writeFileSync(file, source.replace(from, to));
  };
  const bake = () =>
    apps.map((cwd) =>
      execFileSync(process.execPath, ["cad/bake.mjs", "--ensure"], {
        cwd,
        encoding: "utf8",
      }).includes("CAD up to date")
        ? "reuse"
        : "build",
    );
  assert.deepEqual(bake(), ["build", "build"]);
  edit(join(apps[0], "src/Assembly.elm"), "disc 0 1 12 1.9", "disc 0 1 13 1.9");
  assert.deepEqual(bake(), ["build", "reuse"]);
  edit(join(root, "shared/elm/Studio/Ui.elm"), "All movements", "Collection");
  assert.deepEqual(bake(), ["reuse", "reuse"]);
  edit(
    join(root, "shared/elm/Cad/Solid.elm"),
    "E.float c.radius",
    "E.float (c.radius * 1.001)",
  );
  assert.deepEqual(bake(), ["build", "build"]);
  writeFileSync(join(apps[1], "public/cad-nominal.bin"), "stale");
  assert.deepEqual(bake(), ["reuse", "build"]);
});
