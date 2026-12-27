import assert from "node:assert/strict";
import { test } from "node:test";
import { chromium } from "playwright";
import { preview } from "vite";

function study(id, exercise) {
  test(id + " disassembly", async (t) => {
    const server = await preview({
      preview: { host: "127.0.0.1", port: 0 },
    });
    t.after(() => server.close());
    const browser = await chromium.launch({
      args: ["--enable-unsafe-swiftshader"],
    });
    t.after(() => browser.close());
    const page = await browser.newPage({
      viewport: { width: 980, height: 700 },
      deviceScaleFactor: 0.5,
    });
    page.setDefaultTimeout(60000);
    const errors = [];
    page.on("pageerror", (e) => errors.push(e.message));
    page.on("console", (message) => {
      if (message.type() === "error" && /shader|WebGL/i.test(message.text()))
        errors.push(message.text());
    });
    const home = server.resolvedUrls.local[0];
    const path = home + id + "/";
    await page.goto(home);
    assert.equal(await page.locator(`a[href="./${id}/"]`).count(), 1);
    let releaseMeshes;
    const meshesHeld = new Promise((resolve) => (releaseMeshes = resolve));
    await page.route(
      "**/cad-nominal.bin*",
      async (route) => {
        await meshesHeld;
        await route.continue();
      },
      { times: 1 },
    );
    await page.goto(home + id + "?tab=disassembly");
    assert.equal(page.url(), path + "?tab=disassembly");
    await page.waitForSelector(".loader", { state: "visible" });
    releaseMeshes();
    await page.waitForSelector(".split-mode watch-stage canvas");
    await page.waitForSelector(".loader", { state: "detached" });
    await page.waitForSelector('.mode.active[aria-label="Exploded"]');
    assert.deepEqual(
      await page
        .locator("aside.build-panel .pair")
        .evaluateAll((rows) =>
          rows.map((row) => row.getAttribute("aria-label")),
        ),
      ["Complete stack", "Numbered tray", "Disassembly"],
    );
    const header = page.locator("header");
    assert.equal(
      await header.getByRole("button", { name: "Manual" }).count(),
      id === "seiko-7009" ? 1 : 0,
    );
    const source = header.getByRole("link", { name: "GitHub" });
    assert.equal(await source.textContent(), "");
    assert.equal(await source.locator("svg").count(), 1);
    assert.equal(
      await source.getAttribute("href"),
      `https://github.com/Arkham/movement-studio/tree/main/movements/${id}`,
    );
    const progress = page.getByLabel("Disassembly step", { exact: true });
    const button = (name) => page.getByRole("button", { name, exact: true });
    assert.ok(await button("Previous part").first().isDisabled());
    await exercise(page, button, progress);
    await button("Exploded").click();
    await page.waitForURL(path + "?tab=exploded");
    await page.waitForSelector(".split-mode", { state: "detached" });
    await page.goBack();
    await page.waitForURL(path + "?tab=disassembly");
    await page.waitForSelector(".split-mode .step-controls");
    assert.equal(page.url(), path + "?tab=disassembly");
    await checkPlayback(page, button, id);
    await checkStudies(page, button, id);
    await page.getByRole("link", { name: "All movements" }).click();
    await page.waitForURL(home);
    assert.deepEqual(errors, []);
  });
}

async function checkStudies(page, button, id) {
  await button("Meshing").click();
  const phase = page.getByLabel("Tooth phase");
  await phase.fill("625");
  await page.getByText("62%", { exact: true }).waitFor();
  const trace = page.locator(".mesh-lines polyline");
  const path = await trace.getAttribute("points");
  await phase.fill("375");
  await page.getByText("37%", { exact: true }).waitFor();
  assert.equal(await trace.getAttribute("points"), path);
  await button("Toggle tilt").click();
  await page.waitForFunction(
    (before) =>
      document.querySelector(".mesh-lines polyline").getAttribute("points") !==
      before,
    path,
  );
  await button("Pitch guides").click();
  await page.waitForSelector(".mesh-lines", { state: "detached" });
  await button("Pitch guides").click();
  await page.waitForSelector(".mesh-lines svg");
  await button("Fit pair").click();
  await page.waitForSelector('[aria-label="Fit pair"][aria-pressed="true"]');

  await button("Overlay").click();
  const blend = page.getByLabel("Model opacity");
  if (id === "st-36") {
    await page.waitForFunction(() =>
      performance
        .getEntriesByType("resource")
        .some(({ name }) => name.endsWith("/bridges.webp")),
    );
    await page.evaluate(() => {
      const gl = document
        .querySelector("watch-stage canvas")
        .getContext("webgl2");
      const draw = gl.drawElements.bind(gl);
      window.meshDraws = 0;
      gl.drawElements = (...args) => {
        window.meshDraws++;
        return draw(...args);
      };
    });
  }
  await blend.fill("75");
  await button("75%").waitFor();
  await button("Edges").click();
  await page.getByText("Cyan · model").waitFor();
  await button("Red / cyan").click();
  await button("Fade").click();
  await button("75%").click();
  await button("50%").waitFor();
  if (id === "st-36") {
    assert.equal(await page.evaluate(() => window.meshDraws), 0);
    await button("2×").click();
    await page.waitForFunction(() => window.meshDraws > 0);
  }

  await button("CAD").click();
  const panel = page.getByLabel("Assembly inspection");
  await panel.getByRole("button", { name: "Stack", exact: true }).click();
  await panel.locator(".stack-row").first().waitFor();
  await button("X-ray").click();
  await page.waitForSelector('[aria-label="X-ray"][aria-pressed="true"]');
  if (id === "st-36") {
    await button("Parts").click();
    await panel.getByRole("button", { name: /Small seconds hand/ }).click();
    await button("Z").click();
    await button("Cut").click();
    await panel.getByText("Open CASCADE · solid section").waitFor();
    await button("Off").click();
    await panel.getByText(/Open CASCADE · .* faces/).waitFor();
  } else {
    assert.equal(
      await page.locator("cad-stage").evaluate((stage) => !!stage.worker),
      false,
    );
  }
}

