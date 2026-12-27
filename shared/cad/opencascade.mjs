import { readFileSync } from "node:fs";
import lock from "../../package-lock.json" with { type: "json" };

const { version, integrity } =
  lock.packages["node_modules/replicad-opencascadejs"];
export const kernelSource = [
  version,
  integrity,
  readFileSync(new URL("./kernel.mjs", import.meta.url), "utf8"),
].join("\n");

export const verificationSource = readFileSync(
  new URL("./verification.mjs", import.meta.url),
  "utf8",
);
