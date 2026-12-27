import assert from "node:assert/strict";
import { test } from "node:test";
import * as T from "three";
import { cadTransparency } from "../renderer/inspection.js";
import { rubies, rubyBlend } from "../renderer/ruby.js";

test("both shader and standard materials transmit the metal beneath the ruby", () => {
  for (const { through } of Object.values(rubies)) {
    for (const Material of [T.ShaderMaterial, T.MeshStandardMaterial]) {
      const mat = new Material(rubyBlend(through));
      assert.ok(mat.transparent && mat.opacity < 1 && mat.depthWrite);
      assert.equal(mat.side, T.FrontSide);
      assert.equal(mat.blendDst, T.ConstantColorFactor);
      assert.deepEqual(mat.blendColor.toArray(), through);
      mat.dispose();
    }
  }
  assert.ok(rubies.cap.through[0] > rubies.bearing.through[0]);
});

test("leaving CAD ghost mode restores translucent stones and opaque metal", () => {
  for (const isRuby of [true, false]) {
    const mat = new T.MeshStandardMaterial();
    mat.userData.isRuby = isRuby;
    cadTransparency(mat, true);
    assert.ok(mat.transparent && !mat.depthWrite);
    const ghost = mat.opacity;
    cadTransparency(mat, false);
    assert.equal(mat.transparent, isRuby);
    assert.ok(mat.depthWrite && mat.opacity > ghost);
    assert.equal(mat.opacity < 1, isRuby);
    mat.dispose();
  }
});
