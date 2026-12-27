export const stackAngle = 2.12;

export const stackTilt = (width, height) => (width > height ? -0.74 : -1.18);

export function orientStack(root, tilt, pitch, yaw) {
  root.rotation.set(pitch - Math.PI / 36, yaw, 0, "XYZ");
  root.rotateZ(tilt).rotateY(stackAngle).rotateZ(Math.PI);
}
