import { canonicalJson } from "../../../shared/cad/canonical.mjs";
import { packMeshes, unpackMeshes } from "../../../shared/cad/mesh-pack.mjs";
import { requiredPoses } from "./kernel.mjs";

export const nominalKey = "0|0|0|0";

const hex = (buffer) =>
  Array.from(new Uint8Array(buffer), (x) =>
    x.toString(16).padStart(2, "0"),
  ).join("");

export async function digest(value) {
  const bytes =
    typeof value === "string" ? new TextEncoder().encode(value) : value;
  return hex(await crypto.subtle.digest("SHA-256", bytes));
}

// Normalize sub-nanometre trig noise between the Node and browser engines.
export function assemblyDigest(assembly) {
  return digest(canonicalJson(assembly));
}

// The digest covers the mesh layout, the report and the decoded mesh data.
export function contentText(bundle, dataDigest) {
  return (
    JSON.stringify([
      bundle.meshes,
      bundle.report ?? null,
      bundle.interferenceMeshes ?? [],
    ]) + dataDigest
  );
}

function* pieces(meshes, interferenceMeshes) {
  for (const mesh of Object.values(meshes)) yield* mesh.submeshes ?? [mesh];
  yield* interferenceMeshes;
}

const layout = ({ positions, indices, ...rest }) => ({
  ...rest,
  vertexCount: positions.length / 3,
  indexCount: indices.length,
});

function descriptors(list) {
  let offset = 0;
  return list.map((p) => {
    const positions = p.positions?.length ?? 3 * p.vertexCount;
    const indices = p.indices?.length ?? p.indexCount;
    const entry = { offset, positions, indices };
    offset += 4 * (positions + indices);
    return entry;
  });
}

export function encodeMeshes(meshes, interferenceMeshes) {
  const all = [...pieces(meshes, interferenceMeshes)];
  const plan = descriptors(all);
  const last = plan.at(-1);
  const raw = new ArrayBuffer(
    last ? last.offset + 4 * (last.positions + last.indices) : 0,
  );
  for (let i = 0; i < all.length; i++) {
    const { offset, positions, indices } = plan[i];
    new Float32Array(raw, offset, positions).set(all[i].positions);
    new Uint32Array(raw, offset + 4 * positions, indices).set(all[i].indices);
  }
  return {
    meshes: Object.fromEntries(
      Object.entries(meshes).map(([id, mesh]) => [
        id,
        mesh.submeshes
          ? { ...mesh, submeshes: mesh.submeshes.map(layout) }
          : layout(mesh),
      ]),
    ),
    interferenceMeshes: interferenceMeshes.map(layout),
    data: packMeshes(raw, plan),
  };
}

function decodeMeshes(bundle, bytes) {
  const meshes = Object.fromEntries(
    Object.entries(bundle.meshes).map(([id, mesh]) => [
      id,
      mesh.submeshes
        ? { ...mesh, submeshes: mesh.submeshes.map((p) => ({ ...p })) }
        : { ...mesh },
    ]),
  );
  const interferenceMeshes = (bundle.interferenceMeshes ?? []).map((p) => ({
    ...p,
  }));
  const all = [...pieces(meshes, interferenceMeshes)];
  const plan = descriptors(all);
  const raw = unpackMeshes(bytes, plan);
  for (let i = 0; i < all.length; i++) {
    const { offset, positions, indices } = plan[i];
    all[i].positions = new Float32Array(raw, offset, positions);
    all[i].indices = new Uint32Array(raw, offset + 4 * positions, indices);
    delete all[i].vertexCount;
    delete all[i].indexCount;
  }
  return { ...bundle, meshes, interferenceMeshes };
}

async function inflate(bytes) {
  const stream = new Blob([bytes])
    .stream()
    .pipeThrough(new DecompressionStream("deflate"));
  return new Uint8Array(await new Response(stream).arrayBuffer());
}

// Pair the JSON layout with its deflated mesh data and check both.
export async function readBundle(meta, compressed) {
  const bytes = await inflate(compressed);
  if (meta.content !== (await digest(contentText(meta, await digest(bytes)))))
    throw new Error("CAD mesh or report content changed");
  return decodeMeshes(meta, bytes);
}

// A null source skips the geometry digest. Engines disagree in the
// last bit of trig, so only a build can compare it reproducibly.
export async function validateBundle(
  bundle,
  assembly,
  source = assemblyDigest(assembly),
) {
  const { key, report, meshes } = bundle;
  const expected = await source;
  if (key !== nominalKey || (expected !== null && bundle.source !== expected))
    throw new Error("CAD definitions changed");
  if (
    report.levels.length !== 6 ||
    report.levels.some((level) => level.status !== "pass") ||
    !requiredPoses.every((id) =>
      report.poses.some((p) => p.id === id && p.status === "pass"),
    )
  )
    throw new Error("Incomplete CAD verification");
  const ids = new Set(assembly.parts.map((p) => p.id));
  if (
    ids.size !== assembly.parts.length ||
    ids.size !== Object.keys(meshes).length ||
    ids.size !== report.parts.length
  )
    throw new Error("CAD part count mismatch");
  const steps = new Set();
  for (const part of assembly.parts) {
    const mesh = meshes[part.id];
    if (!mesh || !report.parts.some((p) => p.id === part.id && p.valid))
      throw new Error(`Unverified or missing ${part.id}`);
    for (const piece of mesh.submeshes ?? [mesh]) {
      if (
        !Number.isInteger(piece.step) ||
        piece.step < 0 ||
        piece.step > 56 ||
        !piece.positions.length ||
        !piece.indices.length
      )
        throw new Error(`Invalid ${part.id} mesh or service step`);
      steps.add(piece.step);
    }
  }
  // Hands and the optional one-piece-case release aren't bare-caliber solids.
  for (let i = 0; i <= 56; i++)
    if (i !== 1 && i !== 54 && !steps.has(i))
      throw new Error(`No CAD geometry for service step ${i}`);
}
