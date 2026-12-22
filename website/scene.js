// The front page's bar shelf in three.js: glass bottles on a board, lit by a fire behind you.
// The buttons in the page decide the layout. One world unit is one CSS pixel at z = 0, so
// each bottle stands exactly where its button is, however the shelf wraps.
//
// vendor/three.js is three 0.188.0 cut down with esbuild to what's imported here. To add a
// class, rebuild it from a file that re-exports the names below from "three":
//   esbuild entry.js --bundle --minify --format=esm --outfile=website/vendor/three.js
import {
  AdditiveBlending, BoxGeometry, BufferAttribute, BufferGeometry, CanvasTexture, Color, ColorManagement,
  CylinderGeometry, DoubleSide, Group, LatheGeometry, LinearSRGBColorSpace, Mesh, PerspectiveCamera,
  PlaneGeometry, Points, Scene, ShaderMaterial, Vector2, WebGLRenderer,
} from "./vendor/three.js";

ColorManagement.enabled = false; // the shaders below work in plain sRGB, like the CSS

// Outlines from the base up, as [radius, height] with the bottle 1 high.
const PROFILES = {
  round: [[0, 0], [.17, 0], [.2, .02], [.2, .46], [.185, .57], [.12, .67], [.058, .74], [.05, .8], [.05, .94], [.064, .945], [.064, 1]],
  tall: [[0, 0], [.14, 0], [.165, .015], [.165, .58], [.15, .65], [.075, .72], [.052, .77], [.05, .94], [.063, .945], [.063, 1]],
  square: [[0, 0], [.16, 0], [.185, .02], [.185, .62], [.17, .68], [.075, .71], [.058, .74], [.058, .9], [.078, .905], [.078, .97]],
  wine: [[0, 0], [.12, 0], [.145, .015], [.145, .52], [.13, .6], [.062, .7], [.046, .76], [.044, .95], [.055, .955], [.055, 1.02]],
  dropper: [[0, 0], [.12, 0], [.14, .015], [.14, .4], [.125, .47], [.06, .52], [.05, .55], [.05, .64], [.066, .645], [.066, .7]],
};
const FILL = { round: .56, tall: .63, square: .66, wine: .6, dropper: .45 }; // a full bottle's level
const LABEL = { round: [.12, .42], tall: [.14, .5], square: [.16, .5], wine: [.12, .44], dropper: [.08, .36] };
const PAPERS = [["#efe3cc", "#7a2630"], ["#7a2630", "#f2e0c0"], ["#23302f", "#d9c08a"], ["#d2ae6a", "#2a1a10"]];

const VERTEX = `
  uniform vec2 uSize;
  varying vec3 vN, vP, vL; varying vec2 vUv; varying float vX;
  void main() {
    vUv = uv; vL = position; vN = normalMatrix * normal;
    vX = (mat3(modelMatrix) * position).x / uSize.x; // across the vessel as you see it, whichever way it's turned
    vec4 p = modelViewMatrix * vec4(position, 1.); vP = p.xyz;
    gl_Position = projectionMatrix * p;
  }`;
// What glass and brass reflect: two tall windows to the sides and the fire low in front.
const ROOM = `
  varying vec3 vN, vP, vL; varying vec2 vUv; varying float vX;
  uniform float uTime;
  vec3 room(vec3 r) {
    float left = smoothstep(.46, .54, -r.x) * smoothstep(.86, .74, -r.x) * smoothstep(-.55, -.1, r.y) * smoothstep(.75, .45, r.y);
    float right = smoothstep(.72, .78, r.x) * smoothstep(.94, .88, r.x);
    float fire = smoothstep(.1, -.9, r.y) * (.8 + .2 * sin(uTime * 7. + sin(uTime * 3.1) * 2.));
    return vec3(1., .93, .8) * left * .75 + vec3(.95, .6, .32) * right * .45 + vec3(1., .42, .14) * fire * .55;
  }`;

