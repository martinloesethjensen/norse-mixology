// The shelf on the front page. BOTTLES and DRINKS come from shelf.js.
// Drawings are the app's own (ios/NorseMixology/Components/LineArt.swift).
const BOTTLE_ART = {
  tall: [22, "M 8 2 L 14 2 L 14 10 C 18 12 20 15 20 19 L 20 40 C 20 41.1 19.1 42 18 42 L 4 42 C 2.9 42 2 41.1 2 40 L 2 19 C 2 15 4 12 8 10 L 8 2 Z"],
  square: [26, "M 9 2 L 17 2 L 17 8 L 20 8 C 21.66 8 23 9.34 23 11 L 23 40 C 23 41.1 22.1 42 21 42 L 5 42 C 3.9 42 3 41.1 3 40 L 3 11 C 3 9.34 4.34 8 6 8 L 9 8 L 9 2 Z"],
  round: [26, "M 10.5 2 L 15.5 2 L 15.5 12 C 20.5 13.5 23 18 23 24 L 23 40 C 23 41.1 22.1 42 21 42 L 5 42 C 3.9 42 3 41.1 3 40 L 3 24 C 3 18 5.5 13.5 10.5 12 L 10.5 2 Z"],
  wine: [18, "M 7 2 L 11 2 L 11 14 C 15 16 16 18 16 21 L 16 40 C 16 41.1 15.1 42 14 42 L 4 42 C 2.9 42 2 41.1 2 40 L 2 21 C 2 18 3 16 7 14 L 7 2 Z"],
  dropper: [20, "M 8 2 L 12 2 L 12 10 L 8 10 L 8 2 Z M 6 10 L 14 10 L 14 16 C 17 17 18 19 18 22 L 18 40 C 18 41.1 17.1 42 16 42 L 4 42 C 2.9 42 2 41.1 2 40 L 2 22 C 2 19 3 17 6 16 L 6 10 Z"],
};
const GLASS_ART = {
  coupe: ["M 8 6 L 26 6 C 26 16 22 20 17 20 C 12 20 8 16 8 6 Z M 17 20 L 17 29 M 12 29 L 22 29", "M 9.3 10 L 24.7 10 C 23.8 16 21 18.4 17 18.4 C 13 18.4 10.2 16 9.3 10 Z"],
  rocks: ["M 7 10 L 27 10 L 25 28 L 9 28 L 7 10 Z", "M 8.8 16 L 25.2 16 L 24 26.8 L 10 26.8 L 8.8 16 Z"],
  highball: ["M 11 4 L 23 4 L 23 30 L 11 30 L 11 4 Z", "M 12.2 11 L 21.8 11 L 21.8 28.8 L 12.2 28.8 L 12.2 11 Z"],
  martini: ["M 6 8 L 28 8 L 17 19 L 6 8 Z M 17 19 L 17 29 M 12 29 L 22 29", "M 10.2 11 L 23.8 11 L 17 17.8 L 10.2 11 Z"],
  collins: ["M 12 3 L 22 3 L 22 31 L 12 31 L 12 3 Z", "M 13.2 10 L 20.8 10 L 20.8 29.8 L 13.2 29.8 L 13.2 10 Z"],
};
const TINTS = { red: "#b5453f", orange: "#d9803a", amber: "#c98a3a", gold: "#e0be6a", coffee: "#7a5238", clear: "#c9d3d673" };

const owned = new Set(["Gin", "Bourbon", "Sweet vermouth", "Bitter aperitif"].map((label) => BOTTLES.findIndex((b) => b.label === label)));
const makeable = (shelf) => DRINKS.filter((drink) => drink.needs.every((bottle) => shelf.has(bottle)));
const $ = (id) => document.getElementById(id);

function bestAddition(count) {
  let best = { gain: 0 };
  BOTTLES.forEach((bottle, i) => {
    if (owned.has(i)) return;
    const gain = makeable(new Set([...owned, i])).length - count;
    if (gain > best.gain) best = { gain, label: bottle.label.toLowerCase().replace("angostura", "Angostura") };
  });
  return best;
}

function pour() {
  const drinks = makeable(owned);
  $("count").textContent = drinks.length;
  $("unit").textContent = drinks.length === 1 ? "cocktail right now" : "cocktails right now";
  $("drinks").innerHTML = drinks.map(({ name, glass, tint }) => {
    const [outline, liquid] = GLASS_ART[glass];
    return `<li><svg viewBox="0 0 34 34" aria-hidden="true"><path d="${liquid}" fill="${TINTS[tint]}"/><path class="outline" d="${outline}"/></svg>${name}</li>`;
  }).join("") || `<li class="none">${owned.size ? "Nearly there. Another bottle or two and the first drinks show up here." : "The shelf is empty. Tap a bottle to put it back."}</li>`;
  const { gain, label } = bestAddition(drinks.length);
  $("next").innerHTML = gain
    ? `One more bottle: <b>${label}</b> would add <b>${gain}</b>.`
    : owned.size === BOTTLES.length ? "That's the whole shelf. Skål." : "";
}

BOTTLES.forEach((bottle, i) => {
  const [width, path] = BOTTLE_ART[bottle.shape];
  const button = document.createElement("button");
  button.type = "button";
  button.className = "bottle";
  button.style.setProperty("--tint", TINTS[bottle.tint]);
  button.setAttribute("aria-pressed", owned.has(i));
  button.innerHTML = `<span class="stand"><svg viewBox="0 0 ${width} 44" aria-hidden="true"><path d="${path}"/></svg></span><span class="label">${bottle.label}</span>`;
  button.addEventListener("click", () => {
    if (!owned.delete(i)) owned.add(i);
    button.setAttribute("aria-pressed", owned.has(i));
    pour();
  });
  $("shelf").append(button);
});
pour();
