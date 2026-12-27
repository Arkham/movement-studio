import initOC from "replicad-opencascadejs";
import wasmUrl from "replicad-opencascadejs/wasm?url";

let instance;

export function getOC() {
  return (instance ??= initOC({
    locateFile: (file) => (file.endsWith(".wasm") ? wasmUrl : file),
  }));
}
