import assert from "node:assert/strict";
import { test } from "node:test";
import { plan, targets } from "../scripts/ci.mjs";

const slugs = ["seiko-7009", "st-36", "test-123"];
test("a private component change only builds its owner", () => {
  for (const slug of slugs) {
    assert.deepEqual(
      targets(
        [
          `movements/${slug}/src/Plate.elm`,
          `movements/${slug}/public/cad-nominal.bin`,
        ],
        slugs,
      ),
      [slug],
    );
  }
});

test("shared code and removed workspaces require collection checks", () => {
  for (const file of [
    "shared/cad/kernel.mjs",
    "shared/elm/Cad/Solid.elm",
    "movements/deleted/package.json",
    "package-lock.json",
  ]) {
    assert.deepEqual(targets(["movements/st-36/src/Dial.elm", file], slugs), [
      "all",
    ]);
  }
});

test("missing base commits after a force push fall back to full checks", () => {
  assert.deepEqual(
    plan({ BASE_SHA: "deadbeefdeadbeefdeadbeefdeadbeefdeadbeef" }),
    { builds: ["all"], step: true },
  );
});
