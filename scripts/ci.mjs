import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { movements } from "./movements.mjs";

const git = (...args) => execFileSync("git", args, { encoding: "utf8" });

export function targets(files, slugs) {
  const changed = new Set();
  for (const file of files) {
    const [dir, slug] = file.split("/");
    if (dir !== "movements" || !slugs.includes(slug)) return ["all"];
    changed.add(slug);
  }
  return [...changed];
}

function hasCommit(ref) {
  try {
    execFileSync("git", ["cat-file", "-e", ref + "^{commit}"], {
      stdio: "ignore",
    });
    return true;
  } catch {
    return false;
  }
}

export function plan(env = process.env) {
  let base = env.BASE_SHA;
  if (/^0+$/.test(base)) {
    const branch = "origin/" + env.DEFAULT_BRANCH;
    base = hasCommit(branch) ? git("merge-base", branch, "HEAD").trim() : "";
    if (base === git("rev-parse", "HEAD").trim()) base = "";
  }
  if (!base || !hasCommit(base)) return { builds: ["all"], step: true };
  const files = git("diff", "--no-renames", "--name-only", "-z", base, "HEAD")
    .split("\0")
    .filter(Boolean);
  const builds = targets(
    files,
    movements().map((app) => app.slug),
  );
  const manifest = "movements/st-36/public/cad-nominal.json";
  // The verified model hash includes the Elm exports, kernel and sweep inputs.
  const step =
    files.includes(manifest) &&
    (!git("ls-tree", "--name-only", base, manifest).trim() ||
      JSON.parse(git("show", base + ":" + manifest)).hash !==
        JSON.parse(readFileSync(manifest)).hash);
  return { builds, step };
}

if (process.argv[1] === import.meta.filename) {
  const { builds, step } = plan();
  console.log("builds=" + builds.join(" "));
  console.log("step=" + step);
}
