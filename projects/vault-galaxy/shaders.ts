// GLSL for Vault Galaxy. All scene shaders write linear HDR; FINAL_FRAG tone maps.

const NOISE = /* glsl */ `
float h2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), u.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * n2(p);
		p = mat2(1.6, 1.2, -1.2, 1.6) * p;
		a *= 0.5;
	}
	return v / 0.875;
}
float h3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float n3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(h3(i), h3(i + vec3(1.0, 0.0, 0.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 0.0)), h3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(h3(i + vec3(0.0, 0.0, 1.0)), h3(i + vec3(1.0, 0.0, 1.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 1.0)), h3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y),
		f.z);
}
`;

// ---------- sky ----------

export const SKY_VERT = /* glsl */ `
varying vec3 vDir;
void main() {
	vDir = position;
	gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}
`;

// Samples a baked equirect; texels hold sqrt(linear / gain) for precision in the darks.
export const SKY_FRAG = /* glsl */ `
uniform sampler2D uSky;
uniform float uGain;
varying vec3 vDir;
void main() {
	vec3 d = normalize(vDir);
	vec2 uv = vec2(atan(d.z, d.x) * 0.1591549 + 0.5, asin(clamp(d.y, -1.0, 1.0)) * 0.3183099 + 0.5);
	vec3 c = texture2D(uSky, uv).rgb;
	gl_FragColor = vec4(c * c * uGain, 1.0);
}
`;

// ---------- decorative galaxy particles (one draw) ----------

export const GALAXY_VERT = /* glsl */ `
attribute vec3 aColor;
attribute float aSize;
attribute float aPhase;
uniform float uScale;
uniform float uTime;
uniform float uDim;
varying vec3 vColor;
void main() {
	vec4 mv = modelViewMatrix * vec4(position, 1.0);
	float px = aSize * uScale / max(-mv.z, 1.0);
	// Sub-pixel stars keep a 1.6px footprint and lose brightness instead, so they never shimmer.
	float area = min(1.0, px * px / 2.56);
	float tw = 1.0 + 0.4 * step(0.72, aPhase) * sin(uTime * (1.2 + aPhase * 2.6) + aPhase * 40.0);
	gl_PointSize = clamp(px, 1.6, 26.0);
	vColor = aColor * area * tw * uDim;
	gl_Position = projectionMatrix * mv;
}
`;

export const GALAXY_FRAG = /* glsl */ `
varying vec3 vColor;
void main() {
	vec2 uv = gl_PointCoord * 2.0 - 1.0;
	float d2 = dot(uv, uv);
	if (d2 > 1.0) discard;
	gl_FragColor = vec4(vColor * exp(-d2 * 5.0) * (1.0 - d2), 1.0);
}
`;

// ---------- analytic layers ----------

export const PLANE_VERT = /* glsl */ `
varying vec2 vP;
void main() {
	vP = position.xy;
	gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}
`;

export const WORLD_VERT = /* glsl */ `
varying vec2 vW;
void main() {
	vec4 w = modelMatrix * vec4(position, 1.0);
	vW = w.xz;
	gl_Position = projectionMatrix * viewMatrix * w;
}
`;

// Unresolved starlight of the disk: exponential disk, log-spiral arms, dust lanes on the inner edge.
export const DISK_GLOW_FRAG = /* glsl */ `
uniform float uR0;
uniform float uRMax;
uniform float uCot;
uniform float uSinP;
uniform float uPhase;
uniform float uLane;
uniform float uGain;
uniform float uDim;
varying vec2 vW;
${NOISE}
void main() {
	float r = length(vW);
	float th = atan(vW.y, vW.x);
	float phi = th - uPhase - uCot * log(max(r, 1.0) / uR0);
	float seg = 1.5707963;
	float k = floor(phi / seg + 0.5);
	float strength = mod(k, 2.0) < 0.5 ? 1.0 : 0.55;
	float w = 34.0 + 0.07 * r;
	float across = -(phi - k * seg) * r * uSinP;
	float arm = exp(-pow(across / (w * 0.85), 2.0)) * strength;
	float lane = exp(-pow((across + uLane * w) / (w * 0.3), 2.0)) * strength;
	float n = fbm2(vW * 0.011);
	float m = fbm2(vW * 0.04 + 7.0);
	float inner = smoothstep(uR0 * 0.45, uR0 * 1.15, r);
	float edge = 1.0 - smoothstep(uRMax * 0.8, uRMax * 1.25, r);
	float b = exp(-r / 660.0) * (0.1 + 1.3 * arm * inner * (0.45 + 0.9 * n)) * edge;
	b *= 1.0 - 0.6 * lane * inner * smoothstep(0.3, 0.65, m);
	vec3 armCol = mix(vec3(0.62, 0.42, 1.0), vec3(0.32, 0.5, 1.0), smoothstep(600.0, 1500.0, r));
	vec3 col = mix(vec3(1.0, 0.55, 0.32), armCol, smoothstep(260.0, 820.0, r));
	gl_FragColor = vec4(col * b * uGain * uDim, 1.0);
}
`;

