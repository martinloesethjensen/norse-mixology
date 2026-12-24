// The front page: pick bottles, see the drinks, and scroll through the layers.
// BOTTLES and DRINKS come from shelf.js.

// The app's own drawings (ios/NorseMixology/Components/LineArt.swift): outline, then liquid.
const GLASS_ART = {
  coupe: ["M 8 6 L 26 6 C 26 16 22 20 17 20 C 12 20 8 16 8 6 Z M 17 20 L 17 29 M 12 29 L 22 29", "M 9.3 10 L 24.7 10 C 23.8 16 21 18.4 17 18.4 C 13 18.4 10.2 16 9.3 10 Z"],
  rocks: ["M 7 10 L 27 10 L 25 28 L 9 28 L 7 10 Z", "M 8.8 16 L 25.2 16 L 24 26.8 L 10 26.8 L 8.8 16 Z"],
  highball: ["M 11 4 L 23 4 L 23 30 L 11 30 L 11 4 Z", "M 12.2 11 L 21.8 11 L 21.8 28.8 L 12.2 28.8 L 12.2 11 Z"],
  martini: ["M 6 8 L 28 8 L 17 19 L 6 8 Z M 17 19 L 17 29 M 12 29 L 22 29", "M 10.2 11 L 23.8 11 L 17 17.8 L 10.2 11 Z"],
  collins: ["M 12 3 L 22 3 L 22 31 L 12 31 L 12 3 Z", "M 13.2 10 L 20.8 10 L 20.8 29.8 L 13.2 29.8 L 13.2 10 Z"],
};
const LIQUID = { red: "#b5453f", orange: "#d9803a", amber: "#c98a3a", gold: "#e0be6a", coffee: "#7a5238", clear: "#8b979c" };
const NUMBERS = ("no one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen " +
  "seventeen eighteen nineteen twenty twenty-one twenty-two twenty-three twenty-four twenty-five").split(" ");

const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
const $ = (id) => document.getElementById(id);
const say = (n, noun) => `${NUMBERS[n] ?? n} ${noun}${n === 1 ? "" : "s"}`;

// --- Drinks -----------------------------------------------------------------

const owned = new Set(["Gin", "Bourbon", "Sweet vermouth", "Bitter aperitif"].map((label) => BOTTLES.findIndex((b) => b.label === label)));
const tiles = new Map(); // drink name -> its <li>

/** Keeps neighbours in different colours where the drinks allow it. */
function mixColours(drinks) {
  const left = [...drinks], order = [];
  while (left.length) {
    const last = order.at(-1)?.tint;
    const count = (tint) => left.filter((d) => d.tint === tint).length;
    const [next] = left.toSorted((a, b) => (a.tint === last) - (b.tint === last) || count(b.tint) - count(a.tint));
    order.push(next);
    left.splice(left.indexOf(next), 1);
  }
  return order;
}

function tile(drink) {
  const [outline, liquid] = GLASS_ART[drink.glass];
  const li = document.createElement("li");
  li.className = "drink";
  li.dataset.pour = "";
  li.style.setProperty("--ground", `var(--${drink.tint})`);
  li.style.viewTransitionName = `drink-${DRINKS.indexOf(drink)}`;
  li.innerHTML = `${drink.name}<svg class="glass" viewBox="5 2 24 30" preserveAspectRatio="xMidYMax" aria-hidden="true"><path class="liquid" d="${liquid}" fill="${LIQUID[drink.tint]}"/><path class="line" d="${outline}"/></svg>`;
  return li;
}

