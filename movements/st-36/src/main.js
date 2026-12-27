import * as T from "three";
import { gestures, pickPart } from "../../../shared/renderer/gestures.js";
import { rubyEmission, rubyIntensity } from "../../../shared/renderer/ruby.js";
import {
  orientStack,
  stackAngle,
  stackTilt,
} from "../../../shared/renderer/stack.js";
import {
  layerFlash,
  selectionEmission,
} from "../../../shared/renderer/selection-glow.js";
import { trayLayout } from "../../../shared/renderer/tray.js";
import { comparisonViews } from "../../../shared/renderer/comparison.js";
import { loupe } from "./loupe";
import { transferRibbon as packRibbon } from "../../../shared/renderer/mainspring.js";
import { flex } from "../../../shared/renderer/hairspring.js";
import { bendLeaf } from "./keyless-motion";
import { bendWire, ratchetSound, strikeSample } from "./ratchet";
import { installAudio } from "../../../shared/renderer/audio.js";
import { cadSession } from "./cad-session";
import { CadStage, cadMaterial, inArea, housingOnly } from "./cad-stage";
import { metal } from "./metal";
import { loadStage, project } from "../../../shared/renderer/packed-stage.js";
import { finishes } from "./finishes";
import { register, comparison } from "./photo-overlay";
import "./style.css";

const dialWorks = "Dial-side works";

function assemblyLayer({ group, id }) {
  if (group === "Dial & hands") return id.endsWith("Hand") ? "Hands" : "Dial";
  if (group === "Motion work" || group === "Keyless work") return dialWorks;
  return id === "escape" ? "Escapement" : group;
}

const describe = ({ pieces, ...entry }) => {
  const [min, max] = entry.bounds;
  return {
    ...entry,
    layer: assemblyLayer(entry),
    finish: finishes[entry.id][0],
    volume: pieces.reduce((total, p) => total + p.volume, 0).toFixed(3),
    solids: pieces.length,
    dimensions: max.map((v, i) => (v - min[i]).toFixed(1)).join("×"),
  };
};

const sound = ratchetSound(
  installAudio({ pitch: 0.84, decay: 1.2 }, (rate) =>
    Array.from({ length: 5 }, (_, i) => strikeSample(rate, i)),
  ),
);

async function boot() {
  const context = await loadStage({
    describe,
    metal,
    flags: (parts, meta) => ({ parts, report: meta.report }),
  });
  const { app } = context;
  stage(context);
  findStep(app).catch(console.warn);
}

// Too big for git, so not every copy has it. A cold server can take seconds to
// answer, so nothing waits for this. Vite answers a miss with a page.
async function findStep(app) {
  const { ok, headers } = await fetch("./st-36.step", { method: "HEAD" });
  app.ports.stepFound.send(ok && !/html/.test(headers.get("content-type")));
}

