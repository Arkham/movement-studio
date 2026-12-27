import assert from "node:assert/strict";
import { test } from "node:test";
import initOC from "replicad-opencascadejs";
import {
  boundingBox,
  boundsOrNull,
  buildSolid,
  exportStep,
  measureVolume,
  tessellateShape,
} from "../cad/kernel.mjs";

const oc = await initOC();
const post = {
  op: "cylinder",
  x: 0,
  y: 0,
  zMin: 0,
  radius: 1,
  height: 2,
  bore: 0,
};

test("service labels and paint leave an exact solid unchanged", () => {
  const bare = buildSolid(oc, post);
  const labelled = buildSolid(oc, {
    op: "member",
    step: 17,
    role: "arbor",
    solid: { op: "paint", color: 0x123456, solid: post },
  });
  assert.ok(Math.abs(measureVolume(oc, bare) - 2 * Math.PI) < 1e-9);
  assert.deepEqual(boundingBox(oc, labelled), boundingBox(oc, bare));
  assert.deepEqual(tessellateShape(oc, labelled), tessellateShape(oc, bare));
});

test("tessellation releases native samples without modifying the solid", (t) => {
  const shape = buildSolid(oc, post);
  const first = tessellateShape(oc, shape);
  const samples = [];
  for (const name of ["Node", "Triangle"]) {
    const proto = oc.Poly_Triangulation.prototype;
    const original = proto[name];
    t.mock.method(proto, name, function (i) {
      const sample = original.call(this, i);
      samples.push(sample);
      return sample;
    });
  }
  assert.deepEqual(tessellateShape(oc, shape), first);
  assert.equal(
    samples.length,
    (first.positions.length + first.indices.length) / 3,
  );
  assert.ok(samples.every((sample) => sample.isDeleted()));
  shape.delete();
});

test("an empty intersection is valid for clearance, not a component", () => {
  const shape = buildSolid(oc, post);
  const other = buildSolid(oc, { ...post, x: 5 });
  const empty = new oc.BRepAlgoAPI_Common(shape, other).Shape();
  assert.equal(boundsOrNull(oc, empty), null);
  assert.throws(() => boundingBox(oc, empty), /Empty shape/);
});

test("successive STEP downloads have independent contents", () => {
  const shapes = [post, { ...post, x: 3 }].map((spec) => buildSolid(oc, spec));
  const both = exportStep(oc, shapes);
  const one = exportStep(oc, shapes.slice(1));
  for (const [bytes, count] of [
    [one, 1],
    [both, 2],
  ]) {
    const text = new TextDecoder().decode(bytes);
    assert.ok(text.startsWith("ISO-10303-21;"));
    assert.equal(text.match(/MANIFOLD_SOLID_BREP/g)?.length, count);
  }
});
