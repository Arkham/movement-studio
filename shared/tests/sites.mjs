import assert from "node:assert/strict";
import { test } from "node:test";
import { mkdtempSync, mkdirSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { lazySites } from "../../scripts/sites.mjs";

function request(sites, url, method = "GET") {
  return new Promise((resolve, reject) =>
    sites.handle(
      { url, method },
      {
        writeHead(code) {
          this.code = code;
        },
        end(body) {
          resolve([this.code, body?.toString()]);
        },
      },
      (error) => (error ? reject(error) : resolve("next")),
    ),
  );
}

test("only a visited movement starts Vite, once even on concurrent loads", async (t) => {
  const dir = mkdtempSync(join(tmpdir(), "studio-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  mkdirSync(join(dir, "public"));
  writeFileSync(join(dir, "public/cover.webp"), "cover");
  const events = [];
  const sites = lazySites(
    [{ slug: "one", dir, cover: true }, { slug: "two" }],
    (slug) => events.push("prepare " + slug),
    (_, base) => {
      events.push("open " + base);
      return {
        middlewares(req, res) {
          res.writeHead(200);
          res.end(req.url);
        },
        close() {
          events.push("close " + base);
        },
      };
    },
  );
  assert.equal(await request(sites, "/"), "next");
  assert.equal(await request(sites, "/one-more/"), "next");
  assert.deepEqual(await request(sites, "/one/cover.webp?version=1"), [
    200,
    "cover",
  ]);
  assert.deepEqual(await request(sites, "/two/cover.webp"), [404, undefined]);
  assert.deepEqual(events, []);
  const paths = ["/one/?tab=back", "/one/elm.js", "/one/@vite/client"];
  assert.deepEqual(
    await Promise.all(paths.map((url) => request(sites, url))),
    paths.map((url) => [200, url]),
  );
  await sites.close();
  assert.deepEqual(events, ["prepare one", "open /one/", "close /one/"]);
});

test("failed preparation can be retried and shutdown waits for a starting site", async () => {
  let attempts = 0,
    started,
    finish,
    closed = false;
  const starting = new Promise((resolve) => (started = resolve));
  const sites = lazySites(
    [{ slug: "one" }],
    () => {
      if (!attempts++) throw Error("busy");
    },
    () =>
      new Promise((resolve) => {
        started();
        finish = resolve;
      }),
  );
  await assert.rejects(request(sites, "/one/"), /busy/);
  const req = sites.handle({ url: "/one/" }, {}, assert.fail);
  await starting;
  const closing = sites.close();
  finish({
    close() {
      closed = true;
    },
  });
  await Promise.all([req, closing]);
  assert.equal(closed, true);
  assert.equal(attempts, 2);
});
