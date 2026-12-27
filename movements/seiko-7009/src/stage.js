import * as T from "three";
import {
  rubies,
  rubyBlend,
  rubyShader,
} from "../../../shared/renderer/ruby.js";
import {
  layerFlash,
  selectionEmission,
  selectionGlow,
} from "../../../shared/renderer/selection-glow.js";
import { comparisonViews } from "../../../shared/renderer/comparison.js";
import { mountLoader } from "../../../shared/renderer/loader.js";
import { loadNominal, nominalReady } from "./cad-bundle";
import { CadMeshes } from "./cad-meshes";
import { orientStack, stackTilt } from "../../../shared/renderer/stack.js";
import { trayLayout } from "../../../shared/renderer/tray.js";

const path = (points) =>
  new T.Shape(points.map(([x, y]) => new T.Vector2(x, y)));
function geometry(spec) {
  if (spec.profile)
    return new T.LatheGeometry(
      spec.profile.map((p) => new T.Vector2(...p)),
      112,
    ).rotateX(Math.PI / 2);
  const shape = path(spec.path);
  shape.holes = spec.holes.map(path);
  return new T.ExtrudeGeometry(shape, {
    depth: spec.depth,
    bevelSize: spec.bevel,
    bevelOffset: spec.offset,
    bevelThickness: spec.bevel,
    bevelSegments: 1,
  });
}
function lettering(spec) {
  const canvas = document.createElement("canvas");
  canvas.width = 1024;
  canvas.height = 128;
  const ctx = canvas.getContext("2d");
  ctx.font = spec.font;
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.fillStyle = "#ffffff99";
  ctx.fillText(spec.text, 512, 69, 1010);
  ctx.fillStyle = spec.ink;
  ctx.fillText(spec.text, 512, 65, 1010);
  const map = new T.CanvasTexture(canvas);
  map.anisotropy = 4;
  return new T.Mesh(
    new T.PlaneGeometry(...spec.size),
    new T.MeshBasicMaterial({ map, transparent: true, depthWrite: false }),
  );
}

