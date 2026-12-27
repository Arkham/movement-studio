export function readBrep(oc, bytes, path = "/solid.brep") {
  const shape = new oc.TopoDS_Shape();
  const range = new oc.Message_ProgressRange();
  oc.FS.writeFile(path, bytes);
  try {
    if (!oc.BinTools.Read(shape, path, range) || shape.IsNull()) {
      shape.delete();
      throw Error("Cannot read B-Rep");
    }
    return shape;
  } finally {
    range.delete();
    try {
      oc.FS.unlink(path);
    } catch {}
  }
}

export function writeBrep(oc, shape, path = "/solid.brep") {
  const range = new oc.Message_ProgressRange();
  try {
    if (!oc.BinTools.Write(shape, path, range))
      throw Error("Cannot write B-Rep");
    return new Uint8Array(oc.FS.readFile(path));
  } finally {
    range.delete();
    try {
      oc.FS.unlink(path);
    } catch {}
  }
}
