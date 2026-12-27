import * as T from "three";
import { FullScreenQuad } from "three/addons/postprocessing/Pass.js";

import { selectionGlow } from "./selection-glow.js";

// The orthographic depth buffer is linear. Sample both screw-slot and bridge-scale relief.
export async function prepareContactPass(renderer, scene, camera) {
  // Keep coverage and depth paired until after contact shading. Resolving
  // MSAA first gives edge pixels a mixed color but only one surface depth.
  const target = new T.WebGLRenderTarget(1, 1, {
    minFilter: T.NearestFilter,
    magFilter: T.NearestFilter,
    depthTexture: new T.DepthTexture(1, 1),
  });
  // Compile for the linear target, not the sRGB canvas.
  renderer.setRenderTarget(target);
  const ready = renderer.compileAsync(scene, camera);
  renderer.setRenderTarget(null);
  await ready;
  const relief = new T.WebGLRenderTarget(1, 1, {
    format: T.RGFormat,
    minFilter: T.NearestFilter,
    magFilter: T.NearestFilter,
    depthBuffer: false,
  });
  const uniforms = {
    surface: { value: target.texture },
    depthMap: { value: target.depthTexture },
    relief: { value: relief.texture },
    resolution: { value: new T.Vector2() },
    pixelDepth: { value: 1 },
    radius: { value: 1 },
    density: { value: 2 },
  };
  const pass = (fragmentShader, options) =>
    new FullScreenQuad(
      new T.ShaderMaterial({
        uniforms,
        depthWrite: false,
        depthTest: false,
        ...options,
        vertexShader:
          "varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.,1.);}",
        fragmentShader: `
 varying vec2 vUv;
 uniform sampler2D surface,depthMap,relief;
 uniform vec2 resolution;
 uniform float pixelDepth,radius,density;
 float depthAt(ivec2 p){
   return texelFetch(depthMap,clamp(p,ivec2(0),ivec2(resolution)-1),0).r;
 }
 // Prefer the neighbour on the same face when a sample straddles a silhouette.
 vec2 slope(vec4 d){
   return vec2(abs(d.x)<abs(d.y)?d.x:d.y,abs(d.z)<abs(d.w)?d.z:d.w)*pixelDepth;
 }
 ${fragmentShader}`,
      }),
    );
  // Each cell of a 4 x 4 tile takes a different slice of one 160-tap spiral.
  const sampling = pass(`
 void main(){
 ivec2 p=ivec2(gl_FragCoord.xy);
 if(texelFetch(surface,p,0).a==0.)discard;
 float z=depthAt(p);
 // A steep face is still a plane. Measure separation along its unit normal
 // so the depth ramp cancels even when a bridge is almost edge-on.
 vec4 d=vec4(z-depthAt(p-ivec2(1,0)),depthAt(p+ivec2(1,0))-z,
             z-depthAt(p-ivec2(0,1)),depthAt(p+ivec2(0,1))-z);
 vec3 planeNormal=normalize(vec3(slope(d),1.));
 ivec2 cell=p&3;
 int mixed=cell.x^cell.y;
 float seed=(float(((mixed&1)<<3)|((cell.y&1)<<2)|(mixed&2)|((cell.y&2)>>1))+.5)/16.;
 float occ=0.,bevel=0.;
 float angle=6.283185*seed;
 vec2 dir=vec2(cos(angle),sin(angle));
 for(int i=0;i<10;i++){
  float t=(float(i)+seed)/10.;
  float r=density+radius*t*t;
  vec2 tap=floor((dir+vec2(-.14,.23))*r+.5);
  float delta=(z-depthAt(p+ivec2(tap)))*pixelDepth;
  float d=dot(planeNormal,vec3(tap,delta));
  occ+=smoothstep(.09,1.3,d/r)*(1.-smoothstep(1.5*radius,4.5*radius,abs(delta)));
  bevel+=smoothstep(.22,1.8,-d/r)*exp(-r*1.05/density);
  dir=mat2(-.73737,.67549,-.67549,-.73737)*dir;
 }
 gl_FragColor=vec4(occ/10.,bevel/10.,0.,1.);
 }`);
  // Any 4 x 4 window holds the whole spiral, so its mean has no pattern left.
  const resolve = pass(
    `
 vec2 taps[16];
 float depths[16];
 vec4 shade(vec4 base,ivec2 sub){
   if(base.a==0.)return vec4(0.);
   // The four centre samples and their neighbours are already in the tile.
   int k=5+sub.x+4*sub.y;
   float z=depths[k];
   vec2 gradient=slope(vec4(z-depths[k-1],depths[k+1]-z,z-depths[k-4],depths[k+4]-z));
   float span=1.5+.5*(abs(gradient.x)+abs(gradient.y));
   vec3 mean=vec3(0.);
   for(int i=0;i<16;i++){
     vec2 offset=vec2(ivec2(i&3,i>>2)-1-sub);
     float gap=(depths[i]-z)*pixelDepth-dot(gradient,offset);
     mean+=vec3(taps[i],1.)*step(abs(gap),span);
   }
   vec2 contact=10.*mean.xy/max(1.,mean.z);
   // A lone spoke overhead leaves no smudge; a walled gap keeps its depth.
   contact.x*=contact.x/(contact.x+1.6);
   vec3 color=base.rgb/max(.001,base.a);
   color*=exp(-contact.x*.568);
   color+=min(color,vec3(.36))*.288*contact.y;
   return vec4(color*base.a,base.a);
 }
 void main(){
 ivec2 origin=ivec2(floor(vUv*resolution/density)*density);
 int far=int(density)-1;
 vec4 a=texelFetch(surface,origin,0);
 vec4 b=texelFetch(surface,origin+ivec2(far,0),0);
 vec4 c=texelFetch(surface,origin+ivec2(0,far),0);
 vec4 d=texelFetch(surface,origin+ivec2(far),0);
 if(a.a+b.a+c.a+d.a==0.)discard;
 for(int i=0;i<16;i++){
   ivec2 p=clamp(origin+ivec2(i&3,i>>2)-1,ivec2(0),ivec2(resolution)-1);
   taps[i]=texelFetch(relief,p,0).rg;
   depths[i]=texelFetch(depthMap,p,0).r;
 }
 vec4 sum=shade(a,ivec2(0));
 if(density==1.) sum*=4.;
 else {
   sum+=shade(b,ivec2(1,0));
   sum+=shade(c,ivec2(0,1));
   sum+=shade(d,ivec2(1));
 }
 gl_FragColor=vec4(sum.rgb/sum.a,sum.a*.25);
 #include <colorspace_fragment>
 #include <premultiplied_alpha_fragment>
 }`,
    { transparent: true, premultipliedAlpha: true },
  );
  let glow;
  return (
    scene,
    camera,
    scale,
    overlay,
    tray,
    output = null,
    rect = null,
    selected = null,
  ) => {
    const resolution = uniforms.resolution.value;
    renderer.getDrawingBufferSize(resolution);
    // Both panes share targets, even when an odd pixel goes to one side.
    if (rect) {
      if (resolution.x < resolution.y)
        resolution.y = Math.ceil(resolution.y / 2);
      else resolution.x = Math.ceil(resolution.x / 2);
    }
    const { x, y } = resolution;
    const density =
      2 * Math.max(x, y) <= renderer.capabilities.maxTextureSize ? 2 : 1;
    uniforms.density.value = density;
    resolution.multiplyScalar(density);
    target.setSize(resolution.x, resolution.y);
    relief.setSize(resolution.x, resolution.y);
    const pixels = renderer.getPixelRatio() * scale;
    uniforms.pixelDepth.value =
      (overlay ? 100 : camera.far - camera.near) * pixels * density;
    uniforms.radius.value =
      density *
      (tray
        ? 10 * renderer.getPixelRatio()
        : Math.min(80, Math.max(10, pixels * 1.47)));
    renderer.setRenderTarget(target);
    renderer.render(scene, camera);
    renderer.setRenderTarget(relief);
    sampling.render(renderer);
    if (output) output.setSize(x, y);
    renderer.setRenderTarget(output);
    if (rect) {
      renderer.setViewport(rect.x, rect.y, rect.width, rect.height);
      renderer.setScissor(rect.x, rect.y, rect.width, rect.height);
      renderer.setScissorTest(true);
    }
    resolve.render(renderer);
    if (selected) {
      glow ??= selectionGlow(renderer);
      glow.draw(scene, camera, selected);
    }
    if (rect) {
      renderer.setScissorTest(false);
      const size = renderer.getSize(new T.Vector2());
      renderer.setViewport(0, 0, size.x, size.y);
    }
  };
}
