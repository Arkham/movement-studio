import * as T from "three";

// Flat plates mirror a whole patch of sky, so any hard-edged light in it shows
// up as stripes. Broad lobes keep every reflection a continuous gradient.
function studio(renderer) {
  const sky = new T.Mesh(
    new T.SphereGeometry(10, 64, 32),
    new T.ShaderMaterial({
      side: T.BackSide,
      vertexShader:
        "varying vec3 d; void main(){d=position; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}",
      fragmentShader: `
        varying vec3 d;
        float lobe(vec3 at,float width){return exp((dot(normalize(d),normalize(at))-1.)*width);}
        void main(){
          float lift=abs(normalize(d).z);
          vec3 c=mix(vec3(.13,.13,.135),vec3(.56,.55,.545),lift*lift);
          c+=vec3(2.1,2.02,1.9)*lobe(vec3(.5,.75,.9),7.);
          c+=vec3(.72,.76,.84)*lobe(vec3(-.9,-.3,.5),6.);
          c+=vec3(1.5,1.52,1.6)*lobe(vec3(-.5,-.5,-.9),6.);
          gl_FragColor=vec4(c,1.);
        }`,
    }),
  );
  const generator = new T.PMREMGenerator(renderer);
  const map = generator.fromScene(new T.Scene().add(sky), 0.02);
  generator.dispose();
  sky.geometry.dispose();
  sky.material.dispose();
  return map;
}

export function lightStudio(scene, renderer) {
  const reflections = studio(renderer);
  scene.environment = reflections.texture;
  scene.environmentIntensity = 0.74;
  const ambient = new T.AmbientLight(0xd8dfe9, 0.2);
  const key = new T.DirectionalLight(0xfff5e6, 1.15);
  key.position.set(22, 26, 38);
  const fill = new T.DirectionalLight(0xd9dfe8, 0.5);
  fill.position.set(-28, -18, 22);
  const rim = new T.DirectionalLight(0xffd79d, 0.75);
  rim.position.set(4, -30, -16);
  const dialKey = new T.DirectionalLight(0xf3f6fc, 1.3);
  dialKey.position.set(-16, -14, -34);
  scene.add(key, fill, rim, dialKey, ambient);

  // Give oblique stacks broad fill without flattening the face-on reflections.
  const axis = new T.Vector3();
  function orient(stack, orientation) {
    const z = axis.set(0, 0, 1).applyQuaternion(orientation).z;
    const grazing = stack ? 1 - z * z : 0;
    scene.environmentIntensity = 0.82 + 0.31 * grazing;
    ambient.intensity = 0.2 + 0.65 * grazing;
  }
  return { reflections, orient };
}
