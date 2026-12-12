/* Three.js scene for the BondX orb. Imported lazily by Orb.tsx (client only). */
import * as THREE from 'three';

export type OrbScene = {
  /** look: yaw/pitch targets in radians (already clamped by caller), scroll: smoothed 0..1 */
  render: (s: OrbFrame) => void;
  resize: (w: number, h: number, dpr: number) => void;
  dispose: () => void;
};

export type OrbFrame = {
  time: number;
  dt: number;
  yaw: number;
  pitch: number;
  scrollPitch: number;
  blink: number; // 0 open .. 1 closed
  slide: number; // 0 .. 1 links apart
  glow: number; // 0 .. 1
  breath: number; // scale
  driftX: number;
  driftY: number;
};

const SIZE = 1024;

function linkPath(ctx: CanvasRenderingContext2D, cx: number) {
  const s = 336;
  const r = 106;
  ctx.save();
  ctx.translate(cx, 512);
  ctx.rotate(Math.PI / 4);
  const x = -s / 2;
  const y = -s / 2;
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.lineTo(x + s - r, y);
  ctx.arcTo(x + s, y, x + s, y + r, r);
  ctx.lineTo(x + s, y + s - r);
  ctx.arcTo(x + s, y + s, x + s - r, y + s, r);
  ctx.lineTo(x + r, y + s);
  ctx.arcTo(x, y + s, x, y + s - r, r);
  ctx.lineTo(x, y + r);
  ctx.arcTo(x, y, x + r, y, r);
  ctx.closePath();
}

function drawLink(kind: 'white' | 'grad' | 'whiteOver'): HTMLCanvasElement {
  const c = document.createElement('canvas');
  c.width = c.height = SIZE;
  const ctx = c.getContext('2d')!;
  ctx.lineWidth = 68;
  ctx.lineJoin = 'round';
  if (kind === 'grad') {
    ctx.strokeStyle = '#fff';
    linkPath(ctx, 644);
    ctx.stroke();
    ctx.restore();
    ctx.globalCompositeOperation = 'source-in';
    const g = ctx.createLinearGradient(0, 270, 0, 760);
    g.addColorStop(0, '#3b82ff');
    g.addColorStop(0.5, '#2a8ef0');
    g.addColorStop(1, '#22c3dc');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, SIZE, SIZE);
    return c;
  }
  ctx.strokeStyle = '#ffffff';
  if (kind === 'whiteOver') {
    ctx.beginPath();
    ctx.rect(440, 520, 150, 400);
    ctx.clip();
  }
  linkPath(ctx, 380);
  ctx.stroke();
  ctx.restore();
  return c;
}

function tex(c: HTMLCanvasElement) {
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.NoColorSpace;
  t.generateMipmaps = true;
  t.minFilter = THREE.LinearMipmapLinearFilter;
  t.anisotropy = 8;
  t.wrapS = t.wrapT = THREE.ClampToEdgeWrapping;
  return t;
}

const COMMON_VERT = /* glsl */ `
  varying vec3 vN;
  varying vec3 vPos;
  varying vec3 vView;
  void main() {
    vPos = position;
    vN = normalize(normalMatrix * normal);
    vec4 mv = modelViewMatrix * vec4(position, 1.0);
    vView = -mv.xyz;
    gl_Position = projectionMatrix * mv;
  }
`;