async function checkLayers(page, button, id) {
  await button("Bridges").click();
  await button("Hide Escapement").click();
  await button("Show Escapement").waitFor();
  const expected = await page.locator("aside .row.hidden").allTextContents();
  assert.equal(expected.length, 2);
  const back = async () => {
    await page.waitForSelector('.mode.active[aria-label="Back"]');
    assert.equal(
      await page.locator("aside .row.active").textContent(),
      "Bridges",
    );
    assert.deepEqual(
      await page.locator("aside .row.hidden").allTextContents(),
      expected,
    );
  };
  if (id === "st-36") {
    const stage = await page.locator("watch-stage").boundingBox();
    const x = stage.x + 60,
      y = stage.y + stage.height / 3;
    const turns = [];
    const record = (frame) =>
      turns.push(new URL(frame.url()).searchParams.get("tab"));
    page.on("framenavigated", record);
    await page.mouse.move(x, y);
    await page.mouse.down();
    for (const dx of [170, 178, 172, 178, 172, 178, 202]) {
      await page.mouse.move(x + dx, y);
      await page.evaluate(() => new Promise(requestAnimationFrame));
    }
    await page.waitForSelector('.mode.active[aria-label="Dial"]');
    await page.mouse.move(x, y);
    await page.mouse.up();
    await back();
    page.off("framenavigated", record);
    assert.deepEqual(turns, ["dial", "back"]);
  }
  await button("Flip movement").click();
  await page.waitForSelector('.mode.active[aria-label="Dial"]');
  await button("Flip movement").click();
  await back();
  await button("Show all layers").click();
  await button("Hide Escapement").waitFor();
  assert.equal(await page.locator("aside .row.hidden").count(), 0);
}

async function checkPlayback(page, button, id) {
  await page.evaluate(() => {
    window.impacts = 0;
    const start = AudioBufferSourceNode.prototype.start;
    AudioBufferSourceNode.prototype.start = function (...args) {
      window.impacts++;
      return start.apply(this, args);
    };
  });
  await button("Back").click();
  await page.waitForSelector(".transport beat-scope");
  assert.equal(await page.locator(".tools .speaker").count(), 0);
  assert.equal(await page.locator(".transport .pulse").textContent(), "6 bps");
  assert.equal(await page.evaluate(() => window.impacts), 0);
  await button("Enable sound").click();
  await page.waitForFunction(() => window.impacts >= 3);
  await button("Pause").click();
  await button("Play").waitFor();
  await checkLayers(page, button, id);
  await button("Escapement").click();
  const scrubber = page.getByLabel("Scrub balance cycle");
  const start = await scrubber.inputValue();
  await page.waitForFunction(
    (value) => document.querySelector(".scrubber input").value !== value,
    start,
  );
  await button("Mute sound").click();
  await button("Pause").click();
}

