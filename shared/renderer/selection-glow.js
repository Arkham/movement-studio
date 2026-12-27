import * as T from "three";
import { FullScreenQuad } from "three/addons/postprocessing/Pass.js";

export const selectionEmission = 0xb24000;

export function layerFlash() {
  let previous, start;
  return (selection, now = performance.now()) => {
    if (selection !== previous) {
      previous = selection;
      start = now;
    }
    if (!selection || selection === "all") return 0;
    const elapsed = now - start;
    return elapsed < 900 ? 3.6 * Math.exp(-elapsed / 200) : 0;
  };
}

// Render the selected silhouette independently so even a partly buried
// spring or pivot gets a soft edge in the context pane.
export function selectionGlow(renderer) {
  const mask = new T.WebGLRenderTarget(1, 1, {
    samples: 4,
    generateMipmaps: true,
    minFilter: T.LinearMipmapLinearFilter,
  });
  const solid = new T.MeshBasicMaterial({ side: T.DoubleSide });
  const level = { value: 0 };
  const viewport = new T.Vector4();
  const glow = new FullScreenQuad(
    new T.ShaderMaterial({
      uniforms: { mask: { value: mask.texture }, level },
      transparent: true,
      depthTest: false,
      depthWrite: false,
      vertexShader:
        "varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.,1.);}",
      fragmentShader: `
      varying vec2 vUv;
      uniform sampler2D mask;
      uniform float level;
      void main() {
        float inside=textureLod(mask,vUv,0.).a;
        float nearEdge=textureLod(mask,vUv,level+1.5).a;
        float halo=textureLod(mask,vUv,level+3.).a;
        float haze=textureLod(mask,vUv,level+4.).a;
        float intensity=.55*nearEdge+.34*halo+.21*haze;
        float alpha=(1.-inside)*(.52*sqrt(intensity)+.35*intensity)+inside*.18;
        gl_FragColor=vec4(1.,.43,.045,alpha);
        #include <colorspace_fragment>
      }`,
    }),
  );
  return {
    draw(scene, camera, parts) {
      renderer.getCurrentViewport(viewport);
      mask.setSize(viewport.z, viewport.w);
      level.value = Math.log2(renderer.getPixelRatio());
      const target = renderer.getRenderTarget();
      const layers = camera.layers.mask;
      const material = scene.overrideMaterial;
      const autoClear = renderer.autoClear;
      for (const part of parts) part.traverse(mark);
      try {
        camera.layers.set(1);
        scene.overrideMaterial = solid;
        renderer.setRenderTarget(mask);
        renderer.render(scene, camera);
        renderer.setRenderTarget(target);
        renderer.autoClear = false;
        glow.render(renderer);
      } finally {
        renderer.autoClear = autoClear;
        camera.layers.mask = layers;
        scene.overrideMaterial = material;
        for (const part of parts) part.traverse(unmark);
        if (renderer.getRenderTarget() !== target)
          renderer.setRenderTarget(target);
      }
    },
    dispose() {
      mask.dispose();
      solid.dispose();
      glow.material.dispose();
      glow.dispose();
    },
  };
}

const mark = (object) => object.layers.enable(1);
const unmark = (object) => object.layers.disable(1);
