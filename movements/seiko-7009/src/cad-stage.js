import * as T from "three";
import { gestures, pickPart } from "../../../shared/renderer/gestures.js";
import { lightStudio } from "../../../shared/renderer/lighting.js";
import {
  cadAppearance,
  downloadStep,
  milledEdges,
} from "../../../shared/renderer/inspection.js";
import { rubyEmission, rubyIntensity } from "../../../shared/renderer/ruby.js";
import { bendClick, releaseKeeper } from "./service-motion";
import { ratchetCycle } from "../cad/ratchet.mjs";
import { nominalKey } from "../cad/bundle.mjs";
import { mountLoader } from "../../../shared/renderer/loader.js";
import { loadNominal, nominalReady } from "./cad-bundle";
import { returnRig } from "../cad/returns.mjs";
import {
  cadGeometry,
  deformPiece,
  deforms,
  poseJoint,
  metal,
  clickBlade,
} from "./cad-meshes";
import { flex } from "../../../shared/renderer/hairspring.js";
import { imprint } from "./marks";

const FOCUS_PRESETS = {
  full: { target: [0.0, 0.0, 1.9], distance: 46, theta: 0.72, phi: 0.92 },
  train: {
    target: [0.0, 0.0, 1.55],
    distance: 10.5,
    theta: Math.PI / 2,
    phi: 1.44,
  },
  barrel: {
    target: [-5.1, 4.9, 1.95],
    distance: 14.5,
    theta: Math.PI / 2,
    phi: 1.42,
  },
  plate: {
    target: [0.75, 0.45, 0.5],
    distance: 74,
    theta: -Math.PI / 3,
    phi: 0.08,
  },
  "dial-feet": {
    target: [-12.46, 3.19, 0.76],
    distance: 7.7,
    theta: Math.PI * 0.8,
    phi: 0.72,
  },
  shock: {
    target: [6.56, 3.18, 4.02],
    distance: 7.6,
    theta: -Math.PI / 3,
    phi: 0.22,
  },
  "shock-dial": {
    target: [6.56, 3.18, 0.32],
    distance: 7.6,
    theta: (2 * Math.PI) / 3,
    phi: Math.PI - 0.22,
  },
  click: {
    target: [-9.57, 2.92, 2.65],
    distance: 14.8,
    theta: -1.8,
    phi: 0.75,
  },
  lid: { target: [-5.24, 4.72, 1.55], distance: 31, theta: 0.6, phi: 0.48 },
  guard: {
    target: [0.65, 0.42, 0.17],
    distance: 44,
    theta: (33.5 * Math.PI) / 180,
    phi: 0.06,
  },
  keyless: {
    target: [-8.0, -4.5, 0.28],
    distance: 38,
    theta: -0.9,
    phi: 2.55,
  },
  balance: {
    target: [6.561, 3.179, 2.15],
    distance: 7.4,
    theta: Math.PI / 2,
    phi: 1.48,
  },
  fork: {
    target: [4.722, 0.575, 1.48],
    distance: 5.8,
    theta: Math.PI / 2,
    phi: 1.46,
  },
  escape: {
    target: [3.08, -1.751, 1.45],
    distance: 6.4,
    theta: Math.PI / 2,
    phi: 1.44,
  },
  screw: {
    target: [7.465, 0.7, 1.5],
    distance: 5.8,
    theta: Math.PI / 2,
    phi: 1.44,
  },
};

