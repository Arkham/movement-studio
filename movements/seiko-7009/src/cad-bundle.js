import { assemblyDigest, readBundle, validateBundle } from "../cad/bundle.mjs";
import { readBytes } from "../../../shared/renderer/loader.js";
import { loadStamps } from "./marks.js";
let loaded;
let arrive;
export const arrived = new Promise((resolve) => (arrive = resolve));

export function nominalReady(assembly) {
  return loaded?.assembly === assembly && loaded.done;
}

async function fetchBundle(base, cache, onProgress) {
  const [meta, data] = await Promise.all(
    [".json", ".bin"].map(async (suffix) => {
      const response = await fetch(base + suffix, { cache });
      if (!response.ok) throw new Error(`CAD bundle HTTP ${response.status}`);
      return suffix === ".json"
        ? response.json()
        : readBytes(response, onProgress);
    }),
  );
  return readBundle(meta, data);
}

// Both custom elements consume this exact bundle. Never substitute the
// illustrative geometry if an Elm build and the mesh asset disagree.
// Every view passes the same Elm constant, so identity decides reuse.
export function loadNominal(assembly, onProgress) {
  if (loaded?.assembly !== assembly) {
    const entry = {
      assembly,
      done: false,
      progress: null,
      listeners: new Set(),
      promise: null,
    };
    const report = (part) => {
      entry.progress = part;
      for (const listener of entry.listeners) listener(part);
    };
    const promise = (async () => {
      // The build checked this bundle against the Elm geometry. Browsers
      // only need the digest to find a development preview, and Safari's
      // maths library would compute a different one from the same code.
      const source = import.meta.env.DEV
        ? await assemblyDigest(assembly)
        : null;
      let bundle = await fetchBundle("./cad-nominal", "no-cache", report);
      if (import.meta.env.DEV && source !== bundle.source) {
        bundle = await fetchBundle(
          `./elm-stuff/cad-progress-${source}`,
          "no-store",
          report,
        );
        if (
          bundle.source !== source ||
          bundle.report ||
          assembly.parts.some((p) => !bundle.meshes[p.id])
        )
          throw Error("Stale CAD preview");
        if (!document.querySelector("#cad-progress")) {
          const badge = document.createElement("div");
          badge.id = "cad-progress";
          badge.style.cssText =
            "position:fixed;bottom:6px;right:8px;color:#efd087;background:#191b21;padding:4px 9px;font:11px sans-serif;z-index:99;pointer-events:none";
          badge.textContent = "CAD preview · verification pending";
          document.body.append(badge);
        }
        await loadStamps();
      } else
        await Promise.all([
          validateBundle(bundle, assembly, source),
          loadStamps(),
        ]);
      return bundle;
    })();
    entry.promise = promise;
    loaded = entry;
    promise.then(
      (bundle) => {
        entry.done = true;
        entry.listeners.clear();
        arrive(bundle);
      },
      () => {
        entry.listeners.clear();
        if (loaded?.promise === promise) loaded = undefined;
      },
    );
  }
  if (onProgress && !loaded.done) {
    loaded.listeners.add(onProgress);
    if (loaded.progress !== null) onProgress(loaded.progress);
  }
  return loaded.promise;
}
