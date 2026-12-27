import {
  apart,
  boundingBox,
  boundsOrNull,
  measureVolume,
  tessellateShape,
} from "./kernel.mjs";

// Keep the exact solids next to their broad-phase boxes. All distances are mm.
export function describe(oc, shapes) {
  return shapes.map((shape) => ({ shape, box: boundingBox(oc, shape) }));
}

export function aabbDistance(a, b) {
  if (!a || !b || a.empty || b.empty) return 0;
  const dx = Math.max(0, a.xMin - b.xMax, b.xMin - a.xMax);
  const dy = Math.max(0, a.yMin - b.yMax, b.yMin - a.yMax);
  const dz = Math.max(0, a.zMin - b.zMax, b.zMin - a.zMax);
  return Math.hypot(dx, dy, dz);
}

export function distance(oc, a, b) {
  const tool = new oc.BRepExtrema_DistShapeShape(a, b);
  try {
    const gap = tool.IsDone() ? tool.Value() : NaN;
    if (!Number.isFinite(gap))
      throw Error("Open CASCADE could not measure a clearance");
    return gap;
  } finally {
    tool.delete();
  }
}

export function minimumGap(oc, first, second) {
  let gap = Infinity;
  for (const a of first)
    for (const b of second) {
      if (aabbDistance(a.box, b.box) >= gap) continue;
      gap = Math.min(gap, distance(oc, a.shape, b.shape));
    }
  if (!Number.isFinite(gap)) throw Error("No measurable shapes");
  return gap;
}

export function intersection(oc, a, b, visit) {
  const tool = new oc.BRepAlgoAPI_Common(a, b);
  try {
    if (!tool.IsDone()) throw Error("Open CASCADE intersection failed");
    const shape = tool.Shape();
    try {
      const volume = shape.IsNull() ? 0 : measureVolume(oc, shape);
      if (!Number.isFinite(volume)) throw Error("Invalid intersection volume");
      if (volume > 0) visit?.(shape, volume);
      return volume;
    } finally {
      shape.delete();
    }
  } finally {
    tool.delete();
  }
}

export function interference(oc, first, second) {
  let candidates = 0,
    volume = 0;
  for (const a of first)
    for (const b of second) {
      if (apart(a.box, b.box)) continue;
      candidates++;
      volume += intersection(oc, a.shape, b.shape);
    }
  return { candidates, volume };
}

export function measureShapes(oc, shapeA, shapeB, needMesh = false) {
  const minDistanceMm = distance(oc, shapeA, shapeB);
  let overlapVolumeMm3 = 0,
    overlapDepthMm = 0,
    mesh = null;
  if (minDistanceMm < 0.002) {
    overlapVolumeMm3 = intersection(oc, shapeA, shapeB, (common, volume) => {
      if (volume <= 1e-6) return;
      const bb = boundsOrNull(oc, common);
      if (bb)
        overlapDepthMm = Math.min(
          bb.xMax - bb.xMin,
          bb.yMax - bb.yMin,
          bb.zMax - bb.zMin,
        );
      if (needMesh)
        mesh = tessellateShape(oc, common, { linear: 0.02, angular: 0.35 });
    });
  }
  return { minDistanceMm, overlapVolumeMm3, overlapDepthMm, mesh };
}

export function checkFit(
  oc,
  first,
  second,
  label,
  { min = 0, max = Infinity, volume = 1e-8 } = {},
) {
  const gap = minimumGap(oc, first, second);
  if (gap < min || gap > max)
    throw Error(`${label}: gap ${gap} mm outside [${min}, ${max}]`);
  const overlap = interference(oc, first, second).volume;
  if (overlap > volume)
    throw Error(`${label}: overlap ${overlap} mm³ exceeds ${volume}`);
  return gap;
}

export function seated(oc, first, second, label, volume = 1e-8) {
  return checkFit(oc, first, second, label, { max: 1e-6, volume });
}

export function singleSolid(oc, shape, label) {
  const solids = new oc.TopExp_Explorer(
    shape,
    oc.TopAbs_ShapeEnum.TopAbs_SOLID,
  );
  try {
    if (!solids.More()) throw Error(`${label}: missing solid`);
    solids.Next();
    if (solids.More()) throw Error(`${label}: disconnected solids`);
  } finally {
    solids.delete();
  }
}

// The result belongs to the caller. Translation is applied after rotation.
export function moved(
  oc,
  shape,
  point,
  direction,
  angle,
  translation = [0, 0, 0],
) {
  const turn = new oc.gp_Trsf(),
    move = new oc.gp_Trsf();
  const p = new oc.gp_Pnt(...point),
    dir = new oc.gp_Dir(...direction),
    axis = new oc.gp_Ax1(p, dir),
    v = new oc.gp_Vec(...translation);
  try {
    turn.SetRotation(axis, angle);
    move.SetTranslation(v);
    move.Multiply(turn);
    const op = new oc.BRepBuilderAPI_Transform(shape, move, false);
    try {
      return op.Shape();
    } finally {
      op.delete();
    }
  } finally {
    for (const t of [v, axis, dir, p, move, turn]) t.delete();
  }
}

export function turned(oc, shapes, point, direction, angle, slide = 0) {
  return describe(
    oc,
    shapes.map((shape) =>
      moved(oc, shape, point, direction, angle, [slide, 0, 0]),
    ),
  );
}

export function checkSweep(oc, moving, fixed, label, poses, limits) {
  if (!poses.length) throw Error(`${label}: empty sweep`);
  return poses.map(({ point, direction, angle, translation }, i) => {
    const shapes = moving.map(({ shape }) =>
      moved(oc, shape, point, direction, angle, translation),
    );
    try {
      return checkFit(
        oc,
        describe(oc, shapes),
        fixed,
        `${label} pose ${i}`,
        limits,
      );
    } finally {
      for (const s of shapes) s.delete();
    }
  });
}