// Seiko 7009A disassembly Z-offsets (mm at 100% explode): dial side negative, train side positive
const EXPLODE_Z = {
  "dial-holding-ring": -14.5,
  "day-disk-star": -12.0,
  "day-snap": -13,
  "day-return-springs": -6.1,
  "driver-screw": -5.3,
  "day-jumper": -10.4,
  "date-dial-guard": -9.0,
  "guard-screws": -9.8,
  "date-dial": -7.6,
  "date-jumper": -6.6,
  "day-corrector": -5.6,
  "date-driving-wheel": -4.6,
  "intermediate-date": -3.8,
  "hour-wheel": -3.0,
  "minute-wheel": -2.4,
  "cannon-pinion": -1.8,
  "setting-lever-spring": -5.0,
  "setting-lever": -3.6,
  yoke: -2.6,
  "clutch-wheel": -1.6,
  "winding-stem": -1.6,
  "crown-cap": -1.6,
  "crown-gasket": -1.6,
  "eccentric-dial-pins": 0,
  "dial-feet": -16.2,
  "main-plate": 0.0,
  "upper-diashock-spring": 12.8,
  "lower-diashock-spring": -5.9,
  "center-wheel": 1.6,
  "barrel-complete": 2.4,
  "center-cock": 3.4,
  "center-screw": 4.2,
  "escape-wheel": 3.6,
  "third-wheel": 4.6,
  "fourth-wheel": 5.6,
  "pallet-fork": 4.4,
  "pallet-cock": 5.8,
  "pallet-screws": 7.0,
  "first-reduction-holder": 6.4,
  "train-bridge": 7.6,
  "train-screws": 9.0,
  "ratchet-wheel": 9.6,
  "click-assembly": 10.2,
  "ratchet-screw": 11.2,
  "balance-complete": 8.4,
  "balance-cock": 10.8,
  "balance-screw": 12.2,
  "stud-screw": 12.2,
  "first-reduction": 10.6,
  "magic-lever": 11.8,
  "second-reduction": 12.6,
  "second-reduction-screw": 13.8,
  "oscillating-weight": 15.8,
};

export class CadStage extends HTMLElement {
  constructor() {
    super();
    this.renderer = new T.WebGLRenderer({ alpha: true, antialias: true });
    this.renderer.localClippingEnabled = true;
    this.renderer.toneMapping = T.NeutralToneMapping;
    this.scene = new T.Scene();
    this.reflections = lightStudio(this.scene, this.renderer).reflections;
    this.camera = new T.PerspectiveCamera(34, 1, 0.05, 400);

    this.root = new T.Group();
    this.scene.add(this.root);

    this.interferenceGroup = new T.Group();
    this.scene.add(this.interferenceGroup);

    this.partMeshes = new Map();
    this.clipPlane = new T.Plane(new T.Vector3(0, 0, -1), 100);
    this.clippingEnabled = false;

    const guideGeo = new T.RingGeometry(15.2, 15.45, 64);
    const guideMat = new T.MeshBasicMaterial({
      color: 0xedbf72,
      side: T.DoubleSide,
      transparent: true,
      opacity: 0.25,
    });
    this.sectionGuide = new T.Mesh(guideGeo, guideMat);
    this.sectionGuide.visible = false;
    this.scene.add(this.sectionGuide);

    this.target = new T.Vector3();
    this.aim("full");
    this.lastFocus = "full";
    this.lastAssemblyKey = "";
    this.lastExportToken = 0;
    this.jobId = 0;
    this.exportId = 0;
    this.viewState = null;
  }

  aim(focus) {
    const preset = FOCUS_PRESETS[focus] ?? FOCUS_PRESETS.full;
    this.target.set(...preset.target);
    this.distance = preset.distance;
    this.theta = preset.theta;
    this.phi = preset.phi;
  }

  connectedCallback() {
    this.append(this.renderer.domElement);

    this.observer = new ResizeObserver(() => {
      const w = Math.max(1, this.clientWidth);
      const h = Math.max(1, this.clientHeight);
      this.renderer.setPixelRatio(Math.min(2, devicePixelRatio));
      this.renderer.setSize(w, h);
      this.camera.aspect = w / h;
      this.camera.updateProjectionMatrix();
      this.updateCamera();
    });
    this.observer.observe(this);

    gestures(this, {
      wheelRate: 0.0014,
      zoom: (factor, x = 0, y = 0) => {
        this.distance = T.MathUtils.clamp(this.distance / factor, 1.4, 85);
        if (x || y) this.pan(x, y);
        this.updateCamera();
      },
      crown: {
        grip: (e) => this.stemAxis(e),
        drag: ({ along, across }) => this.operate({ along, across: -across }),
        release: (tap) => this.operate({ tap }),
      },
      drag: (dx, dy, pan) => {
        if (pan) this.pan(dx, dy);
        else {
          this.theta -= dx * 0.008;
          this.phi = T.MathUtils.clamp(
            this.phi - dy * 0.008,
            0.06,
            Math.PI - 0.06,
          );
        }
        this.updateCamera();
      },
      tap: (e) =>
        this.dispatchEvent(
          new CustomEvent("cad-pick", { detail: this.pickAt(e) || "" }),
        ),
    });

    if (this.currentPayload)
      this.runVerify(this.lastAssemblyKey, this.currentPayload);
    this.updateCamera();
  }

