import assert from "node:assert/strict";
import { test } from "node:test";
import initOC from "replicad-opencascadejs";
import { readBrep, writeBrep } from "../cad/brep.mjs";
import { buildSolid, measureVolume } from "../cad/kernel.mjs";
import { workerCount } from "../cad/workers.mjs";

test("workerCount respects CAD_WORKERS and rejects invalid values", () => {
  const prev = process.env.CAD_WORKERS;
  try {
    delete process.env.CAD_WORKERS;
    const auto = workerCount();
    assert.ok(Number.isInteger(auto) && auto >= 1 && auto <= 10);

    process.env.CAD_WORKERS = "3";
    assert.equal(workerCount(), 3);

    process.env.CAD_WORKERS = "0";
    assert.throws(() => workerCount(), /CAD_WORKERS/);

    process.env.CAD_WORKERS = "33";
    assert.throws(() => workerCount(), /CAD_WORKERS/);
  } finally {
    if (prev === undefined) delete process.env.CAD_WORKERS;
    else process.env.CAD_WORKERS = prev;
  }
});

test("writeBrep and readBrep round-trip an Open CASCADE solid", async () => {
  const oc = await initOC();
  const solid = buildSolid(oc, {
    op: "cylinder",
    x: 0,
    y: 0,
    zMin: 0,
    radius: 1.5,
    height: 2,
    bore: 0.4,
  });
  const bytes = writeBrep(oc, solid);
  assert.ok(bytes.length > 0);
  const restored = readBrep(oc, bytes);
  try {
    assert.ok(
      Math.abs(measureVolume(oc, restored) - measureVolume(oc, solid)) < 1e-6,
    );
  } finally {
    restored.delete();
    solid.delete();
  }
});