// Warm galactic bulge, camera-facing.
export const BULGE_FRAG = /* glsl */ `
uniform float uR;
uniform float uGain;
varying vec2 vP;
void main() {
	float d = length(vP);
	float b = 0.4 * exp(-d / 150.0) + 0.1 * exp(-d / 400.0) + 0.02 * exp(-d / 900.0);
	b *= 1.0 - smoothstep(0.75, 1.0, d / uR);
	vec3 col = mix(vec3(1.0, 0.7, 0.45), vec3(1.0, 0.45, 0.3), smoothstep(0.0, 450.0, d));
	col = mix(col, vec3(0.62, 0.34, 1.0), smoothstep(400.0, 1000.0, d));
	gl_FragColor = vec4(col * b * uGain, 1.0);
}
`;

// ---------- sprite clouds ----------

// Camera-facing textured billboards. Sprites fade when they would fill the view or shrink below a few pixels.
export const NEBULA_VERT = /* glsl */ `
attribute vec3 iPos;
attribute vec3 iColor;
attribute float iSize;
attribute float iRot;
attribute float iCell;
uniform float uScale;
uniform vec2 uRes;
uniform float uDim;
varying vec2 vUv;
varying vec3 vColor;
void main() {
	vUv = vec2(0.0);
	vColor = vec3(0.0);
	vec4 mv = modelViewMatrix * vec4(iPos, 1.0);
	float depth = -mv.z;
	float px = iSize * uScale / max(depth, 1.0);
	float fade = smoothstep(iSize * 0.3, iSize * 1.2, depth) * smoothstep(2.0, 10.0, px) * (1.0 - smoothstep(uRes.y * 0.8, uRes.y * 1.5, px));
	if (fade < 0.002) {
		gl_Position = vec4(0.0, 0.0, 2.0, 1.0);
		return;
	}
	float c = cos(iRot);
	float s = sin(iRot);
	mv.xy += vec2(c * position.x - s * position.y, s * position.x + c * position.y) * iSize * 0.5;
	vec2 cell = vec2(mod(iCell, 2.0), floor(iCell / 2.0)) * 0.5;
	vUv = cell + (position.xy * 0.5 + 0.5) * 0.5;
	vColor = iColor * fade * uDim;
	gl_Position = projectionMatrix * mv;
}
`;

export const NEBULA_FRAG = /* glsl */ `
uniform sampler2D uAtlas;
varying vec2 vUv;
varying vec3 vColor;
void main() {
	gl_FragColor = vec4(vColor * texture2D(uAtlas, vUv).r, 1.0);
}
`;

// Dust lanes: elongated quads lying in the galactic plane, alpha-blended dark.
export const DUST_VERT = /* glsl */ `
attribute vec3 iPos;
attribute float iSize;
attribute float iRot;
attribute float iCell;
attribute float iAlpha;
uniform float uStretch;
uniform float uScale;
varying vec2 vUv;
varying float vA;
void main() {
	float c = cos(iRot);
	float s = sin(iRot);
	vec2 q = position.xy * vec2(uStretch, 1.0) * iSize * 0.5;
	vec3 p = iPos + vec3(c * q.x - s * q.y, 0.0, s * q.x + c * q.y);
	float depth = -(modelViewMatrix * vec4(iPos, 1.0)).z;
	float px = iSize * uScale / max(depth, 1.0);
	vA = iAlpha * smoothstep(iSize * 0.6, iSize * 2.2, depth) * smoothstep(1.5, 6.0, px);
	vec2 cell = vec2(mod(iCell, 2.0), floor(iCell / 2.0)) * 0.5;
	vUv = cell + (position.xy * 0.5 + 0.5) * 0.5;
	gl_Position = projectionMatrix * modelViewMatrix * vec4(p, 1.0);
}
`;