  disconnectedCallback() {
    this.observer?.disconnect();
    this.loader?.remove();
    this.loader = null;
    this.jobId++;
    this.worker?.terminate();
    this.worker = null;
    this.clearMeshes();
    this.sectionGuide.geometry.dispose();
    this.sectionGuide.material.dispose();
    this.reflections.dispose();
    this.renderer.dispose();
  }

  clearMeshes() {
    for (const g of [this.root, this.interferenceGroup]) {
      g.traverse((o) => {
        o.geometry?.dispose();
        o.material?.dispose();
      });
      g.clear();
    }
    this.partMeshes.clear();
  }

  set assembly(value) {
    if (!value) return;
    const key = value.key || JSON.stringify(value.payload);
    if (key === this.lastAssemblyKey) return;
    this.lastAssemblyKey = key;
    this.currentPayload = value.payload;
    this.returns = returnRig(value.payload.parts);
    this.cycle = ratchetCycle(
      value.payload.parts.find((p) => p.id === "click-assembly"),
      value.payload.parts.find((p) => p.id === "ratchet-wheel"),
    );
    if (this.isConnected) this.runVerify(key, value.payload);
  }

  // Nominal inspection uses the verified bundle without starting Open CASCADE.
  submit(job) {
    if (!this.worker) {
      this.worker = new Worker(new URL("./cad-worker.js", import.meta.url), {
        type: "module",
      });
      this.worker.onmessage = this.onWorkerMessage;
    }
    this.worker.postMessage(job);
  }

  async runVerify(key, payload) {
    const id = ++this.jobId;
    this.loader?.remove();
    this.loader = null;
    if (key === nominalKey) {
      const loader = nominalReady(payload) ? null : mountLoader(this);
      this.loader = loader;
      try {
        const baked = await loadNominal(payload, (part) =>
          loader?.update(part),
        );
        if (id !== this.jobId) return;
        this.rebuildMeshes(baked.meshes, []);
        this.dispatchEvent(
          baked.report
            ? new CustomEvent("cad-report", { detail: baked.report })
            : new CustomEvent("cad-preview"),
        );
        this.applyView();
      } catch (error) {
        if (id === this.jobId) {
          this.clearMeshes();
          this.renderNow();
          this.dispatchEvent(
            new CustomEvent("cad-error", {
              detail: error.message + ". Run npm run elm and reload.",
            }),
          );
        }
      } finally {
        loader?.remove();
        if (this.loader === loader) this.loader = null;
      }
      return;
    }
    this.submit({ type: "verify", id, key, assembly: payload });
  }

  set exportToken(token) {
    if (!token || token === this.lastExportToken) return;
    this.lastExportToken = token;
    if (this.isConnected) {
      this.submit({
        type: "export-step",
        id: ++this.exportId,
        key: this.lastAssemblyKey,
        assembly: this.currentPayload,
        drive: this.viewState?.drive,
      });
    }
  }

  set view(v) {
    if (!v) return;
    this.viewState = v;
    if (v.focus && v.focus !== this.lastFocus) {
      this.lastFocus = v.focus;
      this.aim(v.focus);
      this.updateCamera(false);
    }
    if (v.cameraCommand && v.cameraCommand !== this.lastCamCmd) {
      this.lastCamCmd = v.cameraCommand;
      const cmd = v.cameraCommand.split(":")[0];
      if (cmd === "in") this.distance = Math.max(1.8, this.distance * 0.78);
      else if (cmd === "out")
        this.distance = Math.min(80, this.distance * 1.28);
      else if (cmd === "reset") this.aim(v.focus);
      this.updateCamera(false);
    }
    this.applyView();
  }

