const L = require("../web/logic.js");
const lcg = s => () => (s = (s * 16807) % 2147483647) / 2147483647;
const out = [], F = (v, n = 5) => v.toFixed(n);
for (let seed = 1; seed <= 6; seed++) {
  const r = lcg(seed * 77);
  const g = L.create({ leash: 6 + seed, lamp: 1 + seed % 5, dogspeed: 6, fear: seed % 2 === 0 }, lcg(seed));
  let i = {};
  const t = () => Math.floor(r() * 3) - 1;
  for (let f = 1; f <= 6000; f++) {
    if (f % 20 === 1) i = { mx: t(), my: t(), dx: t(), dy: t(), howl: r() < .1 };
    i.club = r() < .05; i.lamp = r() < .05; i.bark = r() < .02; i.recall = r() < .01;
    L.update(g, 1 / 60, i);
    if (f % 20 === 0) out.push([seed, f, g.caught, g.oil, g.bubble.filter(Boolean).length, g.events.length,
      F(g.man.x), F(g.man.y), F(g.dog.x), F(g.dog.y), F(g.dog.stamina, 3), ...g.rats.map(q => F(q.x) + " " + F(q.y))].join(" "));
  }
}
console.log(out.join("\n"));
