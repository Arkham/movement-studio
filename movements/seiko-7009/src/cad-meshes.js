import * as T from "three";
import { rubies } from "../../../shared/renderer/ruby.js";
import { steel } from "../../../shared/renderer/steel.js";
import { sampledRibbon as packRibbon } from "../../../shared/renderer/mainspring.js";
import { imprint } from "./marks.js";
import {
  bendReturn,
  dateJumperPoint,
  returnRig,
  weekdayPoint,
} from "../cad/returns.mjs";
import { bendClick, deform } from "./service-motion.js";
import {
  pawlGeometry,
  pawlPose,
  flexPawl,
  releasePawl,
} from "../cad/pawls.mjs";
import { ratchetCycle } from "../cad/ratchet.mjs";
import { flex } from "../../../shared/renderer/hairspring.js";
import { smoothNormals } from "../../../shared/renderer/normals.js";

const deformingParts = new Set([
  "yoke",
  "pallet-screws",
  "date-jumper",
  "click-assembly",
  "upper-diashock-spring",
  "lower-diashock-spring",
]);
const deformingRoles = new Set([
  "weekday-leaf",
  "weekday-tip",
  "spring-a",
  "spring-b",
  "pawl-leaf",
  "hairspring",
  "mainspring",
]);

// Pieces bent in place need private buffers; the rest share the bundle's.
export const deforms = (id, role) =>
  deformingParts.has(id) || deformingRoles.has(role);

export function cadGeometry(piece, movable = false) {
  piece.normals ??= smoothNormals(piece.positions, piece.indices);
  const geo = new T.BufferGeometry();
  const own = (array) => (movable ? array.slice() : array);
  geo.setAttribute("position", new T.BufferAttribute(own(piece.positions), 3));
  geo.setAttribute("normal", new T.BufferAttribute(own(piece.normals), 3));
  geo.setIndex(new T.BufferAttribute(piece.indices, 1));
  return geo;
}

// All motions use the same unscaled millimetre coordinates as Open CASCADE.
const axis = new T.Vector3();
const lever = new T.Vector3();
export function poseJoint(pivot, origin, joint, explode = 0) {
  pivot.position.copy(origin);
  pivot.position.z += explode;
  const q = pivot.quaternion.setFromAxisAngle(
    axis.fromArray(joint.axis),
    joint.radians,
  );
  pivot.position.z += joint.axisZ;
  pivot.position
    .add(lever.set(0, 0, -joint.axisZ).applyQuaternion(q))
    .add(axis.fromArray(joint.translation));
}

