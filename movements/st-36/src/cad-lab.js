import { apart, tessellateShape } from "../../../shared/cad/kernel.mjs";
import { intersection } from "../../../shared/cad/verification.mjs";

// The lab is a reversible translation of one retained assembly. Keep the
// original shapes for subsequent sections, trials and nominal STEP exports.
export function trial(oc, bodies, part, dz, emit) {
  const transform = new oc.gp_Trsf();
  const vector = new oc.gp_Vec(0, 0, dz);
  transform.SetTranslationPart(vector);
  vector.delete();
  const hits = [];
  try {
    for (const { shape, box } of bodies[part]) {
      const moved = { ...box, zMin: box.zMin + dz, zMax: box.zMax + dz };
      const move = new oc.BRepBuilderAPI_Transform(shape, transform, false);
      const shifted = move.Shape();
      move.delete();
      try {
        for (const [i, list] of bodies.entries()) {
          if (i === part) continue;
          for (const other of list) {
            if (apart(moved, other.box)) continue;
            intersection(oc, shifted, other.shape, (overlap, volume) => {
              if (volume <= 1e-5) return;
              hits.push({ part: i, volume });
              emit(tessellateShape(oc, overlap));
            });
          }
        }
      } finally {
        shifted.delete();
      }
    }
  } finally {
    transform.delete();
  }
  return hits;
}
