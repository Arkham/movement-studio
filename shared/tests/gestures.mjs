import assert from "node:assert/strict";
import { test } from "node:test";
import { gestures } from "../renderer/gestures.js";

function fixture() {
  const calls = [];
  const host = { setPointerCapture() {} };
  gestures(host, {
    zoom: (...delta) => calls.push(["zoom", ...delta]),
    drag: (...delta) => calls.push(["drag", ...delta]),
    tap: () => calls.push(["tap"]),
    crown: {
      grip: (e) => (e.clientX === 0 ? { x: 0, y: 1 } : null),
      drag: ({ along, across }) => calls.push(["stem", along, across]),
      release: (tap) => calls.push(["release", tap]),
    },
  });
  const pointer = (type, x, y, id = 1, button = 0) =>
    host["onpointer" + type]({ pointerId: id, button, clientX: x, clientY: y });
  return { calls, pointer, host };
}

test("a crown drag keeps its projected axis and includes the release position", () => {
  const { calls, pointer } = fixture();
  pointer("down", 0, 2);
  pointer("move", 6, 4);
  pointer("up", 8, 9);
  assert.deepEqual(calls, [
    ["stem", 2, 6],
    ["stem", 7, 8],
    ["release", false],
  ]);
});

test("pinching cancels a crown pull and cannot also select a part", () => {
  const { calls, pointer } = fixture();
  pointer("down", 0, 0);
  pointer("down", 10, 0, 2);
  pointer("move", 20, 0, 2);
  pointer("up", 20, 0, 2);
  pointer("up", 0, 0);
  assert.deepEqual(calls, [
    ["release", false],
    ["zoom", 2, 5, 0],
  ]);
});

test("a pinch starts at the latest drag position and resumes with the remaining finger", () => {
  const { calls, pointer } = fixture();
  pointer("down", 10, 10);
  pointer("move", 100, 10);
  pointer("down", 120, 10, 2);
  pointer("move", 140, 10, 2);
  pointer("up", 100, 10);
  pointer("move", 141, 12, 2);
  pointer("up", 141, 12, 2);
  assert.deepEqual(calls, [
    ["drag", 90, 0, false],
    ["zoom", 2, 10, 0],
    ["drag", 1, 2, false],
  ]);
});

test("two-finger taps and lost pointer capture never select a part", () => {
  const { calls, pointer, host } = fixture();
  pointer("down", 1, 10);
  pointer("down", 20, 10, 2);
  pointer("up", 20, 10, 2);
  pointer("up", 1, 10);
  pointer("down", 0, 10);
  host.onlostpointercapture({ pointerId: 1 });
  pointer("up", 0, 10);
  assert.deepEqual(calls, [["release", false]]);
});

test("only a primary tap selects; a pan and a cancelled orbit do not", () => {
  const { calls, pointer } = fixture();
  pointer("down", 9, 6, 1, 2);
  pointer("move", 10, 8);
  pointer("up", 10, 8);
  pointer("down", 2, 2);
  pointer("move", 4, 5);
  pointer("cancel", 4, 5);
  pointer("down", 3, 3);
  pointer("up", 3, 3);
  assert.deepEqual(calls, [
    ["drag", 1, 2, true],
    ["drag", 2, 3, false],
    ["tap"],
  ]);
});