export function metal(id, piece) {
  const { color, role, step } = piece;
  if (role === "cover") return { color: steel.turned, finish: 12 };
  if (color === 0xf25e9b) return { ...rubies.cap, finish: 11 };
  if (color === 0xe84b8a) {
    const impulse = id === "pallet-fork" || role === "roller";
    return { ...(impulse ? rubies.pallet : rubies.bearing), finish: 11 };
  }
  if (id === "pallet-fork") {
    if (role === "pivot") return { color: steel.turned, finish: 15 };
    if (!role) return { color: steel.polished, finish: 34 };
  }
  if (id === "first-reduction" && color === 0xbe9b69)
    return { color: steel.sunburst, finish: 24 };
  if (role === "bridge-guide" || role === "pawl-eye")
    return { color: steel.polished, finish: 14 };
  if (
    ["cannon-pinion", "minute-wheel", "hour-wheel", "clutch-wheel"].includes(
      id,
    ) ||
    (id === "date-driving-wheel" && role !== "date-pin") ||
    (id === "escape-wheel" && role !== "pivot")
  )
    return { color: steel.wheel, finish: 14 };
  if (
    id === "date-jumper" ||
    id === "yoke" ||
    (id === "setting-lever-spring" && step === 51)
  )
    return { color: steel.polished, finish: 34 };
  if (id === "day-corrector") return { color: steel.turned, finish: 33 };
  if (id === "second-reduction") return { color: steel.sunburst, finish: 31 };
  if (id === "ratchet-wheel") return { color: steel.sunburst, finish: 25 };
  if (id === "oscillating-weight" && color === 0x333843)
    return { color: 0x30343a, finish: role === "bearing-cage" ? 22 : 29 };
  if (id === "oscillating-weight" && !role && color === 0xb4bac4)
    return { color: steel.bridge, finish: 26 };
  if (role === "pawl-leaf") return { color: steel.polished, finish: 15 };
  if (id === "eccentric-dial-pins") return { color: steel.turned, finish: 14 };
  if (id === "main-plate" && !role) return { color: steel.plate, finish: 35 };
  if (id === "crown-gasket") return { color, finish: 9 };
  if (role === "star-collar") return { color: 0x868578, finish: 14 };
  if (id === "day-snap") return { color: 0x696961, finish: 15 };
  if (id === "day-disk-star" && color === 0xa3a19d)
    return { color: 0x797970, finish: 15 };
  if (id === "day-disk-star" || id === "date-dial")
    return { color: 0xf4f0e1, finish: 9 };
  if (role === "stud" || color === 0xb0afa7)
    return { color: steel.turned, finish: 14 };
  if (role === "regulator-face") return { color: 0x242728, finish: 22 };
  if (role === "regulator-edge") return { color: steel.polished, finish: 18 };
  if (role === "drum-wall") return { color: steel.turned, finish: 23 };
  if (role === "curb-pins") return { color: 0xf0d17e, finish: 14 };
  if (role === "hairspring") return { color: steel.turned, finish: 19 };
  if (role === "arbor") return { color: steel.turned, finish: 32 };
  if (role === "mainspring") return { color: 0x8294a6, finish: 19 };
  if (role === "rim") return { color: 0xd7aa50, finish: 21 };
  if (role === "collet") return { color: 0xf0b551, finish: 20 };
  if (
    ["staff", "pivot", "banking"].includes(role) ||
    [0xd8dde6, 0xe4e8f0].includes(color)
  )
    return { color: 0xeff1f2, finish: 18 };
  if (role === "bearing-head") return { color: steel.screw, finish: 27 };
  if (id === "ratchet-screw") return { color: steel.screw, finish: 28 };
  if ([6, 8, 10, 18, 20, 26, 28, 30, 32, 37, 47, 50].includes(step))
    return { color: steel.screw, finish: 17 };
  if (role === "weight") return { color: steel.bridge, finish: 16 };
  if (
    id.endsWith("diashock-spring") ||
    color === 0xdfb054 ||
    [0x6f665b, 0xc5a87d, 0xb59b71, 0xbe9b69, 0xe4b254].includes(color)
  )
    return { color: 0xf2b853, finish: 14 };
  if (color === 0xcbc6b8 || role === "bearing-core")
    return { color: steel.turned, finish: 14 };
  if (
    id.endsWith("-cock") ||
    id === "train-bridge" ||
    id === "oscillating-weight"
  )
    return { color: steel.bridge, finish: 13 };
  if (id.includes("lever") || id.includes("stem"))
    return { color: steel.polished, finish: 15 };
  if (role === "date-pin" || id === "date-dial-guard")
    return { color, finish: 14 };
  return { color: steel.turned, finish: 14 };
}

function seatPawls(mesh, geometry, lever, wheel, release) {
  const key = [
    lever.radians,
    ...lever.translation,
    wheel?.radians,
    release,
  ].join();
  if (mesh.userData.phase === key) return;
  const pose = release ?? pawlPose(geometry, lever, wheel);
  const move = release ? releasePawl : flexPawl;
  deform(mesh, key, (x, y, z) => [...move(geometry, pose, x, y), z]);
}

function benchLayer(id, role) {
  if (id === "balance-complete") {
    if (role === "rim") return "rim";
    if (role === "roller" || role === "staff") return "roller";
    return "spring";
  }
  if (role === "curb-pins") return "spring";
  if (role === "banking" || id === "pallet-fork") return "fork";
  if (id === "escape-wheel") return "escape";
}

