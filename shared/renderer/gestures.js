import * as T from "three";

// Lock a crown drag to the projected stem axis until release.
export function gestures(
  host,
  { zoom, drag: move, tap, start, crown, wheelRate = 0.0017 },
) {
  let drag;
  const grip = (e) => crown?.grip(e);
  function crownMove(e) {
    const { axis, x0, y0 } = drag;
    const x = e.clientX - x0,
      y = e.clientY - y0;
    crown.drag({
      along: x * axis.x + y * axis.y,
      across: x * axis.y - y * axis.x,
    });
  }
  host.onwheel = (e) => {
    e.preventDefault();
    if (crown?.turn && !e.ctrlKey && !e.shiftKey && grip(e)) {
      const dy =
        e.deltaY *
        (e.deltaMode === 1 ? 16 : e.deltaMode === 2 ? host.clientHeight : 1);
      crown.turn(-dy / 360);
    } else zoom(Math.exp(-e.deltaY * wheelRate));
  };
  const fingers = new Map();
  const distance = () => {
    const [a, b] = fingers.values();
    return Math.hypot(a.x - b.x, a.y - b.y);
  };
  host.onpointerdown = (e) => {
    start?.();
    fingers.set(e.pointerId, { x: e.clientX, y: e.clientY });
    host.setPointerCapture(e.pointerId);
    if (fingers.size > 1) {
      if (drag.axis) crown.release(false);
      drag.axis = null;
      drag.d = Infinity;
      return;
    }
    const pan = e.shiftKey || e.button !== 0;
    drag = {
      axis: pan ? null : grip(e),
      x0: e.clientX,
      y0: e.clientY,
      d: 0,
      pan,
    };
  };
  host.oncontextmenu = (e) => e.preventDefault();
  host.onpointermove = (e) => {
    if (!drag) {
      if (crown?.turn) host.classList.toggle("over-crown", !!grip(e));
      return;
    }
    const point = fingers.get(e.pointerId);
    if (!point) return;
    const old = fingers.size === 2 ? distance() : 0;
    const x = e.clientX - point.x,
      y = e.clientY - point.y;
    point.x = e.clientX;
    point.y = e.clientY;
    if (fingers.size > 1) {
      if (old > 0) zoom(Math.max(1, distance()) / old, x / 2, y / 2);
      return;
    }
    drag.d += Math.abs(x) + Math.abs(y);
    if (drag.axis) {
      crownMove(e);
      return;
    }

    move(x, y, drag.pan);
  };
  function finish(e, cancelled) {
    const point = fingers.get(e.pointerId);
    if (!fingers.delete(e.pointerId) || fingers.size) return;
    const click =
      !cancelled &&
      drag.d < 5 &&
      !drag.pan &&
      Math.hypot(e.clientX - drag.x0, e.clientY - drag.y0) < 5;
    if (drag.axis) {
      if (!cancelled && (point.x !== e.clientX || point.y !== e.clientY))
        crownMove(e);
      crown.release(click);
    } else if (click) tap?.(e);
    drag = null;
  }
  host.onpointercancel = host.onlostpointercapture = (e) => finish(e, true);
  host.onpointerup = (e) => finish(e, false);
}

const ray = new T.Raycaster();

export function pickPart(e, host, camera, pivots, planes = []) {
  const bounds = host.getBoundingClientRect();
  ray.setFromCamera(
    {
      x: (2 * (e.clientX - bounds.left)) / bounds.width - 1,
      y: 1 - (2 * (e.clientY - bounds.top)) / bounds.height,
    },
    camera,
  );
  const hit = ray
    .intersectObjects(
      pivots.filter((p) => p.visible),
      true,
    )
    .find(
      ({ object, point }) =>
        object.visible &&
        (object.userData.part || object.userData.cadId) &&
        planes.every((plane) => plane.distanceToPoint(point) >= 0),
    );
  return hit?.object.userData.part ?? hit?.object.userData;
}