export const DUST_FRAG = /* glsl */ `
uniform sampler2D uAtlas;
uniform vec3 uTint;
varying vec2 vUv;
varying float vA;
void main() {
	gl_FragColor = vec4(uTint, texture2D(uAtlas, vUv).g * vA);
}
`;

// ---------- note stars (instanced billboards) ----------

export const NODE_VERT = /* glsl */ `
attribute vec3 iPos;
attribute vec3 iColor;
attribute float iSize;
attribute float iKind;
attribute float iHi;
attribute float iPhase;
uniform float uScale;
uniform float uTime;
uniform float uFocus;
uniform vec2 uRes;
varying vec2 vUv;
varying vec3 vColor;
varying float vKind;
void main() {
	vec4 mv = modelViewMatrix * vec4(iPos, 1.0);
	float hub = step(0.5, iKind);
	float px = iSize * (1.0 + iHi * 0.7) * uScale / max(-mv.z, 1.0);
	px = clamp(px, mix(2.6, 11.0, hub) * (1.0 + iHi), mix(48.0, 160.0, hub));
	if (iSize <= 0.0) px = 0.0;
	vec4 clip = projectionMatrix * mv;
	clip.xy += position.xy * px / uRes * clip.w;
	float lit = step(0.01, iHi);
	float dim = mix(1.0, 0.16 + 0.84 * lit, uFocus);
	float tw = 0.84 + 0.16 * sin(uTime * (0.9 + iPhase * 1.7) + iPhase * 30.0);
	vUv = position.xy;
	vColor = iColor * dim * tw * (1.0 + iHi * 1.6);
	vKind = hub;
	gl_Position = clip;
}
`;

export const NODE_FRAG = /* glsl */ `
varying vec2 vUv;
varying vec3 vColor;
varying float vKind;
void main() {
	float d2 = dot(vUv, vUv);
	if (d2 > 1.0) discard;
	float core = exp(-d2 * 30.0);
	float halo = exp(-d2 * 6.0) * 0.45 * (1.0 - d2);
	float spikes = vKind * (exp(-abs(vUv.x) * 38.0) + exp(-abs(vUv.y) * 38.0)) * pow(1.0 - sqrt(d2), 2.5) * 0.85;
	vec3 col = vColor * (halo + spikes) + mix(vColor, vec3(1.0), 0.6) * core * 1.8;
	gl_FragColor = vec4(col, 1.0);
}
`;

// ---------- black hole ----------

export const SWARM_VERT = /* glsl */ `
attribute vec3 aColor;
attribute float aSize;
attribute float aSpeed;
uniform float uScale;
uniform float uTime;
varying vec3 vColor;
void main() {
	// position = (radius, height, start angle)
	float ang = position.z + uTime * aSpeed;
	vec3 p = vec3(cos(ang) * position.x, position.y, -sin(ang) * position.x);
	vec4 mv = modelViewMatrix * vec4(p, 1.0);
	float px = aSize * uScale / max(-mv.z, 1.0);
	gl_PointSize = clamp(px, 1.2, 12.0);
	vColor = aColor * min(1.0, px * px / 1.44);
	gl_Position = projectionMatrix * mv;
}
`;

export const SPARK_FRAG = /* glsl */ `
varying vec3 vColor;
void main() {
	vec2 uv = gl_PointCoord * 2.0 - 1.0;
	float d2 = dot(uv, uv);
	if (d2 > 1.0) discard;
	gl_FragColor = vec4(vColor * (exp(-d2 * 12.0) * 1.3 + exp(-d2 * 4.0) * 0.25 * (1.0 - d2)), 1.0);
}
`;