function liftJumper(mesh, motions) {
  const shift = motions?.["weekday-tip"]?.translation ?? [0, 0];
  deform(mesh, shift[0], (x, y, z) => [...weekdayPoint(x, y, shift), z], 0);
}

function bendDateJumper(mesh, origin, motions) {
  const angle = motions?.["date-jumper"]?.radians ?? 0;
  const bend = (x, y, z) => [
    ...dateJumperPoint(origin.x, origin.y, angle, x, y),
    z,
  ];
  deform(mesh, angle, bend, 0);
}

function flexReturn(mesh, rig, motions) {
  const role = mesh.userData.cadId === "yoke" ? "yoke" : mesh.userData.role;
  const angle = motions?.[role]?.radians ?? 0;
  const bend = (x, y, z) => [...bendReturn(rig, role, angle, x, y), z];
  deform(mesh, angle, bend, 0);
}

// Bend the sprung pieces in place. Returns false for rigid pieces.
export function deformPiece(mesh, origin, motions, rig, springPack) {
  const { cadId: id, role } = mesh.userData;
  if (id === "yoke" || role === "spring-a" || role === "spring-b")
    flexReturn(mesh, rig, motions);
  else if (role === "weekday-leaf" || role === "weekday-tip")
    liftJumper(mesh, motions);
  else if (id === "date-jumper") bendDateJumper(mesh, origin, motions);
  else if (role === "mainspring") packRibbon(mesh, origin, springPack);
  else return false;
  return true;
}

// The click blade runs from its pivot to the tip that rides the ratchet.
export function clickBlade(parts, origin) {
  const [x, y] = parts
    .find((p) => p.id === "click-assembly")
    .datums.find((d) => d.name === "click-tip").position;
  return {
    angle: Math.atan2(y - origin.y, x - origin.x),
    length: Math.hypot(x - origin.x, y - origin.y),
  };
}

// The isolated CAD study includes recoil. With the pinion engaged, use
// wheel travel directly and repeat the forward stroke after the first snap.
export function windingLift({ samples, drop, pitch }, radians) {
  const travel = -radians / pitch;
  const phase = travel - Math.max(0, Math.floor(travel - drop) + 1);
  const k = Math.max(0, phase / samples[1].travel);
  const i = Math.floor(k);
  return samples[i].bend + (k - i) * (samples[i + 1].bend - samples[i].bend);
}

const barrelLift = { mainspring: 3.3, arbor: 5.9, cover: 8.5 };

export class CadMeshes {
  constructor(world, bundle, named) {
    this.world = world;
    this.returns = returnRig(world.cad.parts);
    this.named = named;
    this.entries = [];
    this.cycle = ratchetCycle(
      world.cad.parts.find((p) => p.id === "click-assembly"),
      world.cad.parts.find((p) => p.id === "ratchet-wheel"),
    );
    this.pawls = pawlGeometry(
      world.cad.parts.find((p) => p.id === "magic-lever"),
      world.cad.parts.find((p) => p.id === "second-reduction"),
    );
    this.pieces = new Map();
    for (const [id, part] of Object.entries(bundle.meshes)) {
      for (const piece of part.submeshes ?? [part]) {
        const key = world.bench ? benchLayer(id, piece.role) : piece.step;
        if (key == null || (world.barrelOnly && key !== 44)) continue;
        if (!this.pieces.has(key)) this.pieces.set(key, []);
        this.pieces.get(key).push({ id, part, piece });
      }
    }
  }