  // Verification and export are numbered separately, so a late reply for
  // either never lands on a newer request.
  onWorkerMessage = (event) => {
    const msg = event.data;
    const current =
      msg.job === "export" ? msg.id === this.exportId : msg.id === this.jobId;
    if (!current) return;
    if (msg.type === "verified") {
      this.rebuildMeshes(msg.meshes, msg.interferenceMeshes);
      this.dispatchEvent(new CustomEvent("cad-report", { detail: msg.report }));
      this.applyView();
    } else if (msg.type === "step") {
      downloadStep(msg.step, "seiko-7009a-caliber.step");
    } else if (msg.type === "error") {
      this.dispatchEvent(
        new CustomEvent(
          msg.job === "export" ? "cad-export-error" : "cad-error",
          { detail: msg.message },
        ),
      );
    }
  };

  makeMaterial(id, piece) {
    const { color, finish, through } = metal(id, piece);
    const rubber = id === "crown-gasket";
    const isRuby = !!through;
    const isBlued = piece.color === 0x3d5e96;
    const isGold = finish === 20 || finish === 21 || color === 0xf2b853;
    const mat = new T.MeshStandardMaterial({
      color,
      metalness: rubber
        ? 0
        : isRuby
          ? 0.12
          : isGold
            ? 0.85
            : id === "main-plate"
              ? 0.85
              : 0.9,
      roughness: rubber ? 0.86 : isRuby ? 0.14 : isBlued ? 0.2 : 0.3,
      emissive: isRuby ? rubyEmission : 0x000000,
      emissiveIntensity: isRuby ? rubyIntensity : 0,
      side: isRuby ? T.FrontSide : T.DoubleSide,
      clippingPlanes: [],
      dithering: true,
    });
    if (finish === 17 || finish === 18) {
      mat.roughness = 0.18;
      mat.metalness = 0.9;
    }
    const cover = finish === 12;
    if (cover) {
      mat.transparent = true;
      mat.depthWrite = false;
      mat.side = T.FrontSide;
      mat.opacity = 0.26;
      mat.metalness = 0.2;
    }
    mat.userData = { isRuby, cover };
    return mat;
  }

  rebuildMeshes(meshes, interferenceMeshes) {
    this.clearMeshes();
    for (const [id, data] of Object.entries(meshes)) {
      const pivot = new T.Group();
      pivot.position.set(data.pivotX, data.pivotY, 0);
      const mats = [];
      for (const sm of data.submeshes ?? [data]) {
        const geo = cadGeometry(sm, deforms(id, sm.role));
        const mat = this.makeMaterial(id, sm);
        const stamp = imprint(id, geo, this.currentPayload);
        if (stamp) {
          mat.map = stamp;
          mat.bumpMap = stamp;
          mat.bumpScale = 0.022;
        }
        mats.push(mat);
        const milled =
          !sm.role?.startsWith("regulator-") &&
          [
            "main-plate",
            "balance-cock",
            "train-bridge",
            "center-cock",
            "pallet-cock",
          ].includes(id) &&
          [0xa7acb5, 0x99a1ae, 0xa1a8b4, 0x9aa3b0, 0x8f96a2].includes(sm.color);
        if (milled) {
          mat.metalness = 0.82;
          mat.roughness = 0.33;
          mat.color.setHex(0xe6e8ea);
          mat.vertexColors = true;
        }
        const mesh = new T.Mesh(geo, mat);
        mesh.position.set(-data.pivotX, -data.pivotY, 0);
        mesh.userData = { id, cadId: id, role: sm.role };
        if (sm.role?.startsWith("dial-cam-")) {
          const [x, y] = this.currentPayload.parts
            .find((part) => part.id === id)
            .datums.find(
              (d) => d.name === sm.role.replace("dial-cam", "mount"),
            ).origin;
          mesh.userData.pin = new T.Vector3(x, y, 0);
        }
        if (milled) {
          if (id === "main-plate") milledEdges(mesh, 0.1, 1);
          else milledEdges(mesh);
        }
        pivot.add(mesh);
      }

      this.root.add(pivot);
      this.partMeshes.set(id, { pivot, mats, origin: pivot.position.clone() });
    }

    for (const im of interferenceMeshes) {
      const geo = new T.BufferGeometry();
      geo.setAttribute("position", new T.BufferAttribute(im.positions, 3));
      geo.setIndex(new T.BufferAttribute(im.indices, 1));
      geo.computeVertexNormals();
      const mat = new T.MeshStandardMaterial({
        color: 0xff2b4a,
        emissive: 0xcc1130,
        emissiveIntensity: 0.75,
        roughness: 0.25,
        metalness: 0.1,
        side: T.DoubleSide,
        depthTest: false,
        transparent: true,
        opacity: 0.85,
      });
      const mesh = new T.Mesh(geo, mat);
      mesh.renderOrder = 20;
      mesh.userData = { partA: im.partA, partB: im.partB };
      this.interferenceGroup.add(mesh);
    }
  }