export class Stage extends HTMLElement {
  constructor() {
    super();
    this.layerFlash = layerFlash();
    this.renderer = new T.WebGLRenderer({ alpha: true });
    this.scene = new T.Scene();
    this.camera = new T.OrthographicCamera(-1, 1, 1, -1, 0.1, 100.1);
    this.camera.position.z = 50;
    this.target = new T.WebGLRenderTarget(1, 1, {
      depthTexture: new T.DepthTexture(1, 1),
      samples: 4,
    });
    this.post = new T.Scene();
    this.ortho = new T.OrthographicCamera(-1, 1, 1, -1, 0, 2);
    this.named = new Map();
    this.raycaster = new T.Raycaster();
    this.crownBox = new T.Box3();
  }
  connectedCallback() {
    this.addEventListener("pointerdown", this.pick);
    this.addEventListener("pointermove", this.hover);
    this.append(this.renderer.domElement);
    this.observer = new ResizeObserver(() => {
      this.renderer.setPixelRatio(Math.min(2, devicePixelRatio));
      this.renderer.setSize(this.clientWidth, this.clientHeight);
      this.target.setSize(
        this.renderer.domElement.width,
        this.renderer.domElement.height,
      );
      const size = { width: this.clientWidth, height: this.clientHeight };
      const { size: old, lastFrame: frame } = this;
      this.size = size;
      // Resizing clears the canvas and Elm only answers on the next tick.
      // Redraw before the browser paints, or every step flashes blank.
      if (frame?.tray && this.root) this.frame = frame;
      else if (this.root && frame && old?.width && old.height)
        this.frame = {
          ...frame,
          width: (frame.width * size.width) / old.width,
          height: (frame.height * size.height) / old.height,
        };
      this.send("viewport", size);
    });
    this.observer.observe(this);
  }
  disconnectedCallback() {
    this.request = null;
    this.loader?.remove();
    this.loader = null;
    cancelAnimationFrame(this.glowPending);
    this.glowPending = 0;
    this.removeEventListener("pointerdown", this.pick);
    this.removeEventListener("pointermove", this.hover);
    this.observer?.disconnect();
    this.dispose();
    this.selection?.dispose();
    this.post.children[0]?.geometry.dispose();
    this.pass?.dispose();
    this.target.dispose();
    this.renderer.dispose();
  }
  dispose() {
    this.scene.traverse((o) => {
      o.geometry?.dispose();
      o.material?.map?.dispose();
      o.material?.dispose();
    });
    this.scene.clear();
    this.named.clear();
  }
  send(name, detail) {
    this.dispatchEvent(new CustomEvent(name, { detail }));
  }
  set world(world) {
    this.request = world;
    this.error?.remove();
    this.loader?.remove();
    this.loader = null;
    this.dispose();
    this.root = null;
    this.cad = null;
    this.lastFrame = null;
    this.renderer.clear();
    if (!world.cad) {
      this.buildWorld(world);
      return;
    }
    const loader = nominalReady(world.cad) ? null : mountLoader(this);
    this.loader = loader;
    loadNominal(world.cad, (part) => loader?.update(part))
      .then((bundle) => {
        if (this.request !== world) return;
        this.cad = new CadMeshes(world, bundle, this.named);
        this.buildWorld(world);
        if (this.cad.pieces.size)
          throw new Error("CAD members left out of this view");
        if (this.lastFrame) this.frame = this.lastFrame;
      })
      .catch((error) => {
        if (this.request !== world) return;
        this.dispose();
        this.root = null;
        this.error = document.createElement("p");
        this.error.className = "cad-error";
        this.error.textContent =
          error.message + ". Run npm run elm and reload.";
        this.prepend(this.error);
        console.error(error);
      })
      .finally(() => {
        loader?.remove();
        if (this.loader === loader) this.loader = null;
      });
  }
  buildWorld({ layers, programs }) {
    this.lettering = [];
    this.root = new T.Group();
    this.fitKey = null;
    this.scene.add(this.root);
    if (!this.pass) {
      this.pass = new T.ShaderMaterial({
        uniforms: {
          img: { value: this.target.texture },
          depth: { value: this.target.depthTexture },
          scale: { value: new T.Vector2() },
          diagram: { value: false },
        },
        vertexShader: programs.postVertex,
        fragmentShader: programs.postFragment,
      });
      this.post.add(new T.Mesh(new T.PlaneGeometry(2, 2), this.pass));
    }
    const diagram = this.pass.uniforms.diagram;
    const spot = (this.spot = { value: new T.Vector2() });

    const fragmentShader = rubyShader + programs.fragment;
    this.rubyMaterials = [];
    this.discMaterials = new Set();
    this.discOpacity = 1;
    for (const layer of layers) {
      const materials = new Map();
      const highlight = { value: 0 };
      const emission = { value: new T.Color(0) };
      const material = ({
        color,
        finish,
        through = finish === 5 ? rubies.pallet.through : null,
        centerX = 0,
        centerY = 0,
        stamp = null,
        head = 0,
        rimRadius = 0,
      }) => {
        const key = [color, finish, centerX, centerY, stamp?.uuid, head].join(
          ":",
        );
        if (!materials.has(key)) {
          const blend = through
            ? rubyBlend(through)
            : {
                side: finish === 12 ? T.FrontSide : T.DoubleSide,
                transparent: finish === 12,
                depthWrite: finish !== 12,
              };
          const mat = new T.ShaderMaterial({
            ...blend,
            uniforms: {
              base: { value: new T.Color(color).convertLinearToSRGB() },
              finish: { value: finish },
              turnCenter: { value: new T.Vector2(centerX, centerY) },
              crownPlane: { value: head },
              discFade: { value: 0 },
              opacity: { value: blend.opacity ?? 1 },

              rimRadius: { value: rimRadius },
              engraved: { value: !!stamp },
              engraving: { value: stamp },
              highlight,
              emission,
              diagram,
              spot,
              pigment: {
                value: new T.Color(
                  layer.color ?? 0xc6c8cc,
                ).convertLinearToSRGB(),
              },
            },
            vertexShader: programs.vertex,
            fragmentShader,
          });
          if (through) this.rubyMaterials.push(mat);
          materials.set(key, mat);
        }
        return materials.get(key);
      };
      const build = (spec) => {
        if (spec.cadStep != null) return this.cad.build(spec.cadStep, material);
        let obj;
        if (spec.children) {
          obj = new T.Group();
          for (const child of spec.children) obj.add(build(child));
        } else if (spec.text != null) {
          obj = lettering(spec);
          this.lettering.push(obj);
        } else obj = new T.Mesh(geometry(spec), material(spec));
        if (spec.position) obj.position.fromArray(spec.position);
        if (spec.scale) obj.scale.fromArray(spec.scale);
        if (spec.rotation) obj.rotation.fromArray(spec.rotation);
        if (spec.name) {
          obj.name = spec.name;
          this.named.set(obj.name, obj);
        }
        return obj;
      };
      const o = build(layer);
      if (this.cad && (layer.key === "5" || layer.key === "12")) {
        o.traverse((obj) => {
          if (
            !obj.isMesh ||
            (obj.userData.cadId === "day-disk-star" && !obj.userData.dayFace)
          )
            return;
          this.discMaterials.add(obj.material);
          obj.renderOrder = obj.userData.cadId ? 1 : 2;
        });
      }

      o.userData = {
        id: layer.id,
        key: layer.key,
        offset: layer.offset,
        highlight,
        emission,
      };
      this.root.add(o);
    }
    this.crowns = [];
    this.root.traverse((o) => o.name === "crown" && this.crowns.push(o));
  }
  set frame(f) {
    this.lastFrame = f;
    const { root } = this;
    if (!root) return;
    this.spot.value.fromArray(f.spot ?? [0, 0]);

    const opacity = f.discOpacity ?? 1;
    if (opacity !== this.discOpacity) {
      this.discOpacity = opacity;
      for (const mat of this.discMaterials) {
        mat.visible = opacity > 0;
        if (!mat.isShaderMaterial) {
          mat.opacity = opacity;
          continue;
        }
        mat.uniforms.discFade.value = 1 - opacity;
        const transparent = opacity < 1;
        if (mat.transparent !== transparent) {
          mat.transparent = transparent;
          mat.depthWrite = !transparent;
          mat.side = transparent ? T.FrontSide : T.DoubleSide;
          mat.needsUpdate = true;
        }
      }
    }
    if (this.tray) {
      for (const layer of root.children) {
        layer.position.setScalar(0);
        layer.rotation.set(0, 0, 0);
        layer.scale.setScalar(1);
      }
    }
    this.tray = f.tray;
    this.numbered = f.stack;
    if (f.stack) {
      orientStack(
        root,
        stackTilt(f.width, f.height),
        f.rotation[0],
        f.rotation[1],
      );
    } else root.rotation.set(...f.rotation, "YXZ");
    root.position.fromArray(f.position);
    root.scale.set(1, 1, 1);
    this.pass.uniforms.diagram.value = !!f.diagram;
    for (const mat of this.rubyMaterials)
      mat.blending = f.diagram ? T.NoBlending : T.CustomBlending;
    for (const item of this.lettering) item.visible = !f.diagram;
    const flash = this.layerFlash(f.selected);
    // Elm sets a new frame on every tick while it animates. Only redraw the
    // fading flash on ticks Elm leaves idle, so no tick renders twice.
    cancelAnimationFrame(this.glowPending);
    this.glowPending = 0;
    let glowing = false;
    for (const l of root.children) {
      const offset = f.layout ? f.layout[l.userData.key] : l.userData.offset;
      l.visible =
        offset != null &&
        !f.hidden.includes(l.userData.id) &&
        !f.hidden.includes(l.userData.key);
      l.position.z = (offset ?? 0) * f.spacing;
      l.userData.highlight.value =
        l.userData.key === "55" && f.crownFlash > 0
          ? 0.65 * f.crownFlash
          : l.userData.id === f.selected
            ? f.tint * flash
            : 0;
      glowing ||= flash > 0 && l.userData.id === f.selected;
    }
    if (glowing)
      this.glowPending = requestAnimationFrame(() => {
        this.glowPending = 0;
        if (this.lastFrame) this.frame = this.lastFrame;
      });
    for (const [key, visible] of Object.entries(f.pose.visibility ?? {})) {
      const o = this.named.get(key);
      if (o) o.visible = visible;
    }
    for (const [key, angle] of Object.entries(f.pose.angles ?? {})) {
      const o = this.named.get(key);
      if (o) o.rotation.z = angle;
    }
    this.cad?.pose(f.pose, f.releasePawls, f.stack ? f.spacing : 0);
    if (f.split) {
      this.renderComparison(f);
      return;
    }
    if (this.split) {
      this.split = false;
      this.target.setSize(
        this.renderer.domElement.width,
        this.renderer.domElement.height,
      );
    }
    this.fitKey = null;
    if (f.tray) {
      this.renderTray(f.tray);
      return;
    }
    this.project(f.width, f.height);
    this.renderScene();
  }
  renderTray(items) {
    if (!this.size) return;
    const { width, height } = this.size;
    const labels = this.parentElement.querySelector("#labels");
    const place = trayLayout(labels, items.length, width, height);
    const { root } = this;
    root.rotation.set(0, 0, 0);
    root.position.setScalar(0);
    root.updateMatrixWorld(true);
    const cells = new Map(
      items.map(({ key, dial, screw }, i) => [key, { i, dial, screw }]),
    );
    const box = new T.Box3(),
      center = new T.Vector3(),
      span = new T.Vector3();
    for (const layer of root.children) {
      const cell = cells.get(layer.userData.key);
      layer.visible = !!cell;
      if (!cell) continue;
      box.setFromObject(layer, true);
      box.getCenter(center);
      box.getSize(span);
      const size = Math.max(span.x, span.y, span.z);
      place(layer, cell.i, size, cell.dial, cell.screw);
      if (cell.dial && !cell.screw) layer.rotateZ(Math.PI);
      layer.position.sub(
        center.multiplyScalar(layer.scale.x).applyQuaternion(layer.quaternion),
      );
    }
    // Keep the largest tray cells inside the stage's depth range.
    const unit = Math.max(1, Math.max(width, height) / 120);
    root.scale.setScalar(1 / unit);
    this.project(width / unit, height / unit);
    this.renderScene();
  }
  fit(selected) {
    const { root } = this;
    if (this.fitKey !== selected.userData.key) {
      const pos = root.position.clone(),
        rotation = root.rotation.clone();
      root.position.set(0, 0, 0);
      root.rotation.set(0, 0, 0);
      root.updateMatrixWorld(true);
      const bounds = new T.Box3().setFromObject(selected, true);
      this.center = bounds.getCenter(new T.Vector3());
      const size = bounds.getSize(new T.Vector3());
      this.magnification = 16.5 / Math.max(0.05, size.x, size.y, size.z);
      this.fitKey = selected.userData.key;
      root.rotation.copy(rotation);
      root.position.copy(pos);
    }
    root.scale.multiplyScalar(this.magnification);
    root.position.sub(
      this.center
        .clone()
        .applyQuaternion(root.quaternion)
        .multiplyScalar(this.magnification),
    );
  }
  project(width, height) {
    const { camera } = this;
    camera.right = width / 2;
    camera.left = -camera.right;
    camera.top = height / 2;
    camera.bottom = -camera.top;
    camera.updateProjectionMatrix();
    this.pass.uniforms.scale.value.set(1 / width, 1 / height);
  }
  renderComparison(f) {
    const { root, renderer, size } = this;
    if (!size || size.width < 2 || size.height < 2) return;
    const selected = root.children.find((l) => l.userData.key === f.target);
    const [part, assembly] = comparisonViews(size.width, size.height);
    const ratio = renderer.getPixelRatio();
    this.split = true;
    this.target.setSize(
      Math.ceil(part.width * ratio),
      Math.ceil(part.height * ratio),
    );

    // Reuse the same posed meshes and depth pass for both halves.
    const draw = ({ x, y, width, height }) => {
      renderer.setViewport(x, y, width, height);
      renderer.setScissor(x, y, width, height);
      this.project(
        (f.width * width) / size.width,
        (f.height * height) / size.height,
      );
      this.renderScene();
    };
    renderer.setScissorTest(true);
    this.selection ??= selectionGlow(renderer);
    selected.userData.emission.value.setHex(selectionEmission);
    draw(assembly);
    this.selection.draw(this.scene, this.camera, [selected]);
    selected.userData.emission.value.setHex(0);
    const visible = root.children.filter((layer) => layer.visible);
    for (const layer of visible) layer.visible = layer === selected;
    this.fit(selected);
    draw(part);
    renderer.setScissorTest(false);
    renderer.setViewport(0, 0, size.width, size.height);
    for (const layer of visible) layer.visible = true;
  }
  renderScene(output = null) {
    this.renderer.setRenderTarget(this.target);
    this.renderer.render(this.scene, this.camera);
    this.renderer.setRenderTarget(output);
    this.renderer.render(this.post, this.ortho);
  }
  // Give small screens a usable grab target without stealing picks from neighboring parts.
  crownAt(e, rect) {
    const cap = this.named.get("crown-cap");
    if (!cap?.geometry || this.numbered) return;
    for (let p = cap; p; p = p.parent) if (!p.visible) return;
    if (!cap.geometry.boundingBox) cap.geometry.computeBoundingBox();
    const center = cap.geometry.boundingBox.getCenter(new T.Vector3());
    cap.localToWorld(center).project(this.camera);
    const dx = e.clientX - rect.left - ((1 + center.x) * rect.width) / 2;
    const dy = e.clientY - rect.top - ((1 - center.y) * rect.height) / 2;
    if (Math.hypot(dx, dy) <= 22) return cap;
  }
  hitTest(e, rect) {
    this.raycaster.setFromCamera(
      {
        x: ((e.clientX - rect.left) * 2) / rect.width - 1,
        y: 1 - ((e.clientY - rect.top) * 2) / rect.height,
      },
      this.camera,
    );
    return (
      this.raycaster
        .intersectObjects(
          this.root.children.filter((l) => l.visible),
          true,
        )
        .find(({ object }) => {
          for (let p = object; p; p = p.parent) if (!p.visible) return false;
          return true;
        })?.object ?? this.crownAt(e, rect)
    );
  }
  // Hovering only changes the cursor over the crown. Skip the full-scene
  // raycast unless the pointer is near the crown's projected bounds.
  nearCrown(e, rect) {
    const box = this.crownBox.makeEmpty();
    for (const crown of this.crowns) box.expandByObject(crown);
    if (box.isEmpty()) return false;
    let left = Infinity,
      right = -Infinity,
      top = Infinity,
      bottom = -Infinity;
    const corner = new T.Vector3();
    for (let i = 0; i < 8; i++) {
      corner
        .set(
          i & 1 ? box.max.x : box.min.x,
          i & 2 ? box.max.y : box.min.y,
          i & 4 ? box.max.z : box.min.z,
        )
        .project(this.camera);
      const x = rect.left + ((1 + corner.x) * rect.width) / 2;
      const y = rect.top + ((1 - corner.y) * rect.height) / 2;
      left = Math.min(left, x);
      right = Math.max(right, x);
      top = Math.min(top, y);
      bottom = Math.max(bottom, y);
    }
    return (
      e.clientX >= left - 22 &&
      e.clientX <= right + 22 &&
      e.clientY >= top - 22 &&
      e.clientY <= bottom + 22
    );
  }
  hover = (e) => {
    if (!this.root || this.split) return;
    if (e.buttons) {
      this.style.cursor = this.overCrown ? "grabbing" : "";
      return;
    }
    const rect = this.getBoundingClientRect();
    if (!rect.width || !rect.height) return;
    let isCrown = false;
    if (this.nearCrown(e, rect))
      for (let o = this.hitTest(e, rect); o && !o.userData.id; o = o.parent) {
        if (o.name === "crown") {
          isCrown = true;
          break;
        }
      }
    this.overCrown = isCrown;
    this.style.cursor = isCrown ? "grab" : "";
  };
  pick = (e) => {
    if (!this.root) return;
    this.setPointerCapture(e.pointerId);
    const rect = this.getBoundingClientRect();
    let o = this.split ? null : this.hitTest(e, rect);
    const names = [];
    while (o && !o.userData.id) {
      if (o.name) names.push(o.name);
      o = o.parent;
    }
    this.send("pick", {
      layer: (this.numbered ? o?.userData.key : o?.userData.id) || "",
      names,
      x: e.clientX,
      y: e.clientY,
      id: e.pointerId,
      button: e.button,
      shift: e.shiftKey,
      left: rect.left,
      top: rect.top,
    });
  };
}
