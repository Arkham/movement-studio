import assert from "node:assert/strict";
import { test } from "node:test";
import { mountLoader, progressStream, readBytes } from "../renderer/loader.js";

function streamResponse(chunks, headers = {}) {
  const body = new ReadableStream({
    start(controller) {
      for (const chunk of chunks) controller.enqueue(new Uint8Array(chunk));
      controller.close();
    },
  });
  return new Response(body, { headers });
}

test("readBytes reports chunk progress from Content-Length or an explicit total", async () => {
  const fromHeader = [];
  const a = await readBytes(
    streamResponse(
      [
        [1, 2],
        [3, 4, 5, 6],
      ],
      { "content-length": "6" },
    ),
    (p) => fromHeader.push(p),
  );
  assert.deepEqual([...a], [1, 2, 3, 4, 5, 6]);
  assert.deepEqual(fromHeader, [2 / 6, 1]);

  const fromTotal = [];
  const b = await readBytes(
    streamResponse([
      [7, 8],
      [9, 10],
    ]),
    (p) => fromTotal.push(p),
    4,
  );
  assert.deepEqual([...b], [7, 8, 9, 10]);
  assert.deepEqual(fromTotal, [0.5, 1]);
});

test("progressStream passes through unchanged when total length is unknown", async () => {
  const seen = [];
  const res = streamResponse([[1, 2, 3]]);
  const bytes = new Uint8Array(
    await new Response(progressStream(res, (p) => seen.push(p))).arrayBuffer(),
  );
  assert.deepEqual([...bytes], [1, 2, 3]);
  assert.deepEqual(seen, []);
});

test("mountLoader appends a clamped progress element and removes it cleanly", () => {
  const children = [];
  const attrs = {};
  let removed = 0;
  const element = {
    className: "",
    setAttribute: (k, v) => (attrs[k] = v),
    remove: () => removed++,
  };
  const prev = globalThis.document;
  globalThis.document = { createElement: () => element };
  try {
    const loader = mountLoader({ append: (el) => children.push(el) });
    assert.equal(children[0], element);
    assert.equal(element.className, "loader");
    assert.equal(attrs["aria-label"], "Loading the movement");
    loader.update(0.4);
    assert.equal(element.value, 0.4);
    loader.update(2.5);
    assert.equal(element.value, 1);
    loader.update(-1);
    assert.equal(element.value, 0);
    loader.update(NaN);
    assert.equal(element.value, 0);
    loader.remove();
    assert.equal(removed, 1);
  } finally {
    globalThis.document = prev;
  }
});
