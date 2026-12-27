import assert from "node:assert/strict";
import { test } from "node:test";
import { canonicalJson } from "../cad/canonical.mjs";

test("canonicalJson ignores sub-nanometre float noise and signed zero", () => {
  const nominal = { x: 17.064054965483464, y: 0, list: [Math.PI] };
  const perturbed = {
    x: 17.064054965483464 + 1e-14,
    y: -1e-16,
    list: [Math.PI - 1e-15],
  };
  assert.equal(canonicalJson(nominal), canonicalJson(perturbed));
  assert.notEqual(canonicalJson({ x: 1.0 }), canonicalJson({ x: 1.0 + 1e-6 }));
});