study("seiko-7009", async (page, button, progress) => {
  assert.equal(await progress.getAttribute("max"), "55");
  await page.waitForFunction(() => document.querySelector("watch-stage").split);
  const stage = page.locator("watch-stage");
  await page.waitForFunction(async () => {
    const stage = document.querySelector("watch-stage");
    const frame = stage.lastFrame;
    await new Promise(requestAnimationFrame);
    await new Promise(requestAnimationFrame);
    return stage.lastFrame === frame;
  });
  assert.ok(
    await stage.evaluate(async (element) => {
      const before = element.lastFrame;
      element.dispatchEvent(new PointerEvent("pointermove"));
      element.dispatchEvent(new MouseEvent("mousemove"));
      await new Promise(requestAnimationFrame);
      await new Promise(requestAnimationFrame);
      return element.lastFrame === before;
    }),
    "hovering a fixed disassembly pose should not redraw it",
  );
  assert.equal(await page.locator(".step-controls .part-number").count(), 0);
  await page.locator('aside [aria-label="Numbered tray"]').click();
  await page.waitForSelector("#labels .number");
  assert.equal(await page.locator("#labels .number").count(), 55);
  const bridge = page.getByRole("button", { name: /48 Center wheel bridge/ });
  await bridge.hover();
  await page
    .getByText("48 · Center wheel bridge · Part no. 122 004", { exact: true })
    .waitFor();
  assert.match(await bridge.getAttribute("title"), /122 004/);
  await bridge.click();
  await page
    .locator('.step-controls .part-number:text-is("Part no. 122 004")')
    .waitFor();
  await page.locator('aside [aria-label="Numbered tray"]').click();
  assert.equal(
    await page.locator('#labels .number span:text-is("54")').count(),
    0,
  );
  await page.getByRole("button", { name: /55 Winding stem/ }).click();
  await page.waitForSelector('.step-controls .readout:text-is("Fig. 55")');
  assert.equal(await progress.inputValue(), "54");
  await page.getByLabel("Browse disassembly steps").selectOption("24");
  await button("Manual").click();
  await page.waitForSelector("pdf-page canvas");
  await page.waitForSelector('.reference.chosen:text-is("24")');
  await button("Next part").first().click();
  await page.waitForSelector('.reference.chosen:text-is("25")');
  await page.locator('.reference:text-is("37")').click();
  await page.waitForSelector('.step-controls .readout:text-is("Fig. 37")');
  const pages = page.getByLabel("Manual page");
  await pages.selectOption("6");
  await page.waitForSelector('.guide-nav [aria-label="Next page"]:disabled');
  await button("Previous page").click();
  await page.waitForFunction(
    () => document.querySelector(".guide-nav select").value === "5",
  );
  await pages.selectOption("1");
  await page.waitForSelector(
    '.guide-nav [aria-label="Previous page"]:disabled',
  );
  await button("Next page").click();
  await page.waitForSelector('.reference:text-is("53")');
  assert.equal(await progress.inputValue(), "37");
  await page.locator('.reference:text-is("53")').click();
  await page.waitForSelector('.step-controls .readout:text-is("Fig. 53")');
  await button("Next part").first().click();
  await page.waitForSelector('.reference.chosen:text-is("55")');
  assert.equal(await progress.inputValue(), "54");
  assert.equal(await pages.inputValue(), "2");
  assert.deepEqual(
    await page
      .locator("watch-stage")
      .evaluate((stage) =>
        stage.root.children
          .filter((layer) => layer.visible)
          .map((layer) => layer.userData.key),
      ),
    ["0", "55", "56"],
  );
  await button("Close PDF").click();
  await page.keyboard.press("ArrowRight");
  await page.waitForSelector('.step-controls .readout:text-is("Fig. 56")');
  assert.ok(await button("Next part").isDisabled());
  await page.setViewportSize({ width: 390, height: 844 });
  await page.waitForFunction(() => {
    const box = (selector) =>
      document.querySelector(selector).getBoundingClientRect();
    const stage = box("watch-stage");
    return (
      stage.height > stage.width &&
      stage.top >= box(".deck").bottom &&
      stage.bottom <= box(".tools").top &&
      stage.bottom <= box(".dock").top
    );
  });
  await page.setViewportSize({ width: 1080, height: 760 });
});

study("st-36", async (page, button, progress) => {
  assert.equal(await progress.getAttribute("max"), "58");
  await page.setViewportSize({ width: 500, height: 928 });
  assert.equal(await page.locator(".deck .stepper").count(), 0);
  const tabs = await page.locator(".modes").boundingBox();
  const stage = await page.locator("#stage").boundingBox();
  assert.ok(
    stage.y >= tabs.y + tabs.height && stage.y - tabs.y - tabs.height < 12,
  );
  await button("Next part").click();
  await page.waitForSelector('.step-controls .readout:text-is("02")');
  await page.setViewportSize({ width: 980, height: 700 });
  const select = page.getByLabel("Browse disassembly steps");
  const choose = async (name) =>
    select.selectOption(
      await select
        .locator("option")
        .filter({ hasText: name })
        .getAttribute("value"),
    );
  const screws = '.step-controls strong:text-is("Train bridge screws")';
  await choose("Train bridge screws");
  await page.waitForSelector(screws);
  await button("Next part").click();
  await page.waitForSelector('.step-controls strong:text-is("Train bridge")');
  await page.keyboard.press("ArrowLeft");
  await page.waitForSelector(screws);
  for (const side of ["Upper", "Lower"]) {
    await choose(side + " pierced jewel");
    await page.waitForSelector('.details strong:text-is("Ruby / turned gold")');
    await page.waitForSelector(
      '.step-controls strong:text-is("' + side + ' pierced jewel")',
    );
  }
  await page.locator('aside [aria-label="Numbered tray"]').click();
  await page.waitForSelector("#labels .number");
  assert.equal(await page.locator("#labels .number").count(), 62);
  await page.getByRole("button", { name: /Train bridge screw 2$/ }).click();
  await page.waitForURL("**?tab=disassembly");
  await page.waitForSelector(screws);
});
