import { resolve } from "node:path";
import { elmLoader } from "../../../shared/cad/elm.mjs";

export const loadElmExport = elmLoader(resolve(import.meta.dirname, ".."));