  applyView() {
    const v = this.viewState;
    if (!v) return;

    // Cross-section clipping plane in real mm
    const axis = v.sectionAxis || "off";
    const pos = v.sectionPosMm ?? 0;
    this.clippingEnabled = axis !== "off";
    if (axis === "x") {
      this.clipPlane.set(new T.Vector3(-1, 0, 0), pos);
      this.sectionGuide.position.set(pos, 1.0, 2.0);
      this.sectionGuide.rotation.set(0, Math.PI / 2, 0);
    } else if (axis === "y") {
      this.clipPlane.set(new T.Vector3(0, -1, 0), pos);
      this.sectionGuide.position.set(5.0, pos, 2.0);
      this.sectionGuide.rotation.set(Math.PI / 2, 0, 0);
    } else if (axis === "z") {
      this.clipPlane.set(new T.Vector3(0, 0, -1), pos);
      this.sectionGuide.position.set(5.0, 1.0, pos);
      this.sectionGuide.rotation.set(0, 0, 0);
    }
    this.sectionGuide.visible = this.clippingEnabled;

    const planes = this.clippingEnabled ? [this.clipPlane] : [];
    const isolated = v.isolated ? new Set(v.isolated.split(",")) : null;
    const selected = v.selected || "";
    const transparent = Boolean(v.transparent);
    const progress = Number(v.explode || 0);
    const keeper =
      v.focus === "shock"
        ? "upper-diashock-spring"
        : v.focus === "shock-dial"
          ? "lower-diashock-spring"
          : "";
    const click = v.focus === "click";
    const explode = keeper || click || v.focus === "dial-feet" ? 0 : progress;
    const wind = this.cycle?.at(click ? progress : 0);

    for (const [id, entry] of this.partMeshes.entries()) {
      entry.pivot.visible = !isolated || isolated.has(id);
      const joint = v.drive?.motions[id];
      entry.pivot.position.copy(entry.origin);
      entry.pivot.position.z = (EXPLODE_Z[id] || 0) * explode;
      if (id === "dial-feet") entry.pivot.position.z -= v.dialMount.travel;
      const isSelected = id === selected;
      for (const mesh of entry.pivot.children) {
        deformPiece(
          mesh,
          entry.origin,
          v.drive?.motions,
          this.returns,
          v.springPack,
        );
        if (id === "date-driving-wheel" && mesh.userData.role) {
          const delta = v.drive?.motions[mesh.userData.role]?.radians;
          mesh.rotation.z = delta == null ? 0 : delta - joint.radians;
          mesh.position
            .copy(entry.origin)
            .negate()
            .applyQuaternion(mesh.quaternion);
        }
        const pin = mesh.userData.pin;
        if (pin) {
          mesh.rotation.z = v.dialMount.turn;
          mesh.position
            .copy(pin)
            .applyQuaternion(mesh.quaternion)
            .negate()
            .add(pin);
        }
        const edges = mesh.userData.edges;
        if (edges) {
          edges.visible = !transparent || isSelected;
          edges.material.clippingPlanes = planes;
        }
      }
      for (const mat of entry.mats) {
        mat.clippingPlanes = planes;
        cadAppearance(
          mat,
          transparent && !isSelected,
          isSelected,
          id === "crown-cap" ? v.crownFlash : 0,
        );
      }

      // Apply exact dynamic pose rotation around part arbor
      if (id === "yoke" || id === "date-jumper") entry.pivot.rotation.z = 0;
      else if (joint) {
        poseJoint(
          entry.pivot,
          entry.origin,
          joint,
          (EXPLODE_Z[id] || 0) * explode,
        );
      } else if (v.pose) {
        if (id === "escape-wheel") entry.pivot.rotation.z = v.pose.escapeRad;
        else if (id === "pallet-fork") entry.pivot.rotation.z = v.pose.forkRad;
        else if (id === "balance-complete")
          entry.pivot.rotation.z = v.pose.balanceRad;
        else entry.pivot.rotation.z = 0;
        if (id === "balance-complete") {
          for (const m of entry.pivot.children) {
            if (!["hairspring", "stud"].includes(m.userData.role)) continue;
            m.quaternion.copy(entry.pivot.quaternion).invert();
            m.position
              .copy(entry.origin)
              .negate()
              .applyQuaternion(m.quaternion);
            if (m.userData.role === "hairspring")
              flex(
                m,
                entry.origin,
                v.pose.balanceRad,
                this.currentPayload.hairspring,
              );
          }
        }
      }
    }

    for (const id of ["upper-diashock-spring", "lower-diashock-spring"]) {
      const entry = this.partMeshes.get(id);
      if (!entry) continue;
      const direction = id.startsWith("upper") ? 1 : -1;
      const amount = keeper === id ? progress : 0;
      releaseKeeper(entry.pivot, amount, entry.origin, Math.PI / 6, direction);
      entry.pivot.position.z += direction * Math.max(0, amount - 0.6) * 2;
    }
    const blade = this.partMeshes.get("click-assembly");
    if (blade) {
      const { angle, length } = clickBlade(
        this.currentPayload.parts,
        blade.origin,
      );
      bendClick(
        blade.pivot.children[0],
        wind.lift,
        blade.origin,
        angle,
        length,
      );
      if (click)
        for (const name of ["ratchet-wheel", "ratchet-screw"])
          this.partMeshes.get(name).pivot.rotation.z = wind.wheel;
    }
    this.renderNow();
  }

