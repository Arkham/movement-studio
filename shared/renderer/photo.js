import * as T from "three";
import { FullScreenQuad } from "three/addons/postprocessing/Pass.js";

const fragmentShader = `
  varying vec2 v;
  uniform vec3 frame;
  uniform sampler2D photo, model;
  uniform float blend, background;
  uniform int mode;
  vec3 sceneAt(vec2 p){
    vec4 s=texture2D(model,(p-0.5)*frame.z+0.5-frame.xy*0.5);
    #ifdef LINEAR_MODEL
    s = sRGBTransferOETF(s);
    #endif
    return s.rgb+(1.-s.a)*vec3(background);
  }
  vec2 photoUV(vec2 p){
    #ifdef SQUARE_FRAME
    vec2 size=vec2(textureSize(photo,0));
    return (p-.5)*vec2(1.,size.x/size.y)+.5;
    #else
    return p;
    #endif
  }
  vec2 grey(vec2 p){
    vec3 l=vec3(.299,.587,.114);
    return vec2(dot(texture2D(photo,photoUV(p)).rgb,l),dot(sceneAt(p),l));
  }
  void main(){
    vec2 imageUV=photoUV(v);
    if(any(lessThan(imageUV,vec2(0.)))||any(greaterThan(imageUV,vec2(1.)))) discard;
    if(mode==0){
      gl_FragColor=vec4(mix(texture2D(photo,imageUV).rgb,sceneAt(v),blend),1.);
      return;
    }
    vec2 pair=grey(v);
    if(mode==1){
      #ifdef SQUARE_FRAME
      vec2 px=1./vec2(textureSize(model,0));
      #else
      vec2 px=1./vec2(textureSize(photo,0));
      #endif
      vec2 dx=grey(v+vec2(px.x,0.))-grey(v-vec2(px.x,0.));
      vec2 dy=grey(v+vec2(0.,px.y))-grey(v-vec2(0.,px.y));
      pair=2.*(sqrt(dx*dx+dy*dy)-.039);
    }
    gl_FragColor=vec4(pair.x,pair.y,pair.y,1.);
  }`;

export function photoPass(target, { square = false, linear = false } = {}) {
  const uniforms = {
    photo: { value: null },
    model: { value: target.texture },
    mode: { value: 0 },
    blend: { value: 0.5 },
    background: { value: 1 },
    frame: { value: new T.Vector3(0, 0, 1) },
  };
  const mix = new FullScreenQuad(
    new T.ShaderMaterial({
      defines: { SQUARE_FRAME: square, LINEAR_MODEL: linear },
      uniforms,
      fragmentShader,
      vertexShader: `
 varying vec2 v;
 uniform vec3 frame;
 void main(){
 v=(uv-0.5+0.5*frame.xy)/frame.z+0.5;
 gl_Position=vec4(position.xy,0.,1.);
 }`,
      depthTest: false,
      depthWrite: false,
    }),
  );

  return {
    uniforms,
    draw(renderer, mode, opacity, background) {
      uniforms.mode.value = mode;
      uniforms.blend.value = opacity / 100;
      uniforms.background.value = background;
      renderer.setRenderTarget(null);
      mix.render(renderer);
    },
    dispose() {
      mix.material.dispose();
      mix.dispose();
    },
  };
}
