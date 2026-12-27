// Normalize sub-nanometre trig noise across JS engines and CPU architectures.
export function canonicalJson(value) {
  return JSON.stringify(value, (_, v) =>
    typeof v === "number" ? Math.round(v * 1e7) / 1e7 : v,
  );
}
