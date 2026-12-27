// Polar form of clickWire in Bridges.elm: the pin turns with the click, the
// foot stays in the bridge, and the coil between them closes at constant length.
const pin = (69.6 * Math.PI) / 180;
const sweep = 2 * Math.PI - (85.4 * Math.PI) / 180;
export function bendWire(geometry, pivot, angle) {
  const data = geometry.userData;
  if ((data.angle ?? 0) === angle) return;
  const position = geometry.attributes.position;
  const rest = (data.rest ??= position.array.slice());
  for (let i = 0; i < position.count; i++) {
    const dx = rest[3 * i] - pivot.x,
      dy = rest[3 * i + 1] - pivot.y;
    const a = Math.atan2(dy, dx);
    const turned = a > pin && a < pin + 0.6;
    const back = (pin - a + 2 * Math.PI) % (2 * Math.PI);
    const s = turned ? 0 : Math.min(1, back / sweep);
    if (s === 1) {
      position.setXY(i, rest[3 * i], rest[3 * i + 1]);
      continue;
    }
    const r = Math.hypot(dx, dy) - 0.78 * angle * Math.sin(Math.PI * s) ** 2;
    const b = a + angle * (1 - s);
    position.setXY(i, pivot.x + r * Math.cos(b), pivot.y + r * Math.sin(b));
  }
  data.angle = angle;
  position.needsUpdate = true;
  geometry.computeVertexNormals();
  geometry.computeBoundingSphere();
}

// Short impact, then the higher ring of the pawl and a quieter rebound.
export function strikeSample(rate, variant) {
  const pcm = new Float32Array(Math.ceil(rate * 0.045));
  const pitch = 2 * Math.PI * (1 + 0.008 * (variant - 2));
  let seed = variant + 1;
  for (let i = 0; i < pcm.length; i++) {
    const t = i / rate;
    seed = (Math.imul(1664525, seed) + 1013904223) >>> 0;
    const noise = seed / 2147483648 - 1;
    const impact = (u) =>
      u < 0
        ? 0
        : noise * Math.exp(-2100 * u) * 0.5 +
          Math.sin(pitch * 4270 * u) * Math.exp(-620 * u) * 0.28 +
          Math.sin(pitch * 2310 * u) * Math.exp(-235 * u) * 0.19 +
          Math.sin(pitch * 930 * u) * Math.exp(-390 * u) * 0.13;
    pcm[i] = impact(t) + 0.23 * impact(t - 0.0028);
  }
  return pcm;
}

export function ratchetSound(play) {
  const last = { click: 0, clutch: 0, detent: 0 };
  function sync({ strikes, slips, detents, controls }, operable) {
    let delay = 0;
    const impacts = (source, count, gain, rate, clip) => {
      const delta = count - last[source];
      last[source] = count;
      if (!operable) return;
      for (let i = Math.min(5, delta); i > 0; i--) {
        play(clip ?? 8 + (Math.abs(count - i) % 5), gain, delay, rate);
        delay += 0.012;
      }
    };
    impacts("detent", detents, 0.55, 1, controls.pull > 0.5 ? 6 : 7);
    impacts("click", strikes, 0.26, 1);
    impacts("clutch", slips, 0.07, 1.22);
  }
  return sync;
}
