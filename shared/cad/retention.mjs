import { checkFit, describe, interference, moved } from "./verification.mjs";

// Prove axial capture: free at rest, positive stops on both sides of the seat.
// Travel is the displacement at which each shoulder must already foul the stop.
export function retained(
  oc,
  moving,
  seat,
  label,
  { travel, axis = [0, 0, 1], tolerance = 1e-8 },
) {
  if (
    !(travel > 0 && Number.isFinite(travel)) ||
    Math.abs(Math.hypot(...axis) - 1) > 1e-8
  )
    throw Error("Expected positive travel and a unit axis");
  checkFit(oc, moving, seat, label, { volume: tolerance });
  for (const displacement of [-travel, travel]) {
    const offset = axis.map((v) => v * displacement);
    const shapes = moving.map(({ shape }) =>
      moved(oc, shape, [0, 0, 0], axis, 0, offset),
    );
    try {
      const { volume } = interference(oc, describe(oc, shapes), seat);
      if (volume <= 1e-5) throw Error(`${label} escapes at ${displacement} mm`);
    } finally {
      for (const shape of shapes) shape.delete();
    }
  }
}
