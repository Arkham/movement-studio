import * as T from "three";
import { rubyEmission, rubyIntensity } from "./ruby.js";

export function milledEdges(mesh, floor, top) {
  const geo = mesh.geometry;
  const old = mesh.userData.edges;
  if (old?.userData.source === geo) return old;
  if (old) {
    mesh.remove(old);
    old.geometry.dispose();
    old.material.dispose();
  }
  const normals = geo.getAttribute("normal"),
    pos = geo.getAttribute("position");
  const shade = new Float32Array(pos.count * 3);
  for (let i = 0; i < normals.count; i++) {
    const nz = normals.getZ(i),
      z = pos.getZ(i);
    const depth =
      top !== undefined ? Math.max(0, nz > 0 ? top - z : z - floor) : 0;
    shade.fill(
      (0.62 + 0.38 * Math.abs(nz)) / (1 + 1.35 * depth),
      3 * i,
      3 * i + 3,
    );
  }
  geo.setAttribute("color", new T.BufferAttribute(shade, 3));
  const edges = new T.LineSegments(
    new T.EdgesGeometry(geo, 35),
    new T.LineBasicMaterial({
      color: 0x534635,
      depthWrite: false,
      transparent: true,
      opacity: 0.44,
    }),
  );
  edges.raycast = () => {};
  edges.userData.source = geo;
  mesh.add(edges);
  mesh.userData.edges = edges;
  return edges;
}

export function cadTransparency(mat, ghost) {
  const { isRuby, cover } = mat.userData;
  const blend = !!(ghost || cover || isRuby);
  mat.depthWrite = !ghost && !cover;
  if (mat.transparent !== blend) {
    mat.transparent = blend;
    mat.needsUpdate = true;
  }
  mat.opacity = cover ? 0.26 : ghost ? 0.28 : isRuby ? 0.73 : 1;
}

export function cadAppearance(mat, ghost, highlight, flash = 0) {
  cadTransparency(mat, ghost);
  mat.emissive.setHex(
    flash
      ? 0xe0e6ed
      : highlight
        ? 0x6b4714
        : mat.userData.isRuby
          ? rubyEmission
          : 0,
  );
  mat.emissiveIntensity = flash
    ? 0.35 * flash
    : highlight
      ? 0.45
      : mat.userData.isRuby
        ? rubyIntensity
        : 0;
}

export function downloadStep(step, filename) {
  const link = document.createElement("a");
  link.href = URL.createObjectURL(
    new Blob([step], { type: "application/step" }),
  );
  link.download = filename;
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 30000);
}