function stage({
  app,
  parts,
  meta,
  render,
  animate,
  host,
  labels,
  renderer,
  scene,
  light,
  camera,
  root,
  finish,
}) {
  const inspection = new CadStage(parts);
  const compare = comparison(renderer, schedule, renderView);
  const mark = document.createElement("div");
  mark.className = "cycle-overlay";
  mark.hidden = true;
  host.append(mark);
  const tags = [
    "Balance wheel",
    "Hairspring",
    "Roller jewel",
    "Pallet fork",
    "Escape wheel",
  ].map((name, i) => {
    const tag = document.createElement("div");
    tag.className = "bench-tag";
    const leader = document.createElement("div"),
      caption = document.createElement("span");
    leader.className = "leader";
    caption.className = i < 2 ? "tag-left" : "tag-right";
    caption.textContent = name;
    tag.append(leader, caption);
    mark.append(tag);
    return tag;
  });
  function pivotAt(mesh, axis, angle) {
    mesh.rotation.z = angle;
    mesh.position
      .set(axis.x, axis.y, 0)
      .applyQuaternion(mesh.quaternion)
      .negate();
    mesh.position.x += axis.x;
    mesh.position.y += axis.y;
  }
  let frame;
  animate.subscribe((value) => {
    frame = value;
    schedule();
  });
  const session = cadSession(app, parts, meta, schedule, root);
  const inspect = loupe(root, parts);
  let state,
    zoom = 1,
    dx = 0,
    dy = 0,
    rx = 0,
    ry = 0,
    width,
    height,
    pending = false;
  const flash = layerFlash();
  const isolatedGroup = (s) =>
    s?.tab === "Back" &&
    ["Balance", "Barrel"].includes(s.layers.selection) &&
    parts.every(
      ({ entry }) =>
        entry.layer === s.layers.selection ||
        s.layers.hidden.includes(entry.layer),
    )
      ? s.layers.selection
      : null;
  const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
  const assembly = (s) =>
    s && !s.mode && (s.tab === "Dial" || s.tab === "Back");
  const movable = (s) =>
    s &&
    s.tab !== "Overlay" &&
    s.mode !== "Sequence" &&
    !(s.tab === "Exploded" && !s.mode);
  let turning = null,
    dialOrigin = false,
    orbitChanged = false,
    lastScale = 0,
    lastLift = 0;
  function aim(next) {
    turning = null;
    if (
      !lastScale ||
      next.tab === "Meshing" ||
      next.tab === "CAD" ||
      state?.tab === "CAD" ||
      reducedMotion.matches ||
      !movable(state) ||
      !movable(next)
    )
      return;
    turning = {
      start: performance.now(),
      rotation: root.quaternion.clone(),
      position: root.position.clone(),
      scale: lastScale,
      lift: lastLift,
    };
  }
  function draw() {
    pending = false;
    if (!state || !width || !height || !frame) return;
    if (orbitChanged) {
      orbitChanged = false;
      app.ports.orbit.send({ x: rx + (dialOrigin ? Math.PI : 0), y: ry });
    }
    sound(frame, state.operable);
    if (isPhoto()) {
      compare.draw(state, zoom, dx, dy, width, height);
    } else if (state.mode === "Sequence") {
      const [part, assembly] = comparisonViews(width, height);
      renderView(part.width, part.height, part, true);
      renderView(assembly.width, assembly.height, assembly, false);
    } else renderView(width, height, null, false);
  }
  const dialSide = ({ group, id }) =>
    ["Dial & hands", "Motion work", "Keyless work"].includes(group) ||
    id.startsWith("lower");
  function renderView(w, h, rect, isolated) {
    const { tab, mode, step, reverse } = state;
    const selected =
      mode === "Sequence"
        ? state.removal.selected.map((n) => parts[n - 1])
        : [parts[step - 1]];
    const active = selected[0];
    const diameter = active.bounds.max.x - active.bounds.min.x;
    const screwGroup = selected.length > 1;
    const spacing = screwGroup ? 1.28 * diameter : 0;
    const groupWidth = diameter + spacing * (selected.length - 1);
    const separation = state.spread / 100;
    const stack = mode === "Stack";
    const solo = mode === "Part" || isolated,
      sequence = mode === "Sequence" && !isolated;
    const pairView = tab === "Meshing";
    const { a, b, cycles } = state.pair;
    const moduleSize = (2 * a.r) / a.n;
    const bench = tab === "Escapement",
      cad = tab === "CAD";
    const showTerminals = bench || (cad && state.area === "balance");
    const running =
      stack ||
      bench ||
      assembly(state) ||
      (cad &&
        (state.control === "Cycle" ||
          (state.control === "Crown" && state.operable)));
    const { pose, controls } = frame;
    const focus = bench
      ? {
          "Full assembly": [{ x: -6.18, y: -8.3 }, 21],
          "Pallet stones": [{ x: -9.1, y: -5.5 }, 8.6],
          "Balance complete": [pose.balance, 18.2],
          Hairspring: [pose.balance, 13.1],
          "Roller jewel": [{ x: -5.52, y: -8.68 }, 5.7],
        }[state.lens]
      : null;
    renderer.clippingPlanes = [];
    const layer = assembly(state) ? state.layers.selection : null;
    const pulse = flash(layer);
    if (pulse) schedule();
    const openBarrel = layer === "Barrel";
    const tray = !mode && tab === "Exploded",
      overlay = !mode && tab === "Overlay";
    const dial = mode ? dialSide(active.entry) : dialOrigin;
    const flip = dial !== reverse;
    const elapsed = turning ? (performance.now() - turning.start) * 0.001 : 1;
    // Let the last specular highlights settle without snapping to the target.
    const ease =
      Math.exp(-9 * elapsed) * (1 - T.MathUtils.smoothstep(elapsed, 0.4, 0.73));
    if (ease) schedule();
    else turning = null;
    let visible = () => true;
    const placeInTray = tray ? trayLayout(labels, parts.length, w, h) : null;
    const lift = state.spread * (cad ? 0.014 : 0.043);
    const tilt = stackTilt(w, h);
    const span = (lift * 20 + 7) * Math.sin(stackAngle);
    const group = isolatedGroup(state);
    let scale = group
      ? (zoom * Math.min(w, h)) / (group === "Balance" ? 20.4 : 19.6)
      : pairView
        ? state.pair.unit / moduleSize
        : bench
          ? zoom * Math.min(w / focus[1], h / (focus[1] * 0.8))
          : cad && !solo
            ? (zoom * Math.min(w / 47, h / 43)) / (1 + separation * 0.42)
            : stack
              ? zoom *
                Math.min(
                  w / (39 + span * Math.cos(tilt)),
                  h / (37 - span * Math.sin(tilt)),
                )
              : tray
                ? 1
                : solo
                  ? zoom *
                    Math.min(
                      (Math.min(w, h) * 0.69) / active.size,
                      (0.86 * w) / groupWidth,
                    )
                  : Math.min(w / (assembly(state) ? 48 : 46), h / 40) * zoom;
    let liftZ = stack || (cad && !solo && state.section === "Off") ? lift : 0;
    if (turning) {
      liftZ = T.MathUtils.lerp(liftZ, turning.lift, ease);
      scale = T.MathUtils.lerp(scale, turning.scale, ease);
    }
    lastLift = liftZ;
    lastScale = scale;
    project(camera, w, h, scale, dx, dy);
    root.rotation.set(rx, ry, 0);
    root.position.set(solo || tray ? 0 : -2.6, 0, 0);
    inspect(pairView ? state.pair : null);
    if (cad) {
      root.rotation.set(0, 0, 0);
      root.position.setScalar(0);
      lastScale = inspection.aim(state, w, h, zoom, dx, dy, rx, ry);
      visible = (p) => inArea(p, state.area);
    } else if (pairView) {
      visible = (p) => p.id === a.id || p.id === b.id;
    } else if (bench) {
      const angle = Math.atan2(
        pose.escape.y - pose.balance.y,
        pose.escape.x - pose.balance.x,
      );
      if (reverse) root.rotateX(Math.PI);
      root.rotateZ(-angle + 0.04);
      root.position
        .set(-focus[0].x, -focus[0].y, -1.1)
        .applyQuaternion(root.quaternion);
      visible = (p) =>
        [
          "fork",
          "escape",
          "staff",
          "balance",
          "hairspring",
          "studCarrier",
          "index",
          "regulator",
        ].includes(p.id) &&
        (state.lens !== "Balance complete" ||
          !["fork", "escape"].includes(p.id)) &&
        (!["Roller jewel", "Pallet stones"].includes(state.lens) ||
          ![
            "balance",
            "hairspring",
            "index",
            "regulator",
            "studCarrier",
          ].includes(p.id));
    } else if (stack) {
      root.position.setScalar(0);
      orientStack(root, tilt, rx, ry);
      if (reverse) root.rotateX(Math.PI);
      root.translateZ(-liftZ - 1.35);
    } else if (overlay) {
      root.rotation.set(0, 0, 0);
      root.position.setScalar(0);
      visible = register(camera, state, w, h, zoom, dx, dy);
    } else if (!tray && !solo) {
      if (flip) root.rotateX(Math.PI);
      if (group) {
        const center = group === "Balance" ? pose.balance : frame.drum;
        root.position
          .set(-center.x - (group === "Balance" ? 1.55 : 0), -center.y, -1.4)
          .applyQuaternion(root.quaternion);
      }
      visible = (p) =>
        sequence
          ? state.removal.remaining.includes(p.number)
          : !state.layers.hidden.includes(p.layer) &&
            !state.layers.peeled.includes(p.layer);
    }
    if (turning) {
      root.quaternion.slerp(turning.rotation, ease);
      root.position.lerp(turning.position, ease);
    }
    if (cad && state.section !== "Off" && !session.exact) {
      const axis = state.section.toLowerCase();
      const normal = new T.Vector3();
      normal[axis] = -1;
      root.updateMatrix();
      renderer.clippingPlanes = [
        new T.Plane(normal, state.cut).applyMatrix4(root.matrix),
      ];
    }
    if (tray) {
      root.rotation.set(0, 0, 0);
      camera.position.z = 1500;
    } else if (labels.style.gridTemplateColumns) {
      labels.style.gridTemplateColumns = "";
      labels.style.gridTemplateRows = "";
    }
    const spins = {
      secondsHand: frame.secondsHand,
      fourth: frame.seconds,
      minuteHand: frame.minutes,
      cannon: frame.minutes,
      centre: frame.centre,
      lever: controls.lever,
      settingBolt: controls.lever,
      yoke: controls.yoke,
      hourHand: frame.hours,
      hour: frame.hours,
      minute: frame.idler,
      intermediate: frame.intermediate,
      setting: frame.setting,
      third: frame.third,
      drum: frame.drum,
      arbor: frame.arbor,
      spring: frame.arbor,
      click: frame.click,
      ratchet: frame.arbor,
      ratchetBolt: frame.arbor,
      crownWheel: frame.crownWheel,
      lid: frame.drum,
      staff: pose.balance,
      balance: pose.balance,
      escape: pose.escape,
      fork: pose.fork,
    };
    for (const p of parts) {
      const { pivot, entry, size, center } = p;
      const chosen = selected.includes(p);
      pivot.visible = solo
        ? chosen
        : visible(entry) &&
          !(
            assembly(state) &&
            state.layers.selection === dialWorks &&
            controls.bare &&
            ["jumper", "jumperBolt"].includes(entry.id)
          );
      if (!pivot.visible) continue;
      pivot.position.copy(center);
      const moved = cad && state.cadPage === "Lab" && state.probe === entry.id;
      if (moved) pivot.position.z += state.shift / 1000;
      pivot.rotation.set(0, 0, 0);
      pivot.scale.setScalar(1);
      if (tray) {
        placeInTray(
          pivot,
          entry.number - 1,
          size,
          dialSide(entry),
          entry.id.includes("Bolt"),
        );
      } else if (solo && !cad) {
        pivot.position.setScalar(0);
        pivot.rotation.x = flip ? Math.PI : 0;
        if (entry.id === "staff") pivot.rotateY(1.94);
        if (entry.id === "cannon") pivot.rotateY(-1.32).rotateZ(Math.PI / 2);
        if (entry.id === "balance") pivot.rotateX(-0.45);
        if (entry.id === "upperCap" || entry.id === "lowerCap")
          pivot.rotateX(-1.14);
        if (screwGroup) {
          pivot.position.x =
            (selected.indexOf(p) - (selected.length - 1) / 2) * spacing;
          pivot.rotateX(-1.06);
        } else if (entry.id.includes("Bolt")) pivot.rotateY(1.06);
        if (entry.id === "fork" || entry.id === "escape") pivot.rotateX(-0.83);
      }
      if (pairView) {
        const thickness = Math.min(1, (1.4 * moduleSize) / p.depth);
        pivot.scale.z = thickness;
        pivot.position.z = (center.z - p.top) * thickness;
        const g = entry.id === a.id ? a : b;
        const joint = new T.Vector3(g.x, g.y, 0);
        pivot.rotation.z = ((g === a ? 1 : -1) * cycles * 2 * Math.PI) / g.n;
        pivot.position.sub(joint).applyQuaternion(pivot.quaternion).add(joint);
      }
      if (running) {
        const spin = spins[entry.id];
        if (["stem", "clutch", "winding"].includes(entry.id)) {
          const axis = new T.Vector3(center.x, 0, controls.stemZ);
          pivot.rotation.x =
            entry.id === "winding" ? controls.wind : controls.turn;
          pivot.position.sub(axis).applyQuaternion(pivot.quaternion).add(axis);
          if (entry.id === "clutch") pivot.position.x += controls.clutch;
          else if (entry.id !== "winding") pivot.position.x += controls.slide;
        }
        if (spin) {
          const joint = new T.Vector3(spin.x, spin.y, 0);
          pivot.rotation.z = spin.angle;
          pivot.position
            .sub(joint)
            .applyQuaternion(pivot.quaternion)
            .add(joint);
        }
      }
      // Separate along the assembly axis after rotating around the working joints.
      pivot.position.z += entry.level * liftZ;
      const highlight = sequence && chosen;
      pivot.children[0].children.forEach((mesh, i) => {
        mesh.userData.metal.userData.layerFlash.value =
          entry.layer === layer ? 0.31 * pulse : 0;
        const stud = entry.id === "hairspring" && i >= 3;
        if (!pairView)
          mesh.visible =
            !showTerminals ||
            (entry.id !== "studCarrier" &&
              entry.id !== "index" &&
              (entry.id !== "regulator" ||
                mesh.userData.metal.userData.surface === "pivot"));
        if (
          cad &&
          (state.area === "upper" || state.area === "lower") &&
          entry.id === "staff"
        )
          mesh.visible = i === 0;
        if (cad && state.area === "upper" && entry.id === "hairspring")
          mesh.visible = stud;
        // The closed face of the drum would hide the mainspring from the back.
        if (entry.id === "drum" && i === 0)
          mesh.visible =
            !openBarrel && !(cad && state.area === "barrel" && !state.spread);
        if (cad && housingOnly(entry.id, state.area))
          mesh.visible = mesh.userData.metal.userData.surface === "housing";
        if (
          overlay &&
          entry.id === "stem" &&
          ["Plan", "BarrelBridge"].includes(state.photo)
        )
          mesh.visible = i < 3;
        session.display(mesh, cad);
        if (entry.id === "jumper" || entry.id === "yokeSpring")
          bendLeaf(
            mesh.geometry,
            entry.id,
            !running
              ? 0
              : entry.id === "jumper"
                ? controls.pull
                : controls.shift,
          );
        if (entry.id === "clickSpring")
          bendWire(mesh.geometry, frame.click, running ? frame.click.angle : 0);
        if (entry.id === "hairspring") {
          if (i === 0)
            flex(
              mesh,
              pose.balance,
              running ? pose.balance.angle : 0,
              frame.hairspring,
            );
          if (i > 0 && !stud)
            pivotAt(mesh, pose.balance, running ? pose.balance.angle : 0);
        }
        if (entry.id === "spring" && mesh.geometry === mesh.userData.preview) {
          packRibbon(mesh, frame.drum, {
            reference: frame.reference,
            current: openBarrel || stack ? frame.pack : frame.reference,
            phase: frame.reference.phase,
          });
        }
        if (cad) {
          mesh.material = cadMaterial(
            mesh,
            moved || solo,
            state.ghost,
            entry.id === "stem" && running ? controls.flash : 0,
          );
          return;
        }
        if (mesh.userData.edges) mesh.userData.edges.visible = false;
        mesh.material =
          state.metal || !stack
            ? mesh.userData.metal
            : mesh.userData.illustration;
        const ruby = mesh.material.userData.isRuby;
        const feedback =
          state.operable && entry.id === "stem" ? controls.flash : 0;
        mesh.material.emissive.setHex(
          highlight
            ? selectionEmission
            : ruby
              ? rubyEmission
              : feedback
                ? 0x8a540c
                : 0,
        );
        mesh.material.emissiveIntensity =
          feedback || (ruby && !highlight ? rubyIntensity : 1);
      });
    }
    light(stack && state.metal, root.quaternion);
    if (cad) inspection.render(renderer, scene);
    else
      finish(
        scene,
        camera,
        scale,
        overlay,
        tray,
        overlay ? compare.target : null,
        rect,
        sequence ? selected.map((p) => p.pivot) : null,
      );
    mark.hidden = !(bench && state.labels && state.lens === "Full assembly");
    if (!mark.hidden) {
      const points = [
        [-8.24, -15.06, 1.71, -35, -48],
        [-1, -10, 2.05, -44, 54],
        [-5.01, -9.5, 1.07, 55, -120],
        [-7.35, -6.86, 0.95, 42, 90],
        [-12.52, -4.33, 0.74, 27, -60],
      ];
      points.forEach(([x, y, z, u, v], i) => {
        const at = new T.Vector3(x, y, z)
          .applyMatrix4(root.matrixWorld)
          .project(camera);
        const tag = tags[i];
        if (reverse && i !== 2) v = -v;
        tag.style.left = ((at.x + 1) * w) / 2 + u + "px";
        tag.style.top = ((1 - at.y) * h) / 2 + v + "px";
        tag.firstChild.style.width = Math.hypot(u, v) + "px";
        tag.firstChild.style.transform =
          "rotate(" + Math.atan2(-v, -u) + "rad)";
      });
    }
  }
  function schedule() {
    if (!pending) {
      pending = true;
      requestAnimationFrame(draw);
    }
  }
  function reset({ tab, mode }) {
    dialOrigin = tab === "Dial";
    orbitChanged = false;
    zoom = 1;
    dx = dy = ry = 0;
    const tilt =
      mode === "Sequence" || ["Dial", "Back", "Escapement"].includes(tab)
        ? 17
        : 5;
    rx = tab === "CAD" || mode === "Stack" ? 0 : T.MathUtils.degToRad(-tilt);
    schedule();
  }
  function magnify(f) {
    if (state.tab === "Meshing") {
      app.ports.meshZoom.send(f);
      return;
    }
    const next = T.MathUtils.clamp(zoom * f, 0.48, 8);
    dx *= next / zoom;
    dy *= next / zoom;
    zoom = next;
    schedule();
  }
  render.subscribe(({ state: next, fromOrbit }) => {
    // Crossing the edge changes the label, not the camera that produced it.
    if (fromOrbit) {
      state = next;
      return;
    }
    if (
      !state ||
      isolatedGroup(state) !== isolatedGroup(next) ||
      state.pair.a.id !== next.pair.a.id ||
      state.pair.b.id !== next.pair.b.id ||
      state.pair.fit !== next.pair.fit ||
      ["mode", "tab", "photo", "step", "lens", "area"].some(
        (k) => state[k] !== next[k],
      )
    ) {
      aim(next);
      reset(next);
    } else if (state.reverse !== next.reverse) aim(next);
    if (
      next.tab === "Overlay" &&
      (!state || state.zoomed !== next.zoomed || state.photo !== next.photo)
    ) {
      reset(next);
      zoom = next.zoomed ? 2 : 1;
    }
    if (state?.tab === "Overlay" && next.tab !== "Overlay") compare.reset();
    state = next;
    session.sync(state);
    schedule();
  });
  app.ports.camera.subscribe((a) => {
    if (a === 0) {
      aim(state);
      reset(state);
    } else magnify(a);
  });
  new ResizeObserver(() => {
    width = host.clientWidth;
    height = host.clientHeight;
    renderer.setSize(width, height);
    if (width && height) app.ports.meshSize.send({ width, height });
    schedule();
  }).observe(host);
  const isPhoto = () => state.tab === "Overlay" && !state.mode;
  const stem = parts.find((p) => p.entry.id === "stem");
  const gripBox = stem.pivot.children[0].children.find(
    (mesh) => mesh.userData.metal.userData.surface === "flutes",
  ).geometry.boundingBox;
  const gripOffset = gripBox.getCenter(new T.Vector3()).x - stem.center.x;
  // Lock the gesture to the stem's direction at pointer-down, even in an oblique view.
  function grip(e) {
    if (!state?.operable || !stem.pivot.visible || !width || !height)
      return null;
    const bounds = host.getBoundingClientRect();
    const project = (x) => {
      const v = new T.Vector3(x + gripOffset, 0, 0)
        .applyMatrix4(stem.pivot.matrixWorld)
        .project(state.tab === "CAD" ? inspection.camera : camera);
      return new T.Vector2(
        bounds.left + ((1 + v.x) * bounds.width) / 2,
        bounds.top + ((1 - v.y) * bounds.height) / 2,
      );
    };
    const center = project(0);
    const axis = project(1).sub(center);
    const extent = axis.length();
    if (extent < 0.1) axis.set(1, 0);
    else axis.normalize();
    const delta = new T.Vector2(e.clientX, e.clientY).sub(center);
    const slop = e.pointerType === "touch" ? 14 : 5;
    const radius = (gripBox.max.y - gripBox.min.y) / 2;
    const along =
      (stem.bounds.max.x - stem.center.x - gripOffset) * extent +
      radius * Math.sqrt(Math.max(0, lastScale ** 2 - extent ** 2));
    if (
      Math.abs(delta.dot(axis)) > along + slop ||
      Math.abs(delta.cross(axis)) > radius * lastScale + slop
    )
      return null;
    return axis;
  }
  gestures(host, {
    start: () => {
      turning = null;
    },
    zoom: magnify,
    crown: {
      grip,
      drag: app.ports.crownDrag.send,
      turn: app.ports.crownTurn.send,
      release: app.ports.crownRelease.send,
    },
    drag(x, y, pan) {
      if (state.tab === "Meshing") {
        app.ports.meshDrag.send(x - y);
        return;
      }
      if (pan || isPhoto()) {
        dx += x;
        dy += y;
      } else if (state.tab === "CAD") {
        ry -= x * 0.008;
        rx = T.MathUtils.clamp(rx - y * 0.008, -Math.PI, Math.PI);
      } else {
        ry += x * 0.009;
        rx += y * 0.009;
        orbitChanged = assembly(state) && !isolatedGroup(state);
      }
      schedule();
    },
    tap(e) {
      if (
        ["Part", "Sequence"].includes(state.mode) ||
        isPhoto() ||
        state.tab === "Meshing" ||
        state.tab === "Escapement"
      )
        return;

      const part = pickPart(
        e,
        host,
        state.tab === "CAD" ? inspection.camera : camera,
        parts.map((p) => p.pivot),
        renderer.clippingPlanes,
      );
      if (part) app.ports.picked.send(part.number);
    },
  });
}
boot().catch((e) => {
  console.error(e);
  document.body.textContent =
    "Unable to load the ST36 model. Check the CAD bundle and WebGL 2 support.";
});
