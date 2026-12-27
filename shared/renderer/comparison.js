// WebGL counts Y from the bottom. The isolated part goes left or above.
export function comparisonViews(width, height) {
  if (width < height) {
    const half = Math.floor(height / 2);
    return [
      { x: 0, y: half, width, height: height - half },
      { x: 0, y: 0, width, height: half },
    ];
  }
  const half = Math.floor(width / 2);
  return [
    { x: 0, y: 0, width: half, height },
    { x: half, y: 0, width: width - half, height },
  ];
}
