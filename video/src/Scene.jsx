import {useEffect, useLayoutEffect, useRef, useState} from "react";
import {AbsoluteFill, Html5Audio, continueRender, delayRender, staticFile, useCurrentFrame} from "remotion";
import {FRAG, VERT} from "./shader.js";

// One picture per pose, all drawn from the same base picture so they line up.
const PICS = ["base", "small", "wide", "blink", "worry", "raise", "write"];
// Camera: centre x, centre y, zoom, in 1280x720 picture pixels.
const SHOTS = {wide: [640, 360, 1.02], two: [620, 345, 1.22], mei: [377, 278, 1.7], lin: [895, 320, 1.7]};

const clamp = (v) => Math.min(1, Math.max(0, v));
// Blink every 2.6 to 4.4 s, 3 frames long. Half-closed frames would look see-through. Fixed pattern, so every render is the same.
const blink = (f, seed) => {
  let at = 30 + seed * 17;
  for (let i = 0; at <= f; i++) {
    if (f < at + 3) return 1;
    at += 62 + ((i * 37 + seed * 23) % 44);
  }
  return 0;
};

const state = (lines, timing, frame) => {
  const {times, mouth, fps} = timing;
  const t = frame / fps;
  // A line's picture starts in the middle of the pause before it.
  const starts = times.map((s, i) => (i ? (times[i - 1][1] + s[0]) / 2 : 0));
  let i = starts.length - 1;
  while (starts[i] > t) i--;
  const line = lines[i];
  let first = i;
  while (first && lines[first - 1].shot === line.shot) first--;
  let last = i;
  while (last < lines.length - 1 && lines[last + 1].shot === line.shot) last++;
  const end = last < lines.length - 1 ? starts[last + 1] : timing.frames / fps;
  const [x, y, z] = SHOTS[line.shot];
  const push = 1 + 0.035 * ((t - starts[first]) / (end - starts[first]));
  const talking = t >= times[i][0] - 0.02 && t <= times[i][1] + 0.05;
  const near = mouth.slice(Math.max(0, frame - 3), frame + 4);
  const voice = talking ? near.reduce((a, b) => a + b, 0) / near.length / 2 : 0;
  const head = (who, phase) => {
    const speaks = line.who === who;
    const nod = !speaks && i > 0 ? Math.sin(clamp((t - times[i][1] + 0.35) / 0.7) * Math.PI) : 0;
    return [
      0.008 * Math.sin(t * 0.9 + phase) + (speaks ? 0.012 * voice * Math.sin(t * 5.1 + phase) : 0),
      1.2 * Math.sin(t * 1.3 + phase) + (speaks ? 2.6 * voice * Math.sin(t * 7.3) : 0) + 3.5 * nod,
    ];
  };
  // Poses only differ in the face when the shot stays the same, so they may fade there.
  const pose = (who, name) => {
    if (line[who] !== name) return i > first && lines[i - 1][who] === name ? 1 - clamp((t - starts[i]) / 0.35) : 0;
    return i > first && lines[i - 1][who] !== name ? clamp((t - starts[i]) / 0.35) : 1;
  };
  const shape = talking ? mouth[frame] || 0 : 0;
  return {
    cam: [x, y, z * push],
    headMei: head("mei", 0),
    headLin: head("lin", 2.1),
    mouthMei: line.who === "mei" ? shape : 0,
    mouthLin: line.who === "lin" ? shape : 0,
    blinkMei: line.mei === "write" ? 0 : blink(frame, 1),
    blinkLin: blink(frame, 4),
    worry_: pose("lin", "worry"),
    raise_: pose("lin", "raise"),
    write_: pose("mei", "write"),
    time: t,
  };
};

const setup = (canvas, images) => {
  const gl = canvas.getContext("webgl", {preserveDrawingBuffer: true});
  if (!gl) throw new Error("WebGL is not available, render with --gl=angle");
  const prog = gl.createProgram();
  for (const [type, src] of [[gl.VERTEX_SHADER, VERT], [gl.FRAGMENT_SHADER, FRAG]]) {
    const s = gl.createShader(type);
    gl.shaderSource(s, src);
    gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s));
    gl.attachShader(prog, s);
  }
  gl.linkProgram(prog);
  gl.useProgram(prog);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0);
  gl.bindAttribLocation(prog, 0, "p");
  gl.vertexAttribPointer(gl.getAttribLocation(prog, "p"), 2, gl.FLOAT, false, 0, 0);
  images.forEach((img, i) => {
    gl.activeTexture(gl.TEXTURE0 + i);
    gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, img);
    for (const k of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, k, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.uniform1i(gl.getUniformLocation(prog, PICS[i]), i);
  });
  return (s) => {
    for (const [k, v] of Object.entries(s)) {
      const at = gl.getUniformLocation(prog, k);
      if (Array.isArray(v)) gl[`uniform${v.length}f`](at, ...v);
      else gl.uniform1f(at, v);
    }
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  };
};

export const Scene = ({scene, timing}) => {
  const frame = useCurrentFrame();
  const canvas = useRef(null);
  const [handle] = useState(() => delayRender("Loading pictures"));
  const [ready, setReady] = useState(null);

  useEffect(() => {
    const picture = async (name) => {
      const img = new Image();
      img.src = staticFile(`${scene}/${name}.jpg`);
      await img.decode();
      return img;
    };
    (async () => {
      const {lines} = await import(`../scenes/${scene}.json`);
      const draw = setup(canvas.current, await Promise.all(PICS.map(picture)));
      setReady({draw, lines});
    })();
  }, [scene]);

  useLayoutEffect(() => {
    if (!ready) return;
    ready.draw(state(ready.lines, timing, frame));
    continueRender(handle);
  }, [ready, frame, timing, handle]);

  return (
    <AbsoluteFill>
      <canvas ref={canvas} width={1280} height={720} />
      <Html5Audio src={staticFile(`${scene}/voice.wav`)} />
    </AbsoluteFill>
  );
};