const LIGHT_GLSL = /* glsl */ `
  float hash(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453); }
  vec3 bodyColor(vec3 N, vec3 V, float glow) {
    float ndv = clamp(dot(N, V), 0.0, 1.0);
    vec3 L = normalize(vec3(-0.45, 0.62, 0.65));
    float lit = clamp(dot(N, L) * 0.5 + 0.5, 0.0, 1.0);
    lit = pow(lit, 1.6);
    vec3 deep = vec3(0.039, 0.063, 0.188);   // #0A1030
    vec3 navy = vec3(0.095, 0.185, 0.43);    // a touch lighter than #14275A for the lit side
    vec3 col = mix(deep, navy, lit);
    // glass depth: slightly lighter toward the silhouette, darker core
    col += vec3(0.02, 0.05, 0.12) * pow(1.0 - ndv, 1.5);
    // faint inner glow behind the face
    col += vec3(0.10, 0.26, 0.62) * pow(ndv, 4.0) * (0.22 + 0.5 * glow);
    // fresnel rim: blue on the top-left, cyan on the lower-right (bounce light)
    float fres = pow(1.0 - ndv, 2.8);
    vec3 blue = vec3(0.176, 0.455, 0.961);   // #2D74F5
    vec3 cyan = vec3(0.133, 0.722, 0.847);   // #22B8D8
    float side = clamp(dot(normalize(N.xy + 1e-4), normalize(vec2(0.6, -0.8))) * 0.5 + 0.5, 0.0, 1.0);
    vec3 rim = mix(blue, cyan, side);
    float rimLight = 0.35 + 0.65 * clamp(dot(N, normalize(vec3(0.55, -0.6, 0.25))) * 0.5 + 0.55, 0.0, 1.0);
    col += rim * fres * (0.38 + 0.32 * rimLight + 0.5 * glow);
    // lower bounce
    col += cyan * 0.10 * pow(clamp(-N.y, 0.0, 1.0), 2.0) * (0.5 + ndv);
    return col;
  }
  vec3 specular(vec3 N, vec3 V) {
    vec3 L = normalize(vec3(-0.5, 0.7, 0.7));
    vec3 H = normalize(L + V);
    float s = pow(clamp(dot(N, H), 0.0, 1.0), 260.0);
    // soft window-like reflection
    vec2 q = (N.xy - vec2(-0.40, 0.50)) * vec2(1.0, 1.6);
    float w = smoothstep(0.5, 0.0, length(q));
    w *= w;
    return vec3(1.0) * (s * 0.06 + w * 0.15);
  }
`;

const BODY_FRAG = /* glsl */ `
  precision highp float;
  varying vec3 vN; varying vec3 vPos; varying vec3 vView;
  uniform float uGlow;
  ${LIGHT_GLSL}
  void main() {
    vec3 N = normalize(vN);
    vec3 V = normalize(vView);
    vec3 col = bodyColor(N, V, uGlow) + specular(N, V);
    col += (hash(gl_FragCoord.xy) - 0.5) / 255.0;
    gl_FragColor = vec4(col, 1.0);
  }
`;

const FACE_FRAG = /* glsl */ `
  precision highp float;
  varying vec3 vN; varying vec3 vPos; varying vec3 vView;
  uniform sampler2D uWhite; uniform sampler2D uGrad; uniform sampler2D uWhiteOver;
  uniform float uSlide; uniform float uBlink; uniform float uGlow; uniform float uSpan;
  ${LIGHT_GLSL}
  vec4 samp(sampler2D t, vec2 uv, float dx) {
    uv.x -= dx;
    uv.y = (uv.y - 0.5) / max(1.0 - uBlink * 0.86, 0.14) + 0.5;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return vec4(0.0);
    return texture2D(t, vec2(uv.x, 1.0 - uv.y));
  }
  void main() {
    if (vPos.z < 0.02) discard;
    vec2 uv = vPos.xy / uSpan + 0.5;
    float d = uSlide * 0.16;
    vec4 w = samp(uWhite, uv, -d);
    vec4 g = samp(uGrad, uv, d);
    vec4 wo = samp(uWhiteOver, uv, -d);
    vec3 N = normalize(vN);
    vec3 V = normalize(vView);
    float ndv = clamp(dot(N, V), 0.0, 1.0);
    vec3 L = normalize(vec3(-0.45, 0.62, 0.65));
    float lit = clamp(dot(N, L) * 0.5 + 0.5, 0.0, 1.0);
    float shade = 0.86 + 0.14 * lit;
    vec3 wc = vec3(0.96, 0.975, 1.0) * shade;
    vec3 gc = g.rgb * (0.9 + 0.2 * lit);
    // composite white, gradient, white-over
    vec3 col = wc * w.a;
    float a = w.a;
    col = gc * g.a + col * (1.0 - g.a);
    a = g.a + a * (1.0 - g.a);
    col = wc * wo.a + col * (1.0 - wo.a);
    a = wo.a + a * (1.0 - wo.a);
    // glow bloom around the links (cheap: reuse alpha at neighbouring taps)
    float halo = 0.0;
    for (int i = 0; i < 8; i++) {
      float ang = float(i) * 0.785398;
      vec2 o = vec2(cos(ang), sin(ang)) * 0.035;
      halo += samp(uWhite, uv + o, -d).a * 0.6 + samp(uGrad, uv + o, d).a;
    }
    halo = clamp(halo / 8.0, 0.0, 1.0);
    vec3 haloCol = vec3(0.25, 0.55, 1.0);
    float haloA = halo * (0.10 + 0.28 * uGlow) * (1.0 - a);
    col = col + haloCol * haloA;
    a = clamp(a + haloA, 0.0, 1.0);
    // let the surface glass sit above the links
    col += specular(N, V) * 0.5 * a;
    // edge fade as it rotates toward the silhouette
    a *= smoothstep(0.02, 0.28, ndv);
    col += uGlow * 0.25 * a * vec3(0.5, 0.8, 1.0);
    if (a < 0.003) discard;
    gl_FragColor = vec4(col, a);
  }
`;