// Accretion disk in its own plane (RingGeometry, XY). Keplerian streaks use a two-phase
// flow-map crossfade so the differential rotation never winds up; relativistic beaming
// brightens and blue-shifts the side moving toward the camera.
export const ACCRETION_FRAG = /* glsl */ `
uniform float uTime;
uniform float uInner;
uniform float uOuter;
uniform float uGain;
uniform float uBoost;
uniform vec3 uCam;
varying vec2 vP;
${NOISE}
float streaks(float a, float r) {
	vec2 q = vec2(cos(a), sin(a));
	float s = 0.55 * n3(vec3(q * 1.7, r * 0.16));
	s += 0.3 * n3(vec3(q * 4.0, r * 0.45 + 11.0));
	s += 0.15 * n3(vec3(q * 9.0, r * 1.1 + 23.0));
	return s;
}
void main() {
	float r = length(vP);
	float t = clamp((r - uInner) / (uOuter - uInner), 0.0, 1.0);
	float a = atan(vP.y, vP.x);
	float omega = 1.5 * pow(uInner / r, 1.5);
	float period = 7.0;
	float p1 = fract(uTime / period);
	float p2 = fract(uTime / period + 0.5);
	float w1 = 1.0 - abs(2.0 * p1 - 1.0);
	float s = streaks(a - omega * p1 * period, r) * w1 + streaks(a - omega * p2 * period + 1.9, r) * (1.0 - w1);
	s = smoothstep(0.25, 0.85, s);

	vec3 v = normalize(uCam - vec3(vP, 0.0));
	vec3 tang = normalize(vec3(-vP.y, vP.x, 0.0));
	float beta = 0.55 * sqrt(uInner / r);
	float D = 1.0 / (1.0 - beta * dot(tang, v));
	float beam = clamp(D * D * D, 0.12, 6.0);
	float shift = clamp(D - 1.0, -0.5, 0.9);

	vec3 col = mix(vec3(1.0, 0.86, 1.0), vec3(0.95, 0.32, 0.92), smoothstep(0.0, 0.22, t));
	col = mix(col, vec3(0.42, 0.22, 1.0), smoothstep(0.3, 1.0, t));
	col = mix(col, vec3(0.8, 0.88, 1.0), max(shift, 0.0) * 0.6);
	col = mix(col, vec3(1.0, 0.32, 0.45), max(-shift, 0.0) * 0.7);
	float edges = smoothstep(0.0, 0.035, t) * (1.0 - smoothstep(0.82, 1.0, t));
	float fall = pow(1.0 - t, 1.5) * (1.0 + 2.2 * exp(-t * 10.0));
	float b = edges * fall * (0.18 + 1.5 * s) * beam;
	gl_FragColor = vec4(col * b * uGain * (1.0 + 0.4 * uBoost), 1.0);
}
`;

// Camera-facing: the far side of the disk lensed over the top and under the shadow, plus soft glow.
export const ARC_FRAG = /* glsl */ `
uniform float uTime;
uniform float uH;
uniform float uR;
uniform float uBoost;
varying vec2 vP;
${NOISE}
void main() {
	float d = length(vP);
	float a = atan(vP.y, vP.x);
	float sa = sin(a);
	float top = smoothstep(-0.25, 0.7, sa);
	float bottom = smoothstep(-0.25, 0.7, -sa) * 0.5;
	float rad = uH * (1.16 + 0.08 * abs(cos(a)) + 0.14 * top);
	float width = uH * (0.05 + 0.09 * top + 0.03 * bottom);
	float band = exp(-pow((d - rad) / width, 2.0)) * (top + bottom + 0.12);
	vec2 q = vec2(cos(a - uTime * 0.35), sin(a - uTime * 0.35));
	float st = 0.35 + 1.1 * smoothstep(0.3, 0.8, n3(vec3(q * 3.5, d * 0.25)));
	float beam = 1.0 - 0.55 * cos(a);
	float glow = exp(-max(d - uH, 0.0) / (uH * 0.5)) * 0.12 + exp(-d / (uH * 2.6)) * 0.05;
	vec3 hot = mix(vec3(1.0, 0.78, 1.0), vec3(0.85, 0.35, 1.0), smoothstep(0.1, 0.5, (d - uH) / uH));
	vec3 col = hot * band * st * beam * 0.85 + vec3(0.5, 0.25, 1.0) * glow;
	float edge = 1.0 - smoothstep(0.7, 1.0, d / uR);
	float inside = smoothstep(uH * 0.98, uH * 1.04, d);
	gl_FragColor = vec4(col * edge * inside * (1.0 + 0.5 * uBoost), 1.0);
}
`;