  build(key, material) {
    const group = new T.Group();
    const set = this.pieces.get(key);
    if (!set) throw new Error(`Missing or duplicate CAD layer ${key}`);
    this.pieces.delete(key);
    const { bench, barrelOnly } = this.world;
    if (bench) {
      group.scale.setScalar(1 / bench.mmPerUnit);
      group.rotation.z = bench.angle;
      group.position.fromArray(bench.origin);
    } else {
      group.scale.setScalar(1 / 1.37);
      group.position.z = -1.48;
      if (barrelOnly)
        group.position.set(
          -set[0].part.pivotX / 1.37,
          -set[0].part.pivotY / 1.37,
          -0.96 / 1.37,
        );
    }
    for (const { id, part, piece } of set) {
      const { role } = piece;
      const geo = cadGeometry(piece, deforms(id, role));
      const finish = metal(id, piece);
      let head = 0;
      if ([17, 27, 28, 34].includes(finish.finish)) {
        geo.computeBoundingBox();
        head =
          piece.step < 25 || piece.step === 50
            ? -geo.boundingBox.min.z
            : geo.boundingBox.max.z;
      }
      if (finish.finish === 31) {
        head =
          this.world.cad.parts
            .find((p) => p.id === id)
            .datums.find((d) => d.name === "tooth-land")?.z ?? 0;
      }
      let rimRadius = 0;
      if (role === "rim") {
        const p = geo.attributes.position;
        for (let i = 0; i < p.count; i++)
          rimRadius = Math.max(
            rimRadius,
            Math.hypot(p.getX(i) - part.pivotX, p.getY(i) - part.pivotY),
          );
      }
      const mesh = new T.Mesh(
        geo,
        material({
          ...finish,
          head,
          rimRadius,
          stamp: imprint(id, geo, this.world.cad),
          centerX: part.pivotX,
          centerY: part.pivotY,
        }),
      );
      mesh.userData.cadId = id;
      mesh.userData.role = role;
      mesh.userData.dayFace =
        id === "day-disk-star" && piece.color !== 0xa3a19d;
      const origin = new T.Vector3(part.pivotX, part.pivotY, 0);
      const pivot = new T.Group();
      pivot.position.copy(origin);
      mesh.position.copy(origin).negate();
      pivot.add(mesh);
      group.add(pivot);
      if (["winding-stem", "crown-cap", "crown-gasket"].includes(id))
        pivot.name = "crown";
      if (id === "crown-cap" && piece.positions.length > 0)
        this.named.set("crown-cap", mesh);
      if (id === "oscillating-weight") pivot.name = "weight";
      if (id === "click-assembly")
        this.blade = {
          mesh,
          origin,
          ...clickBlade(this.world.cad.parts, origin),
        };
      this.entries.push({ id, role, mesh, origin, pivot });
    }
    return group;
  }

  pose(frame, release, spread = 0) {
    const { motions } = frame.cad;
    const ratchetMotion = motions["ratchet-wheel"];
    for (const { id, role, mesh, origin, pivot } of this.entries) {
      if (id === "dial-feet") pivot.visible = frame.visibility?.dial !== false;
      if (mesh.userData.dayFace)
        pivot.visible = frame.visibility?.day !== false;
      if (role === "stud" || role === "bearing-core" || role === "bearing-head")
        continue;
      if (role === "hairspring") {
        flex(mesh, origin, motions[id].radians, this.world.cad.hairspring);
        continue;
      }
      const bent = deformPiece(
        mesh,
        origin,
        motions,
        this.returns,
        frame.springPack,
      );
      if (bent && role !== "mainspring") continue;
      if (role === "pawl-leaf" && motions[id])
        seatPawls(
          mesh,
          this.pawls,
          motions[id],
          motions["second-reduction"],
          release,
        );
      // The inner eye follows the arbor even when the outer bridle slips.
      const joint =
        role === "mainspring" ? ratchetMotion : (motions[role] ?? motions[id]);
      if (!joint) continue;
      poseJoint(pivot, origin, joint);
      if (spread && id === "barrel-complete") {
        // Clear the train before opening the drum along its axis.
        pivot.position.addScaledVector(origin, 0.6 * spread);
        pivot.position.z += (3.75 + (barrelLift[role] ?? 0)) * spread;
      }
    }
    if (this.blade) {
      const { mesh, origin, angle, length } = this.blade;
      const lift = windingLift(this.cycle, ratchetMotion?.radians ?? 0);
      bendClick(mesh, lift, origin, angle, length);
    }
  }
}
