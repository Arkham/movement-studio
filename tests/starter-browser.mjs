import assert from "node:assert/strict";
import { test } from "node:test";
import { chromium } from "playwright";
import { preview } from "vite";

test("the generated viewer uses the Studio shell, tray and guided comparison", async (t) => {
  const server = await preview({
    configFile: false,
    root: "templates/movement",
    build: { outDir: "dist/site" },
    preview: { host: "127.0.0.1", port: 0 },
  });
  t.after(() => server.close());
  const browser = await chromium.launch({
    args: ["--enable-unsafe-swiftshader"],
  });
  t.after(() => browser.close());
  const page = await browser.newPage({
    viewport: { width: 1040, height: 760 },
    deviceScaleFactor: 0.6,
  });
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (e) => {
    if (e.type() === "error" && /shader|WebGL/i.test(e.text()))
      errors.push(e.text());
  });
  const button = (name) => page.getByRole("button", { name, exact: true });
  await page.goto(server.resolvedUrls.local[0] + "?tab=back");
  await page.waitForSelector("watch-stage canvas");
  await button("Wheel blank").click();
  await button("Show Arbor").waitFor();
  await button("Flip movement").click();
  await page.waitForURL("**?tab=dial");
  await button("Show Arbor").waitFor();
  const stage = await page.locator("watch-stage").boundingBox();
  const y = stage.y + stage.height / 2;
  await page.mouse.move(stage.x + 50, y);
  await page.mouse.down();
  await page.mouse.move(stage.x + 260, y);
  await page.mouse.up();
  await page.waitForURL("**?tab=back");
  await button("Show Arbor").waitFor();
  await button("Flip movement").click();
  await page.waitForURL("**?tab=dial");
  await button("Exploded").click();
  await page.waitForURL("**?tab=exploded");
  await page.getByLabel("Separation", { exact: true }).fill("45");
  await page
    .locator("aside")
    .getByRole("button", { name: "Numbered tray" })
    .click();
  await page.locator("#labels .number").nth(1).click();
  await page.waitForURL("**?tab=disassembly");
  await page.getByText("In context", { exact: true }).waitFor();
  const progress = page.getByLabel("Disassembly step", { exact: true });
  assert.equal(await progress.inputValue(), "2");
  await page.keyboard.press("ArrowRight");
  await page.waitForFunction(
    () =>
      document.querySelector(".step-controls strong")?.textContent ===
      "Bearing jewel",
  );
  await page.goBack();
  await page.waitForURL("**?tab=exploded");
  await page.setViewportSize({ width: 390, height: 844 });
  await button("Open disassembly").click();
  await page.locator(".split-mode .comparison-labels").waitFor();
  await button("Next part").click();
  await page.waitForFunction(
    () =>
      document.querySelector(".step-controls strong")?.textContent ===
      "Wheel blank",
  );
  assert.equal(await progress.inputValue(), "2");
  assert.deepEqual(errors, []);
});