// Thin photon ring right at the shadow edge.
export const RING_FRAG = /* glsl */ `
uniform float uTime;
uniform float uH;
uniform float uBoost;
varying vec2 vP;
void main() {
	float d = length(vP);
	float a = atan(vP.y, vP.x);
	float ring = exp(-pow((d - uH * 1.035) / (uH * 0.022), 2.0));
	float flicker = 0.88 + 0.12 * sin(a * 3.0 + uTime * 1.3);
	float beam = 1.0 - 0.45 * cos(a);
	vec3 col = mix(vec3(0.85, 0.55, 1.0), vec3(1.0, 0.96, 1.0), ring * ring);
	gl_FragColor = vec4(col * ring * flicker * beam * 2.6 * (1.0 + 0.5 * uBoost), 1.0);
}
`;

// ---------- post ----------

export const FINAL_VERT = /* glsl */ `
varying vec2 vUv;
void main() {
	vUv = uv;
	gl_Position = vec4(position.xy, 0.0, 1.0);
}
`;

// Screen-space point-mass lens around the black hole, chromatic aberration, black-hole layer,
// masked bloom, ACES filmic tone mapping, vignette, sRGB encode and dither.
export const FINAL_FRAG = /* glsl */ `
uniform sampler2D tScene;
uniform sampler2D tHole;
uniform sampler2D tBloom;
uniform vec2 uRes;
uniform vec2 uHoleC;
uniform float uHoleR;
uniform float uExposure;
uniform float uBloom;
uniform float uCA;
uniform float uVignette;
uniform float uTime;
varying vec2 vUv;

vec3 rrtOdt(vec3 v) {
	vec3 a = v * (v + 0.0245786) - 0.000090537;
	vec3 b = v * (0.983729 * v + 0.4329510) + 0.238081;
	return a / b;
}
vec3 aces(vec3 c) {
	const mat3 inM = mat3(0.59719, 0.07600, 0.02840, 0.35458, 0.90834, 0.13383, 0.04823, 0.01566, 0.83777);
	const mat3 outM = mat3(1.60475, -0.10208, -0.00327, -0.53108, 1.10813, -0.07276, -0.07367, -0.00605, 1.07602);
	c = inM * (c / 0.6);
	c = rrtOdt(c);
	return clamp(outM * c, 0.0, 1.0);
}
vec3 toSrgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}
float dither(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + uTime) * 43758.5453);
}
void main() {
	vec2 frag = vUv * uRes;
	vec2 uv = vUv;
	float shadow = 0.0;
	float secondary = 1.0;
	float einstein = 0.0;
	float bloomMask = 1.0;
	if (uHoleR > 0.5) {
		vec2 dp = frag - uHoleC;
		float d = max(length(dp), 1e-3);
		float re = uHoleR * 1.75;
		float reach = 1.0 - smoothstep(uHoleR * 9.0, uHoleR * 18.0, d);
		uv = (frag - dp / d * (re * re / d) * reach) / uRes;
		shadow = 1.0 - smoothstep(uHoleR * 0.97, uHoleR * 1.03, d);
		// Inside the Einstein ring we see the demagnified, mirrored image of the far side.
		secondary = mix(0.4, 1.0, smoothstep(re * 0.92, re * 1.04, d));
		einstein = exp(-pow((d - re) / (uHoleR * 0.05), 2.0)) + 0.35 * exp(-pow((d - re) / (uHoleR * 0.25), 2.0));
		bloomMask = smoothstep(uHoleR * 0.9, uHoleR * 1.3, d);
	}
	vec2 rc = vUv - 0.5;
	vec2 ca = rc * dot(rc, rc) * uCA;
	vec3 scene = vec3(texture2D(tScene, uv + ca).r, texture2D(tScene, uv).g, texture2D(tScene, uv - ca).b);
	vec3 col = scene * (1.0 - shadow) * secondary;
	col += vec3(0.72, 0.55, 1.0) * einstein * 0.3 * (1.0 - shadow);
	col += texture2D(tHole, vUv).rgb;
	col += texture2D(tBloom, vUv).rgb * uBloom * bloomMask;
	col = aces(col * uExposure);
	vec2 vg = rc * vec2(uRes.x / uRes.y, 1.0);
	col *= 1.0 - uVignette * smoothstep(0.35, 1.1, length(vg));
	col = toSrgb(col);
	col += (dither(frag) - 0.5) / 255.0;
	gl_FragColor = vec4(col, 1.0);
}
`;