function serve() {
  const drinks = mixColours(DRINKS.filter((d) => d.needs.every((bottle) => owned.has(bottle))));
  const n = drinks.length;
  const rows = n <= 3 ? 1 : n <= 12 ? 2 : 3, cols = Math.max(1, Math.ceil(n / rows));
  const wall = $("wall");
  wall.className = `wall ${n > 12 ? "many" : n > 8 ? "some" : ""}`;
  wall.style.setProperty("--cols", cols);
  wall.style.setProperty("--span", cols * rows - n + 1);
  const shown = drinks.map((d) => [d.name, tiles.get(d.name) ?? tile(d)]);
  tiles.clear();
  shown.forEach(([name, li]) => tiles.set(name, li));
  if (n) wall.replaceChildren(...tiles.values());
  else wall.innerHTML = `<li class="none">${owned.size ? "Nearly there. One more bottle?" : "An empty shelf. Tap a bottle."}</li>`;
  const bottles = say(owned.size, "bottle");
  $("bottles").textContent = `${bottles[0].toUpperCase()}${bottles.slice(1)},`;
  $("drinks").textContent = `${say(n, "drink")}.`;
  $("drinks").closest("h1").classList.toggle("long", n > 20);
  [...tiles.values()].forEach((li, i) => {
    if (li.classList.contains("poured")) return;
    li.style.setProperty("--wait", `${0.15 + (i % cols) * 0.07}s`);
    pouring.observe(li);
  });
  layers();
}

const pouring = new IntersectionObserver((entries) => entries.forEach(({ isIntersecting, target }) => {
  if (!isIntersecting) return;
  target.classList.add("poured");
  pouring.unobserve(target);
}), { threshold: 0.35 });

BOTTLES.forEach(({ label }, i) => {
  const button = document.createElement("button");
  button.type = "button";
  button.textContent = label;
  button.setAttribute("aria-pressed", owned.has(i));
  button.addEventListener("click", () => {
    owned.has(i) ? owned.delete(i) : owned.add(i);
    button.setAttribute("aria-pressed", owned.has(i));
    if (still || !document.startViewTransition) serve();
    else document.startViewTransition(serve);
  });
  $("picks").append(button);
});

// --- Parallax ---------------------------------------------------------------
// Three kinds of layer:
// - the headline scrolls slower than the page, so the drinks slide over it;
// - each glass sinks behind its block as the block scrolls up;
// - anything with data-drift moves around its place as its data-scene crosses the screen.

const scenes = [...document.querySelectorAll("[data-scene]")].map((scene) => ({
  scene,
  layers: [...scene.querySelectorAll("[data-drift]")].map((el) => ({ el, drift: Number(el.dataset.drift), up: scene.matches(".bottle") ? -14 : -Infinity, // clear of the bottle's name
    down: scene.matches(".buy") && el.matches("img") ? 8 : Infinity, // clear of the words under it, on a phone
  })),
}));
let glasses = [];

const shift = (el, y) => { el.style.transform = y ? `translate3d(0, ${y.toFixed(1)}px, 0)` : ""; };

/** Finds where the glasses are, whenever the drinks or the window change. */
function layers() {
  if (still) return;
  glasses = [...tiles.values()].map((li, i) => {
    const box = li.getBoundingClientRect();
    return { el: li.querySelector(".glass"), middle: box.top + scrollY + box.height / 2, drift: [0.26, 0.4, 0.32][i % 3] };
  });
  move();
}

function move() {
  const middle = innerHeight / 2, phone = innerWidth <= 860;
  const opening = $("wall").getBoundingClientRect().bottom;
  if (opening > 0) {
    shift($("behind"), Math.max(0, scrollY) * 0.45);
    for (const glass of glasses) shift(glass.el, glass.drift * Math.max(0, Math.min(middle, glass.middle) - (glass.middle - scrollY)));
  }
  for (const { scene, layers } of scenes) {
    const box = scene.getBoundingClientRect();
    if (box.bottom < -200 || box.top > innerHeight + 200) continue;
    const from = box.top + box.height / 2 - middle;
    for (const { el, drift, up, down } of layers) {
      shift(el, Math.max(up, Math.min(phone ? down : Infinity, from * drift * (phone ? 0.6 : 1))));
    }
  }
}

document.querySelectorAll(".standin").forEach((el) => pouring.observe(el));
serve();
if (!still) {
  let queued = false;
  addEventListener("scroll", () => {
    if (queued) return;
    queued = true;
    requestAnimationFrame(() => { queued = false; move(); });
  }, { passive: true });
  new ResizeObserver(layers).observe($("wall"));
  addEventListener("resize", layers);
}
