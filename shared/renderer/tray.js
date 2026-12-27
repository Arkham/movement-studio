// The button grid and the orthographic canvas share one cell layout.
export function trayLayout(labels, count, width, height) {
  const columns =
    width <= 640
      ? Math.min(6, Math.max(3, Math.floor(width / 84)))
      : Math.min(
          15,
          Math.max(5, Math.round(Math.sqrt(((count * width) / height) * 0.94))),
        );
  const rows = Math.ceil(count / columns);
  const cw = width / columns,
    ch = height / rows;
  const diameter = Math.max(1, Math.min(cw * 0.79, (ch - 22) * 0.91));
  labels.style.gridTemplateColumns = `repeat(${columns},1fr)`;
  labels.style.gridTemplateRows = `repeat(${rows},1fr)`;
  return (pivot, index, size, dial, screw = false) => {
    pivot.position.set(
      ((index % columns) + 0.5) * cw - width / 2,
      height / 2 - (Math.floor(index / columns) + 0.5) * ch + 10,
      0,
    );
    pivot.rotation.set(screw ? -0.81 : -0.42 + (dial ? Math.PI : 0), 0.12, 0);
    pivot.scale.setScalar(
      (diameter * (0.36 + 0.64 * Math.min(1, Math.sqrt(size / 19)))) / size,
    );
  };
}