const uTime = { value: 0 };
const material = (fragmentShader, uniforms = {}, more = {}) => new ShaderMaterial({
  vertexShader: VERTEX, fragmentShader: ROOM + fragmentShader,
  uniforms: { uTime, uSize: { value: new Vector2(1, 1) }, ...uniforms }, ...more,
});

const glassMaterial = (uOn) => material(`
  uniform float uOn;
  void main() {
    vec3 v = normalize(-vP), n = normalize(vN) * (gl_FrontFacing ? 1. : -1.);
    float rim = pow(1. - abs(dot(n, v)), 2.4);
    vec3 c = mix(vec3(.5, .48, .46), vec3(1., .82, .55), uOn) * rim * mix(.42, .75, uOn) + vec3(.02);
    c += room(reflect(-v, n)) * mix(.3, .8, uOn) * (gl_FrontFacing ? 1. : .35);
    gl_FragColor = vec4(c, 1.);
  }`, { uOn }, { blending: AdditiveBlending, transparent: true, depthWrite: false, side: DoubleSide });

// Front faces are the drink's body. Above the level they're cut away, so what shows there is
// the inside of the far wall, coloured flat: that reads as the liquid's surface.
const liquidMaterial = (u) => material(`
  uniform vec3 uColor; uniform float uLevel, uTilt, uChop, uClear;
  void main() {
    float top = uLevel + uTilt * vX + uChop * sin(vX * 34. + uTime * 17.) * .012;
    if (vL.y > top || uLevel < .012) discard;
    vec3 v = normalize(-vP);
    float facing = abs(dot(normalize(vN), v));
    vec3 c;
    if (gl_FrontFacing) {
      c = uColor * (.3 + .72 * pow(facing, 1.6));
      c += uColor * vec3(1.1, .7, .4) * smoothstep(.45, .0, vL.y) * .32 * facing; // firelight through the base
      c += uColor * smoothstep(.022, .0, top - vL.y) * .55;
    } else c = uColor * 1.25;
    gl_FragColor = vec4(c, uClear);
  }`, u, { side: DoubleSide, transparent: true });

const labelMaterial = (map, uOn) => material(`
  uniform sampler2D uMap; uniform float uOn;
  void main() {
    vec3 n = normalize(vN);
    float light = .3 + .75 * clamp(dot(n, normalize(vec3(-.45, .25, .85))), 0., 1.);
    vec3 c = texture2D(uMap, vUv).rgb * light;
    c = mix(vec3(dot(c, vec3(.33))) * vec3(.42, .38, .35), c * vec3(1.05, .97, .86), uOn);
    gl_FragColor = vec4(c, 1.);
  }`, { uMap: { value: map }, uOn }, { transparent: true }); // transparent only to be drawn after the glow, not under it

const brassMaterial = () => material(`
  void main() {
    vec3 v = normalize(-vP), n = normalize(vN), r = reflect(-v, n);
    vec3 c = vec3(.78, .6, .33) * (.12 + .62 * clamp(dot(n, normalize(vec3(-.5, .5, .8))), 0., 1.));
    c += vec3(1., .8, .5) * room(r) * .55 + vec3(.5, .36, .16) * smoothstep(.2, 1., r.y) * .35;
    gl_FragColor = vec4(c, 1.);
  }`);

const boardMaterial = () => material(`
  void main() {
    float grain = sin(vL.x * .05 + sin(vL.x * .013) * 3. + vL.y * 1.7) * .5 + .5;
    vec3 c = mix(vec3(.2, .115, .07), vec3(.29, .17, .1), grain);
    c = mix(c, vec3(.72, .54, .3), smoothstep(3., 4., vL.y) * .8); // brass lip
    c *= .75 + .25 * cos(vUv.x * 6.283 - 3.1416);
    gl_FragColor = vec4(c, 1.);
  }`);

