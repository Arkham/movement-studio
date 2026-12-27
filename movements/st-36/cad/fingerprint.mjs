import { canonicalJson } from "../../../shared/cad/canonical.mjs";
import {
  kernelSource,
  verificationSource,
} from "../../../shared/cad/opencascade.mjs";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { loadElmExport } from "./elm.mjs";

export const digest = (data) => createHash("sha256").update(data).digest("hex");

// Three scopes: what shapes a solid, what decides a check, and the whole model.
export async function describeModel() {
  const code = (...files) => files.map((f) => readFileSync(f, "utf8")).join("");
  const gearing = await loadElmExport("GearExport");
  const clickPoses = await loadElmExport("ClickExport");
  const keyless = await loadElmExport("KeylessExport");
  const poses = await loadElmExport("MotionExport");
  const parts = await loadElmExport("CadExport");
  const kernel = digest(
    kernelSource +
      code(
        "cad/pool.mjs",
        "../../shared/cad/brep.mjs",
        "../../shared/cad/workers.mjs",
      ),
  );
  const checks = digest(
    kernel +
      verificationSource +
      code("cad/sweep.mjs", "cad/mesh-check.mjs", "src/keyless-motion.js"),
  );
  const hash = digest(
    checks +
      code(
        "cad/bake.mjs",
        "../../shared/cad/mesh-pack.mjs",
        "../../shared/cad/canonical.mjs",
      ) +
      canonicalJson([gearing, clickPoses, keyless, poses, parts]),
  );
  return { gearing, clickPoses, keyless, poses, parts, kernel, checks, hash };
}