export function createOrbScene(canvas: HTMLCanvasElement): OrbScene | null {
  let renderer: THREE.WebGLRenderer;
  try {
    renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: 'high-performance' });
  } catch {
    return null;
  }
  renderer.setClearColor(0x000000, 0);
  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(30, 1, 0.1, 50);
  camera.position.set(0, 0, 6);

  const scrollGroup = new THREE.Group();
  const lookGroup = new THREE.Group();
  const bodyGroup = new THREE.Group();
  scene.add(scrollGroup);
  scrollGroup.add(lookGroup);
  lookGroup.add(bodyGroup);

  const geo = new THREE.SphereGeometry(1, 96, 64);
  const bodyMat = new THREE.ShaderMaterial({
    vertexShader: COMMON_VERT,
    fragmentShader: BODY_FRAG,
    uniforms: { uGlow: { value: 0 } },
  });
  const body = new THREE.Mesh(geo, bodyMat);
  bodyGroup.add(body);

  const textures = [tex(drawLink('white')), tex(drawLink('grad')), tex(drawLink('whiteOver'))];
  const faceMat = new THREE.ShaderMaterial({
    vertexShader: COMMON_VERT,
    fragmentShader: FACE_FRAG,
    transparent: true,
    depthWrite: false,
    uniforms: {
      uWhite: { value: textures[0] },
      uGrad: { value: textures[1] },
      uWhiteOver: { value: textures[2] },
      uSlide: { value: 0 },
      uBlink: { value: 0 },
      uGlow: { value: 0 },
      uSpan: { value: 1.62 },
    },
  });
  const face = new THREE.Mesh(geo, faceMat);
  face.scale.setScalar(1.004);
  bodyGroup.add(face);

  // The face lives on the look group so it turns with the sphere; the body is rotation-symmetric.
  const api: OrbScene = {
    render(f) {
      scrollGroup.rotation.x = f.scrollPitch;
      lookGroup.rotation.set(f.pitch, f.yaw, 0);
      bodyGroup.scale.setScalar(f.breath);
      bodyGroup.position.set(f.driftX, f.driftY, 0);
      faceMat.uniforms.uSlide.value = f.slide;
      faceMat.uniforms.uBlink.value = f.blink;
      faceMat.uniforms.uGlow.value = f.glow;
      bodyMat.uniforms.uGlow.value = f.glow;
      renderer.render(scene, camera);
    },
    resize(w, h, dpr) {
      renderer.setPixelRatio(Math.min(dpr, 2));
      renderer.setSize(w, h, false);
      camera.aspect = w / h;
      camera.updateProjectionMatrix();
    },
    dispose() {
      geo.dispose();
      bodyMat.dispose();
      faceMat.dispose();
      textures.forEach((t) => t.dispose());
      renderer.dispose();
    },
  };
  return api;
}
