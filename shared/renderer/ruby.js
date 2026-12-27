import * as T from "three";

function ruby(color, through) {
  return { color, metalness: 0.12, roughness: 0.14, through, program: "ruby" };
}

export const rubies = {
  cap: ruby(0x823065, [0.385, 0.085, 0.215]),
  bearing: ruby(0x712458, [0.255, 0.031, 0.14]),
  pallet: ruby(0xdf4480, [0.3, 0.045, 0.11]),
};

// Add the polished surface to the metal transmitted through the stone.
export function rubyBlend(through) {
  return {
    side: T.FrontSide,
    transparent: true,
    opacity: 0.76,
    blending: T.CustomBlending,
    blendSrc: T.OneFactor,
    blendDst: T.ConstantColorFactor,
    blendColor: new T.Color().fromArray(through),
    blendSrcAlpha: T.OneFactor,
    blendDstAlpha: T.OneMinusSrcAlphaFactor,
  };
}

export const rubyEmission = 0x660b33;
export const rubyIntensity = 0.18;

// Both renderers shade in display space before their respective post passes.
export const rubyShader = `
const vec3 rubyLight=vec3(${new T.Color(rubyEmission).multiplyScalar(rubyIntensity).toArray().join(",")});
vec4 shadeRuby(vec3 base, vec3 N, vec3 R, vec2 eyeXY, float opacity){
  vec3 viewDir=normalize(vec3(-eyeXY*.012,1.));
  float fresnel=pow(1.-abs(dot(N,viewDir)),2.2);
  vec3 soft=normalize(vec3(.015,.61,1.));
  float window=pow(max(0.,dot(R,soft)),22.);
  float strip=pow(max(0.,dot(R,normalize(vec3(-.14,-.84,.56)))),35.);
  float cavity=clamp(.36+.54*N.z+.28*R.y,0.,1.);
  vec3 c=base*mix(.38,.86,cavity);
  float glare=clamp(.035+fresnel*.6+window*.72+strip,0.,1.);
  return vec4(mix(c,vec3(1.,.89,.94),glare),mix(opacity,1.,glare));
}
`;
