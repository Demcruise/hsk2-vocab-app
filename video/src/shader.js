export const VERT = `
attribute vec2 p;
varying vec2 v;
void main() { v = vec2(p.x + 1.0, 1.0 - p.y) * vec2(640.0, 360.0); gl_Position = vec4(p, 0.0, 1.0); }`;

// Works in 1280x720 picture pixels, y down. Heads are bent, not cut out, so no edges show.
export const FRAG = `
precision highp float;
varying vec2 v;
uniform sampler2D base, small, wide, blink, worry, raise, write;
uniform vec3 cam;
uniform vec2 headMei, headLin;
uniform float mouthMei, mouthLin, blinkMei, blinkLin, time;
uniform float worry_, raise_, write_;

float area(vec2 p, vec2 c, vec2 r, float soft) { return 1.0 - smoothstep(1.0 - soft, 1.0, length((p - c) / r)); }

vec2 turn(vec2 p, vec2 pivot, vec2 h, float w) {
  float s = sin(h.x), c = cos(h.x);
  vec2 d = p - pivot;
  return (vec2(c * d.x + s * d.y, -s * d.x + c * d.y) - d - vec2(0.0, h.y)) * w;
}

void main() {
  vec2 p = cam.xy + (v - vec2(640.0, 360.0)) / cam.z;
  vec2 o = p;
  p += turn(o, vec2(425.0, 430.0), headMei, area(o, vec2(425.0, 235.0), vec2(200.0, 260.0), 0.55));
  p += turn(o, vec2(805.0, 410.0), headLin, area(o, vec2(805.0, 290.0), vec2(215.0, 205.0), 0.5));
  float b = sin(time * 1.9);
  p.y += 1.3 * b * area(o, vec2(420.0, 520.0), vec2(170.0, 130.0), 0.9);
  p.y += 1.5 * sin(time * 1.7 + 1.0) * area(o, vec2(800.0, 500.0), vec2(230.0, 150.0), 0.9);
  p += write_ * vec2(1.6 * sin(time * 9.0), 1.1 * sin(time * 13.0)) * area(o, vec2(455.0, 590.0), vec2(75.0, 70.0), 0.8);
  vec2 q = p / vec2(1280.0, 720.0);

  vec3 c = texture2D(base, q).rgb;
  c = mix(c, texture2D(write, q).rgb, write_ * (1.0 - smoothstep(598.0, 610.0, p.x)));
  c = mix(c, texture2D(raise, q).rgb, raise_ * smoothstep(598.0, 610.0, p.x));
  c = mix(c, texture2D(worry, q).rgb, worry_ * area(p, vec2(818.0, 285.0), vec2(122.0, 118.0), 0.35));
  c = mix(c, texture2D(blink, q).rgb, blinkMei * area(p, vec2(455.0, 322.0), vec2(120.0, 62.0), 0.3));
  c = mix(c, texture2D(blink, q).rgb, blinkLin * area(p, vec2(823.0, 257.0), vec2(115.0, 52.0), 0.3));
  float m = area(p, vec2(468.0, 386.0), vec2(62.0, 44.0), 0.4);
  c = mix(c, texture2D(small, q).rgb, m * step(0.5, mouthMei) * step(mouthMei, 1.5));
  c = mix(c, texture2D(wide, q).rgb, m * step(1.5, mouthMei));
  m = area(p, vec2(812.0, 330.0), vec2(88.0, 58.0), 0.4);
  c = mix(c, texture2D(small, q).rgb, m * step(0.5, mouthLin) * step(mouthLin, 1.5));
  c = mix(c, texture2D(wide, q).rgb, m * step(1.5, mouthLin));
  gl_FragColor = vec4(c, 1.0);
}`;
