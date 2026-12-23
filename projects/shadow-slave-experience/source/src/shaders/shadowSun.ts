export const shadowSunVertex = /* glsl */ `
varying vec2 vUv;
varying float vUpY; // un-spun height in uv units (-1..1), so the crimson climbs upward
void main() {
  vUv = uv;
  vUpY = (modelMatrix * vec4(position, 0.0)).y / length(modelMatrix[1].xyz) / 1.6;
  gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
}
`

// Transparent black sun: normal alpha blending, so the disc and corona darken the fog behind them.
// Colors are display-space (no colorspace/tonemapping chunks), matching DESIGN.md hex.
export const shadowSunFragment = /* glsl */ `
uniform float uTime;
uniform float uAwaken; // birth 0..1: drives all opacity and rim intensity
uniform float uCrimson; // Awakening climb 0..1: crimson line rises from below the disc
uniform float uRimRed;  // 0 = steel rim (Core), 1 = whole rim crimson (beats 8-9)
varying vec2 vUv;
varying float vUpY;

void main() {
  vec2 p = vUv * 2.0 - 1.0;
  float r = length(p);
  if (r > 0.99 || uAwaken <= 0.002) discard;
  float a = atan(p.y, p.x);

  // Rim turbulence: integer angular frequencies keep it seamless at atan's wrap
  float t = uTime;
  float turb =
      sin(a * 3.0 + t * 0.7) * 0.5
    + sin(a * 7.0 - t * 1.1) * 0.3
    + sin(a * 13.0 + t * 1.9) * 0.2;
  float edge = 0.42 + turb * 0.012;

  float disc = 1.0 - smoothstep(edge - 0.01, edge + 0.006, r);
  float d = abs(r - edge);
  float rimLine = exp(-d * d / 0.00018);                     // thin cold edge
  float rimHalo = exp(-(r - edge) * 18.0) * step(edge, r);
  float flicker = 0.85 + 0.15 * sin(a * 5.0 - t * 2.3 + turb * 2.0);
  float rimI = (rimLine + rimHalo * 0.35) * flicker;

  // Dark corona: falloff beyond the rim that dims the fog
  float corona = (1.0 - smoothstep(edge, 0.98, r)) * (1.0 - disc);

  vec3 voidCol = vec3(0.039, 0.039, 0.047);   // #0A0A0C
  vec3 rimCold = vec3(0.431, 0.478, 0.541);   // #6E7A8A
  vec3 rimCrim = vec3(0.545, 0.102, 0.102);   // --rim-crimson #8B1A1A (beats 8-9)
  // Cold rim drains to grey while crimson climbs past the top of the disc (edge ~0.42)
  rimCold = mix(rimCold, vec3(dot(rimCold, vec3(0.2126, 0.7152, 0.0722))), uCrimson);
  float line = mix(-0.6, 0.9, uCrimson);
  float crim = (1.0 - smoothstep(line - 0.3, line, vUpY)) * smoothstep(0.0, 0.15, uCrimson);
  vec3 rimCol = mix(rimCold, rimCrim, max(crim, uRimRed));

  float rimA = clamp(rimI, 0.0, 1.0) * uAwaken;
  vec3 col = mix(voidCol * 0.6, rimCol, rimA);
  float alpha = max(max(disc * 0.92, corona * corona * 0.6) * uAwaken, rimA);

  gl_FragColor = vec4(col, clamp(alpha, 0.0, 0.96));
}
`