const glowMaterial = (uColor, uOn) => material(`
  uniform vec3 uColor; uniform float uOn;
  void main() {
    float d = length((vUv - .5) * vec2(2., 2.));
    gl_FragColor = vec4(uColor * pow(max(0., 1. - d), 2.2) * uOn * .62, 1.);
  }`, { uColor, uOn }, { blending: AdditiveBlending, transparent: true, depthWrite: false, depthTest: false });

const streamMaterial = (uColor) => material(`
  uniform vec3 uColor;
  void main() {
    float across = abs(normalize(vN).z);
    float wobble = .85 + .15 * sin(vL.y * 40. + uTime * 60.);
    gl_FragColor = vec4(uColor * (.55 + .75 * pow(across, 3.)) * wobble, .92);
  }`, { uColor }, { transparent: true });

function smooth(points) {
  for (let pass = 0; pass < 2; pass++) {
    points = [points[0], ...points.slice(1).flatMap((b, i) => {
      const a = points[i], at = (t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
      return [at(.25), at(.75)];
    }), points.at(-1)];
  }
  return points;
}

/** Pushes a lathe's round body out towards a square one, leaving the neck round. */
function squareOff(geometry) {
  const p = geometry.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i), y = p.getY(i), z = p.getZ(i);
    const amount = Math.min(1, Math.max(0, (.7 - y) / .06));
    const a = Math.atan2(z, x);
    const k = 1 + amount * ((Math.abs(Math.cos(a)) ** 6 + Math.abs(Math.sin(a)) ** 6) ** (-1 / 6) - 1);
    p.setX(i, x * k); p.setZ(i, z * k);
  }
  geometry.computeVertexNormals();
  return geometry;
}

function vessel(profile, square, inset = 0) {
  const points = smooth(profile).map(([r, y]) => new Vector2(Math.max(0, r - inset), y + (y < .02 ? inset : 0)));
  const geometry = new LatheGeometry(points, square ? 64 : 48);
  return square ? squareOff(geometry) : geometry;
}

function labelTexture(name, [paper, ink]) {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = 256;
  const c = canvas.getContext("2d");
  c.fillStyle = paper; c.fillRect(0, 0, 256, 256);
  c.strokeStyle = c.fillStyle = ink;
  c.lineWidth = 5; c.strokeRect(14, 14, 228, 228);
  c.lineWidth = 7; c.lineCap = "square";
  c.beginPath(); // the rune
  for (const [x1, y1, x2, y2] of [[128, 40, 128, 112], [128, 78, 98, 43], [128, 78, 158, 43]]) { c.moveTo(x1, y1); c.lineTo(x2, y2); }
  c.stroke();
  const lines = name.split(" ");
  let size = 60;
  do c.font = `600 ${size -= 2}px Fraunces, Georgia, serif`; while (lines.some((l) => c.measureText(l).width > 200));
  c.textAlign = "center"; c.textBaseline = "middle";
  lines.forEach((line, i) => c.fillText(line, 128, 176 + (i - (lines.length - 1) / 2) * size * 1.02));
  const texture = new CanvasTexture(canvas);
  texture.anisotropy = 8;
  return texture;
}

const ease = (t) => 1 - (1 - t) ** 3;
const span = (t, from, to) => Math.min(1, Math.max(0, (t - from) / (to - from)));
/** Moves a sprung value towards `to`. `s` is { x, v }. */
function spring(s, to, stiffness, damping, dt) {
  s.v += ((to - s.x) * stiffness - s.v * damping) * dt;
  s.x += s.v * dt;
}

/**
 * Starts the scene. `bottles` are { label, shape, color, clear, owned }, in step with `stands`,
 * the elements they stand on. Returns { landed, set(i, owned), drinks(share, color) }.
 */
