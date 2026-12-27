import { createHash } from "node:crypto";
import {
  Worker,
  isMainThread,
  parentPort,
  workerData,
} from "node:worker_threads";
import initOC from "replicad-opencascadejs";
import { readBrep, writeBrep } from "../../../shared/cad/brep.mjs";
import { workerCount } from "../../../shared/cad/workers.mjs";
import { createInspector } from "./kernel.mjs";

export function hash(value) {
  return createHash("sha256").update(JSON.stringify(value)).digest("base64url");
}

export function bakePool(assembly, memo, previewOnly) {
  const count = workerCount();
  if (count === 1) return null;
  console.log(`CAD bake: ${count} Open CASCADE workers`);
  // Workers reuse the fits earlier bakes measured, exactly like a serial bake.
  const known = memo.pairs.known?.() ?? Object.fromEntries(memo.pairs);
  const queue = [];
  const idle = [];
  const motions = [];
  let failure;
  const workers = Array.from({ length: count }, () => {
    const worker = new Worker(new URL(import.meta.url), {
      workerData: { assembly, previewOnly, known },
    });
    let current;
    function take() {
      current = motions.shift() ?? queue.shift();
      if (!current) {
        idle.push(take);
        return;
      }
      worker.postMessage({ job: current.job });
    }
    worker.on("message", ({ result, solid, pairs, used, ms }) => {
      if (process.env.CAD_TRACE) console.log(ms, JSON.stringify(current.job));
      if (solid) {
        for (const peer of workers) {
          if (peer !== worker)
            peer.postMessage({ id: current.job.part, solid });
        }
      }
      for (const key of used) memo.pairs.get(key);
      for (const [key, value] of pairs) memo.pairs.set(key, value);
      current.resolve(result);
      take();
    });
    function fail(error) {
      failure = error;
      current?.reject(error);
      for (const task of [...queue.splice(0), ...motions.splice(0)])
        task.reject(error);
    }
    worker.on("error", fail);
    worker.on("exit", (code) => fail(Error(`Bake worker exited (${code})`)));
    take();
    return worker;
  });
  return {
    dispatch: (job) =>
      new Promise((resolve, reject) => {
        if (failure) return reject(failure);
        (job.motion ? motions : queue).push({ job, resolve, reject });
        idle.pop()?.();
      }),
    close: () => Promise.all(workers.map((worker) => worker.terminate())),
  };
}

if (!isMainThread) {
  const oc = await initOC();
  const solids = new Map();
  // WASM handles are instance-local. Share the exact B-Rep, not the display mesh.
  function loadShape(id) {
    if (!solids.has(id)) return;
    return readBrep(oc, new Uint8Array(solids.get(id)));
  }
  const pairs = new Map();
  const used = new Set();
  const { known } = workerData;
  const inspector = createInspector(oc, workerData.assembly, {
    memo: {
      hash,
      pairs: {
        get: (key) => {
          if (!(key in known)) return pairs.get(key);
          used.add(key);
          return known[key];
        },
        set: (key, value) => pairs.set(key, value),
      },
    },
    loadShape,
    runDynamic: !workerData.previewOnly,
  });
  parentPort.on("message", (message) => {
    if (message.solid) {
      solids.set(message.id, message.solid);
      return;
    }
    const { job } = message;
    const start = performance.now();
    const result = inspector.run(job);
    let solid;
    if (job.part && !workerData.previewOnly) {
      const bytes = writeBrep(oc, inspector.shapes.get(job.part));
      solid = new SharedArrayBuffer(bytes.length);
      new Uint8Array(solid).set(bytes);
    }
    parentPort.postMessage({
      result,
      solid,
      pairs,
      used,
      ms: Math.round(performance.now() - start),
    });
    pairs.clear();
    used.clear();
  });
}
