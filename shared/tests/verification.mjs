import { test } from "node:test";
import { retained } from "../cad/retention.mjs";
import assert from "node:assert/strict";
import initOC from "replicad-opencascadejs";
import { buildSolid } from "../cad/kernel.mjs";
import {
  describe,
  interference,
  minimumGap,
  checkFit,
  checkSweep,
  measureShapes,
  seated,
  singleSolid,
} from "../cad/verification.mjs";

const oc = await initOC();
const cylinder = (x, radius, bore = 0) => ({
  op: "cylinder",
  x,
  y: 0,
  zMin: 0,
  height: 1,
  radius,
  bore,
});
const bodies = (...specs) =>
  describe(
    oc,
    specs.map((s) => buildSolid(oc, s)),
  );

test("a fixed joint must touch without occupying the same material", () => {
  const post = bodies(cylinder(0, 1));
  const housing = bodies(cylinder(0, 2, 1));
  seated(oc, post, housing, "journal");
  assert.throws(
    () => seated(oc, bodies(cylinder(0, 0.98)), housing, "loose"),
    /loose: gap/,
  );
  assert.throws(
    () => seated(oc, bodies(cylinder(0, 1.02)), housing, "tight"),
    /tight: overlap/,
  );
  assert.throws(() => minimumGap(oc, [], housing), /No measurable/);
  const loose = bodies(cylinder(0, 0.98));
  checkFit(oc, loose, housing, "running", { min: 0.015, max: 0.025 });
  assert.throws(
    () => checkFit(oc, loose, housing, "too wide", { max: 0.01 }),
    /too wide/,
  );
});

test("the full pair report agrees with the compound check and keeps optional interference meshes", () => {
  const a = bodies(cylinder(0, 1), cylinder(6, 1));
  const b = bodies(cylinder(1, 1));
  const { volume, candidates } = interference(oc, a, b);
  assert.equal(candidates, 1);
  const report = measureShapes(oc, a[0].shape, b[0].shape, true);
  assert.ok(report.mesh.positions.length > 0 && report.overlapDepthMm > 0);
  assert.ok(Math.abs(volume - report.overlapVolumeMm3) < 1e-8);
  assert.equal(report.minDistanceMm, 0);
});

test("the sweep catches a mid-stroke collision even when both ends clear", () => {
  const a = bodies(cylinder(3, 0.4)),
    b = bodies(cylinder(0, 3));
  const at = (angle) => ({
    point: [0, 0, 0],
    direction: [0, 0, 1],
    angle,
    translation: [0, 3, 0],
  });
  const safe = [at(0), at(-Math.PI)];
  assert.ok(
    checkSweep(oc, a, b, "arm", safe, { min: 0.1 }).every((g) => g > 0.1),
  );
  assert.throws(
    () =>
      checkSweep(oc, a, b, "arm", [safe[0], at(-Math.PI / 2), safe[1]], {
        min: 0.1,
      }),
    /arm pose 1/,
  );
  assert.throws(() => checkSweep(oc, a, b, "arm", []), /empty sweep/);
});

test("a sliding fit alone does not retain an arbor", () => {
  const sleeve = bodies(cylinder(0, 2, 1));
  const shaft = cylinder(0, 0.99);
  const end = (zMin) => ({ ...cylinder(0, 1.3), height: 0.1, zMin });
  const captured = bodies(shaft, end(-0.12), end(1.02));
  retained(oc, captured, sleeve, "captured", { travel: 0.05 });
  assert.throws(
    () =>
      retained(oc, bodies(shaft, end(1.02)), sleeve, "loose", { travel: 0.05 }),
    /loose escapes/,
  );
});

test("a single machined blank cannot contain detached solids", () => {
  singleSolid(oc, buildSolid(oc, cylinder(0, 2)), "plate");
  const loose = buildSolid(oc, {
    op: "fuse",
    items: [cylinder(0, 2), cylinder(5, 1)],
  });
  assert.throws(() => singleSolid(oc, loose, "plate"), /plate: disconnected/);
});