export function start({ host, canvas, stands, mark, bottles, still }) {
  const renderer = new WebGLRenderer({ canvas, antialias: true, powerPreference: "high-performance" });
  renderer.outputColorSpace = LinearSRGBColorSpace;
  const scene = new Scene();
  const camera = new PerspectiveCamera(24, 1, 100, 9000);

  // --- The dark room, warm near the shelf ---
  const wall = new Mesh(new PlaneGeometry(2, 2), new ShaderMaterial({
    depthWrite: false, depthTest: false,
    uniforms: { uTime, uShelf: { value: .3 }, uAspect: { value: 1 } },
    vertexShader: "varying vec2 vUv; void main() { vUv = uv; gl_Position = vec4(position.xy, 1., 1.); }",
    fragmentShader: `
      varying vec2 vUv; uniform float uTime, uShelf, uAspect;
      float hash(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
      void main() {
        float flicker = .88 + .07 * sin(uTime * 6.3 + sin(uTime * 2.7) * 2.) + .05 * sin(uTime * 11.7);
        vec2 p = (vUv - vec2(.5, uShelf)) * vec2(min(uAspect, 1.5) * .8, 1.);
        float glow = exp(-dot(p, p) * 5.5) * flicker;
        vec3 c = vec3(.078, .067, .059) + vec3(.27, .085, .035) * glow;
        c = mix(vec3(.078, .067, .059), c, smoothstep(0., .14, vUv.y));
        gl_FragColor = vec4(c + (hash(gl_FragCoord.xy) - .5) / 255., 1.);
      }`,
  }));
  wall.frustumCulled = false;
  wall.renderOrder = -10;
  scene.add(wall);

  // --- Bottles ---
  const bottle = (spec, i) => {
    const { shape } = spec, square = shape === "square";
    const color = new Color(spec.color);
    const on = { value: spec.owned && still ? 1 : 0 };
    const size = { value: new Vector2(1, 1) };
    const liquid = { uSize: size, uColor: { value: color }, uLevel: { value: spec.owned && still ? FILL[shape] : 0 }, uTilt: { value: 0 }, uChop: { value: 0 }, uClear: { value: spec.clear ? .42 : .94 } };
    const group = new Group();
    const add = (geometry, mat, order, parent = group) => {
      const mesh = new Mesh(geometry, mat);
      mesh.renderOrder = order;
      parent.add(mesh);
      return mesh;
    };
    add(vessel(PROFILES[shape], square, .012), liquidMaterial(liquid), 2);
    add(vessel(PROFILES[shape], square), glassMaterial(on), 4);
    const [low, high] = LABEL[shape];
    const radius = Math.max(...PROFILES[shape].map(([r]) => r)) * (square ? 1.012 : 1.02);
    const arc = square ? 1.5 : 1.9;
    const paper = new CylinderGeometry(radius, radius, high - low, 24, 6, true, -arc / 2, arc).translate(0, (low + high) / 2, 0);
    add(square ? squareOff(paper) : paper, labelMaterial(labelTexture(spec.label, PAPERS[i % PAPERS.length]), on), 3);
    const glow = add(new PlaneGeometry(1, 1), glowMaterial({ value: color }, on), 0, scene);
    const stream = add(new CylinderGeometry(.013, .009, 1, 10).translate(0, .5, 0), streamMaterial({ value: color }), 1, scene);
    stream.visible = false;
    scene.add(group);
    return {
      ...spec, group, glow, stream, on, size, liquid, full: FILL[shape], height: 1, x: 0, y: 0,
      owned: spec.owned && still, level: liquid.uLevel.value, tilt: { x: 0, v: 0 }, hop: { x: 0, v: 0 }, turn: { x: 0, v: 0 },
      turnTo: 0, chop: 0, pouredAt: -1, landsAt: .15 + i * .055, landed: still,
    };
  };
  const shelf = bottles.map(bottle);
  const boards = [];

  // --- The rune, as a glass: brass stem and arms, a cone of drink between them ---
  const rune = new Group();
  const bar = (x1, y1, x2, y2) => {
    const length = Math.hypot(x2 - x1, y2 - y1);
    const mesh = new Mesh(new CylinderGeometry(3, 3, length + 3, 32), brassMaterial());
    mesh.position.set((x1 + x2) / 2 - 60, 61 - (y1 + y2) / 2, 0);
    mesh.rotation.z = Math.atan2(x2 - x1, y2 - y1) + Math.PI;
    rune.add(mesh);
  };
  bar(60, 92, 60, 62); bar(60, 62, 34, 32); bar(60, 62, 86, 32);
  const cone = [[0, 0], [.86, 1]];
  const drink = { uSize: { value: new Vector2(30, 30) }, uColor: { value: new Color("#8e3a3f") }, uLevel: { value: 0 }, uTilt: { value: 0 }, uChop: { value: 0 }, uClear: { value: .93 } };
  const coneMesh = (inset, mat, order) => {
    const mesh = new Mesh(new LatheGeometry(cone.map(([r, y]) => new Vector2(r * (1 - inset), y)), 64), mat);
    mesh.scale.setScalar(30);
    mesh.position.y = -1;
    mesh.renderOrder = order;
    rune.add(mesh);
  };
  coneMesh(.04, liquidMaterial(drink), 2);
  coneMesh(0, glassMaterial({ value: 1 }), 4);
  scene.add(rune);
  const runeLevel = { x: 0, v: 0 }, runeTilt = { x: 0, v: 0 };
  let runeTo = 0;
  const runeColor = new Color("#8e3a3f");

  // --- Embers ---
  const COUNT = 110;
  const seeds = new Float32Array(COUNT * 3).map(() => Math.random());
  const embers = new Points(
    new BufferGeometry().setAttribute("position", new BufferAttribute(seeds, 3)),
    new ShaderMaterial({
      blending: AdditiveBlending, transparent: true, depthWrite: false,
      uniforms: { uTime, uView: { value: new Vector2(1, 1) }, uScale: { value: 1 } },
      vertexShader: `
        uniform float uTime, uScale; uniform vec2 uView; varying float vHeat;
        void main() {
          float life = fract(position.y + uTime * (.025 + position.z * .05));
          float x = (position.x - .5) * uView.x * 1.1 + sin(uTime * .7 + position.z * 40. + life * 9.) * 26.;
          float z = (fract(position.z * 7.3) - .35) * 700.;
          vec4 p = modelViewMatrix * vec4(x, (life - .5) * uView.y * 1.15, z, 1.);
          vHeat = smoothstep(0., .1, life) * pow(1. - life, 1.3) * (.6 + .4 * sin(uTime * 9. + position.x * 90.));
          gl_PointSize = uScale * (2. + 5. * fract(position.z * 13.7)) * (1. + max(0., z) / 260.);
          gl_Position = projectionMatrix * p;
        }`,
      fragmentShader: `
        varying float vHeat;
        void main() {
          float d = length(gl_PointCoord - .5) * 2.;
          float a = pow(max(0., 1. - d), 2.);
          gl_FragColor = vec4(mix(vec3(.95, .32, .08), vec3(1., .8, .45), a * vHeat) * a * vHeat * 1.3, 1.);
        }`,
    }),
  );
  embers.frustumCulled = false;
  embers.renderOrder = 5;
  scene.add(embers);

  // --- Layout, from the page ---
  let width = 0, height = 0, distance = 1;
  function layout() {
    const box = host.getBoundingClientRect();
    width = box.width; height = box.height;
    const ratio = Math.min(devicePixelRatio, 2);
    renderer.setPixelRatio(ratio);
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    distance = height / 2 / Math.tan(camera.fov * Math.PI / 360);
    camera.far = distance + 3000;
    camera.updateProjectionMatrix();
    embers.material.uniforms.uView.value.set(width, height);
    embers.material.uniforms.uScale.value = ratio;

    const rows = new Map();
    stands.forEach((stand, i) => {
      const r = stand.getBoundingClientRect(), b = shelf[i];
      b.height = r.height;
      b.x = r.left + r.width / 2 - box.left - width / 2;
      b.y = height / 2 - (r.bottom - box.top);
      b.turnTo = Math.atan2(-b.x, distance) + (i % 3 - 1) * .1; // labels face you, more or less
      b.group.scale.setScalar(b.height);
      b.size.value.setScalar(b.height);
      b.glow.position.set(b.x, b.y + b.height * .36, -60);
      b.glow.scale.set(b.height * 1.5, b.height * 1.7, 1);
      const row = rows.get(Math.round(b.y)) ?? { y: b.y, left: Infinity, right: -Infinity };
      row.left = Math.min(row.left, r.left - box.left - width / 2);
      row.right = Math.max(row.right, r.right - box.left - width / 2);
      rows.set(Math.round(b.y), row);
    });
    boards.splice(0).forEach((board) => { scene.remove(board); board.geometry.dispose(); board.material.dispose(); });
    for (const { y, left, right } of rows.values()) {
      const board = new Mesh(new BoxGeometry(right - left, 9, 90), boardMaterial());
      board.position.set((left + right) / 2, y - 4.5, 0);
      boards.push(board);
      scene.add(board);
    }
    wall.material.uniforms.uAspect.value = width / height;
    wall.material.uniforms.uShelf.value = .5 + (shelf[0].y + shelf.at(-1).y) / 2 / height + .06;

    const m = mark.getBoundingClientRect();
    rune.visible = m.width > 0;
    rune.position.set(m.left + m.width / 2 - box.left - width / 2, height / 2 - (m.top + m.height / 2 - box.top), 0);
    rune.scale.setScalar(m.height / 74);
  }

  // --- Motion ---
  const pointer = new Vector2(), look = { x: { x: 0, v: 0 }, y: { x: 0, v: 0 } };
  let clock = 0, arrived = false, whenLanded;
  const landed = new Promise((resolve) => { whenLanded = resolve; });

  function step(dt) {
    clock += dt;
    uTime.value = clock;
    spring(look.x, pointer.x, 30, 11, dt);
    spring(look.y, pointer.y, 30, 11, dt);
    camera.position.set(look.x.x * width * .05, look.y.x * height * .03, distance);
    camera.lookAt(0, 0, 0);

    if (!arrived && shelf.every((b) => b.landed)) { arrived = true; whenLanded(); }
    shelf.forEach((b) => {
      // Arrival: each drops onto the board and rocks.
      const fall = still ? 1 : span(clock, b.landsAt, b.landsAt + .42);
      if (fall === 1 && !b.landed) { b.landed = true; b.hop.v = 1.1; b.tilt.v = 1.4; }
      const drop = (1 - fall * fall) * (height / 2 - b.y + 20); // from just above the page
      b.group.visible = fall > 0;

      const since = clock - b.pouredAt, pouring = b.owned && b.pouredAt >= 0 && since < 1.25;
      const filled = b.pouredAt < 0 ? 1 : ease(span(since, .22, 1.2));
      const to = b.owned ? b.full * filled : 0;
      b.level += (to - b.level) * Math.min(1, dt * (b.owned ? 14 : 5));
      b.chop += ((pouring ? 1 : 0) - b.chop) * Math.min(1, dt * 5);
      b.on.value += ((b.owned ? 1 : 0) - b.on.value) * Math.min(1, dt * (b.owned ? 3.2 : 5));

      spring(b.hop, 0, 210, 11, dt);
      if (b.hop.x < 0) { b.hop.x = 0; b.hop.v *= -.3; }
      spring(b.turn, b.turnTo + look.x.x * .3, 26, 6.5, dt);
      spring(b.tilt, -b.turn.v * .05 - look.x.v * .05, 130, 3.2, dt);

      b.group.position.set(b.x, b.y + b.hop.x * b.height + drop, 0);
      b.group.rotation.y = b.turn.x;
      b.liquid.uLevel.value = b.level;
      b.liquid.uTilt.value = Math.max(-.6, Math.min(.6, b.tilt.x));
      b.liquid.uChop.value = b.chop;

      // The pour: a stream falls in from above the neck, then its tail follows it down.
      b.stream.visible = pouring && since < 1.15;
      if (b.stream.visible) {
        const from = 1.75, bottom = Math.max(.02, b.level);
        const head = from - (from - bottom) * span(since, 0, .24) ** 1.6;
        const tail = from - (from - bottom) * span(since, .9, 1.15) ** 1.6;
        b.stream.position.set(b.x, b.group.position.y + head * b.height, 0);
        b.stream.scale.set(b.height, Math.max(1, (tail - head) * b.height), b.height);
      }
    });

    spring(runeLevel, runeTo, 16, 5.5, dt);
    spring(runeTilt, Math.cos(clock * .6) * .05 - runeLevel.v * .1, 60, 2.4, dt);
    drink.uLevel.value = Math.max(0, runeLevel.x);
    drink.uTilt.value = runeTilt.x;
    drink.uChop.value = Math.min(1, Math.abs(runeLevel.v) * 1.5);
    drink.uColor.value.lerp(runeColor, Math.min(1, dt * 3));
    rune.rotation.y = still ? .35 : Math.sin(clock * .6) * .55 + look.x.x * .4 + (1 - ease(span(clock, .2, 1.9))) * -5;
    rune.rotation.x = -look.y.x * .12 + .06;
  }
  const draw = () => renderer.render(scene, camera);

  /** With reduced motion there's no loop: settle everything, then draw once. */
  function settle() { for (let i = 0; i < 240; i++) step(1 / 60); draw(); }

  let last = 0, frame = 0, visible = true;
  function tick(now) {
    frame = requestAnimationFrame(tick);
    const dt = Math.min(.05, (now - last) / 1000);
    last = now;
    for (let left = dt; left > 0; left -= 1 / 60) step(Math.min(left, 1 / 60)); // small steps keep the springs stable
    draw();
  }
  const run = () => {
    cancelAnimationFrame(frame);
    if (!still && visible) { last = performance.now(); frame = requestAnimationFrame(tick); }
  };

  layout();
  new ResizeObserver(() => { layout(); still ? settle() : draw(); }).observe(host);
  if (still) settle();
  else {
    new IntersectionObserver(([entry]) => { visible = entry.isIntersecting; run(); }).observe(host);
    if (matchMedia("(hover: hover)").matches) {
      addEventListener("pointermove", (e) => pointer.set(e.clientX / innerWidth * 2 - 1, 1 - e.clientY / innerHeight * 2), { passive: true });
    }
    // On a phone the drinks slosh as the page scrolls.
    let scrolled = scrollY;
    addEventListener("scroll", () => {
      const by = Math.max(-60, Math.min(60, scrollY - scrolled));
      scrolled = scrollY;
      shelf.forEach((b, i) => { b.tilt.v += by * .012 * (i % 2 ? 1 : -1); });
    }, { passive: true });
  }

  return {
    /** Resolves when every bottle stands on the shelf. */
    landed,
    set(i, owned) {
      const b = shelf[i];
      b.owned = owned;
      b.pouredAt = owned && !still ? clock : -1;
      if (still) return settle();
      b.hop.v = owned ? 2.1 : .9;
      b.turn.v += owned ? 7 : -4;
    },
    /** `share` of the shelf's drinks you can make, 0 to 1, and the colour of the newest. */
    drinks(share, color) {
      runeTo = share ? .3 + .62 * Math.sqrt(share) : 0;
      if (color) runeColor.set(color);
      if (still) settle();
    },
  };
}