  // The presets frame a landscape stage; back off to fit a narrow one.
  get range() {
    return this.distance * Math.max(1, 1.15 / this.camera.aspect);
  }

  updateCamera(draw = true) {
    const sinPhi = Math.sin(this.phi);
    const range = this.range;
    this.camera.position.set(
      this.target.x + range * sinPhi * Math.cos(this.theta),
      this.target.y + range * sinPhi * Math.sin(this.theta),
      this.target.z + range * Math.cos(this.phi),
    );
    this.camera.up.set(0, 0, 1);
    this.camera.lookAt(this.target);
    if (draw) this.renderNow();
  }

  renderNow() {
    if (!this.clientWidth || !this.clientHeight) return;
    this.renderer.render(this.scene, this.camera);
  }

  pickAt(e) {
    return pickPart(
      e,
      this,
      this.camera,
      [...this.partMeshes.values()].map((entry) => entry.pivot),
      this.renderer.clippingPlanes,
    )?.id;
  }

  operate(detail) {
    this.dispatchEvent(new CustomEvent("cad-crown", { detail }));
  }

  pan(dx, dy) {
    const right = new T.Vector3();
    const up = new T.Vector3();
    this.camera.matrixWorld.extractBasis(right, up, new T.Vector3());
    const scale = this.range * 0.0013;
    this.target.addScaledVector(right, -dx * scale);
    this.target.addScaledVector(up, dy * scale);
  }

  stemAxis(e) {
    const joint = this.viewState?.drive?.motions["winding-stem"];
    if (
      !joint ||
      !["winding-stem", "crown-cap", "crown-gasket"].includes(this.pickAt(e))
    )
      return null;
    const p = this.partMeshes.get("winding-stem").pivot.position;
    const vec = p
      .clone()
      .add(new T.Vector3(...joint.axis))
      .project(this.camera)
      .sub(p.clone().project(this.camera));
    return new T.Vector2(
      vec.x * this.clientWidth,
      -vec.y * this.clientHeight,
    ).normalize();
  }
}
