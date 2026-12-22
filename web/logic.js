// Zasady gry: port love/game/logic.lua do JS. Zmiany rob w obu plikach,
// zgodnosc sprawdza tests/web_parity.sh.
const Logic = (() => {
  const VERSION = "0.1", W = 20, H = 14, OIL = 2, R = 0.3;
  const MAP = [
    "####################",
    "#P.....######......#",
    "#D....L==R===L.....#",
    "#......#=##=#......#",
    "#......#=##=#......#",
    "###.####R##R####.###",
    "#......#=##=#......#",
    "#..r..L==R===L..r..#",
    "#......#=##=#......#",
    "#......#=R==#......#",
    "###.############.###",
    "#..................#",
    "#..................#",
    "####################",
  ];
  const DEFAULTS = { leash: 10, lamp: 4, dogspeed: 6, fear: true };
  const T = { man: 3.2, rat: 4.4, sight: 4, mansight: 3 };
  const BARK_CD = 1, STUN = 1.2, REVEAL = 2, HOWL_R = 7;
  const N4 = [[1, 0], [-1, 0], [0, 1], [0, -1]];
  const { floor, abs, sqrt, max, min } = Math;
  const key = (x, y) => y * W + x;
  const tile = e => [floor(e.x), floor(e.y)];
  const dist = (a, b) => sqrt((a.x - b.x) ** 2 + (a.y - b.y) ** 2);
  const solid = (x, y) => x < 0 || y < 0 || x >= W || y >= H || MAP[y][x] === "#";
  const low = (x, y) => !solid(x, y) && (MAP[y][x] === "=" || MAP[y][x] === "R");

  // zasieg smyczy: 3 jasno, 2 polmrok, 1 ciemno, 0 mrok
  const range = (level, leash) =>
    level === 3 ? leash : level === 2 ? floor(leash * .6 + .5) : level === 1 ? floor(leash * .3 + .5) : 1;

  function create(p, rng = Math.random) {
    const g = { p, rng, lamps: [], rats: [], oil: OIL, caught: 0, time: 0, events: [], won: false, howling: false };
    MAP.forEach((row, y) => [...row].forEach((c, x) => {
      if (c === "P") g.man = { x: x + .5, y: y + .5, fx: 1, fy: 0, walk: 0, swing: 0, left: false };
      else if (c === "D") g.dog = { x: x + .5, y: y + .5, follow: true, walk: 0, bark: 0, stamina: 100, left: false };
      else if (c === "L") g.lamps.push({ x, y, lit: false });
      else if (c === "r" || c === "R") g.rats.push({ x: x + .5, y: y + .5, tx: x, ty: y, wait: 1, stun: 0, seen: 0, walk: 0, left: false });
    }));
    g.total = g.rats.length;
    refresh(g);
    return g;
  }

  // liczba krokow od pola po wolnych polach; -1 = poza zasiegiem
  function steps(sx, sy, limit = Infinity) {
    const d = new Array(W * H).fill(-1), q = [key(sx, sy)];
    d[q[0]] = 0;
    for (let h = 0; h < q.length; h++) {
      const k = q[h], x = k % W, y = floor(k / W);
      if (d[k] >= limit) continue;
      for (const [nx, ny] of N4) {
        const n = key(x + nx, y + ny);
        if (!solid(x + nx, y + ny) && d[n] < 0) { d[n] = d[k] + 1; q.push(n); }
      }
    }
    return d;
  }

  function spill(g, x, y, r3, r2, r1) {
    steps(x, y, r1).forEach((d, k) => {
      if (d >= 0) g.light[k] = max(g.light[k], d <= r3 ? 3 : d <= r2 ? 2 : 1);
    });
  }

  function refresh(g) {
    const [mx, my] = tile(g.man), r = g.p.lamp;
    g.light = new Array(W * H).fill(0);
    for (const l of g.lamps) if (l.lit) spill(g, l.x, l.y, r, r + 2, r + 4);
    spill(g, mx, my, 1, 2, 3);
    g.fromman = steps(mx, my);
    g.bubble = new Array(W * H).fill(false);
    const q = [key(mx, my)];
    g.bubble[q[0]] = true;
    for (let h = 0; h < q.length; h++) {
      const x = q[h] % W, y = floor(q[h] / W);
      for (const [nx, ny] of N4) {
        const k = key(x + nx, y + ny);
        if (!solid(x + nx, y + ny) && !g.bubble[k] && g.fromman[k] <= range(g.light[k], g.p.leash)) {
          g.bubble[k] = true;
          q.push(k);
        }
      }
    }
  }

  const inside = (x, y) => x >= 0 && y >= 0 && x < W && y < H;
  const level = (g, x, y) => inside(x, y) ? g.light[key(x, y)] : 0;
  const inbubble = (g, x, y) => inside(x, y) && g.bubble[key(x, y)];

  function blocked(x, y, tall) {
    for (const [a, b] of [[-R, -R], [R, -R], [-R, R], [R, R]]) {
      const c = floor(x + a), d = floor(y + b);
      if (solid(c, d) || tall && low(c, d)) return true;
    }
    return false;
  }

  function move(g, e, dx, dy, leashed) {
    const ok = (x, y) => !blocked(x, y, e === g.man) && (!leashed || inbubble(g, floor(x), floor(y)));
    const ox = e.x, oy = e.y, fx = ok(e.x + dx, e.y), fy = ok(e.x, e.y + dy);
    if (fx) e.x += dx;
    if (ok(e.x, e.y + dy)) e.y += dy;
    // naprowadzanie na srodek wejscia
    const tx = floor(e.x), ty = floor(e.y);
    if (!fx && abs(dx) > abs(dy) && ok(tx + (dx > 0 ? 1.5 : -.5), ty + .5)) {
      const n = e.y + max(-abs(dx), min(abs(dx), ty + .5 - e.y));
      if (ok(e.x, n)) e.y = n;
    } else if (!fy && abs(dy) > abs(dx) && ok(tx + .5, ty + (dy > 0 ? 1.5 : -.5))) {
      const n = e.x + max(-abs(dy), min(abs(dy), tx + .5 - e.x));
      if (ok(n, e.y)) e.x = n;
    }
    e.walk += abs(e.x - ox) + abs(e.y - oy);
  }

  function toward(g, e, x, y, s) {
    const dx = x - e.x, dy = y - e.y, d = sqrt(dx * dx + dy * dy);
    if (d < .01) return;
    s = min(s, d);
    if (abs(dx) > .05) e.left = dx < 0;
    move(g, e, dx / d * s, dy / d * s);
  }

  function home(g, dog, s) {
    const [x, y] = tile(dog), v = g.fromman[key(x, y)];
    if (v === 0) return toward(g, dog, g.man.x, g.man.y, s);
    for (const [nx, ny] of N4)
      if (!solid(x + nx, y + ny) && g.fromman[key(x + nx, y + ny)] === v - 1)
        return toward(g, dog, x + nx + .5, y + ny + .5, s);
  }

  const emit = (g, e) => g.events.push(e);

  function caught(g, i, how) {
    g.rats.splice(i, 1);
    g.caught++;
    emit(g, how);
    if (!g.rats.length) { g.won = true; emit(g, "win"); }
  }

  function nearlamp(g) {
    let best = null, bd = 1.4;
    for (const l of g.lamps) {
      const d = dist(g.man, { x: l.x + .5, y: l.y + .5 });
      if (d < bd) { best = l; bd = d; }
    }
    return best;
  }

  function updrat(g, r, dt, fromdog) {
    r.stun -= dt;
    r.seen -= dt;
    if (r.stun > 0) return;
    const dd = dist(r, g.dog), howl = g.howling && dd < HOWL_R;
    const scared = howl || dd < T.sight || dist(r, g.man) < T.mansight;
    const cx = r.tx + .5, cy = r.ty + .5, s = T.rat * (howl ? 1.3 : scared ? 1 : .35) * dt;
    const dx = cx - r.x, dy = cy - r.y, d = sqrt(dx * dx + dy * dy);
    if (d > s) {
      r.x += dx / d * s;
      r.y += dy / d * s;
      r.walk += s;
      if (abs(dx) > .05) r.left = dx < 0;
      return;
    }
    r.x = cx;
    r.y = cy;
    r.wait -= dt;
    const here = level(g, r.tx, r.ty);
    if (!scared && here < 3 && r.wait > 0) return;
    const opts = [];
    let best = null, bv = -Infinity;
    for (const [nx, ny] of N4) {
      const x = r.tx + nx, y = r.ty + ny;
      if (solid(x, y) || g.p.fear && here < 3 && level(g, x, y) === 3) continue;
      opts.push([x, y]);
      const v = fromdog[key(x, y)] + min(3, dist({ x: x + .5, y: y + .5 }, g.man)) + g.rng() * .5;
      if (v > bv) { best = [x, y]; bv = v; }
    }
    if (scared) {
      if (best && bv > fromdog[key(r.tx, r.ty)] + min(3, dist(r, g.man))) [r.tx, r.ty] = best;
    } else if (opts.length) {
      [r.tx, r.ty] = opts[min(opts.length - 1, floor(g.rng() * opts.length))];
      r.wait = g.rng() * 1.2;
    }
  }

  // inp: mx,my (Ulrich), dx,dy (Bodo), club, lamp, bark, recall (nacisniecia), howl (trzymane)
  function update(g, dt, inp) {
    if (g.won) return;
    const { man, dog } = g;
    g.time += dt;
    man.swing -= dt;
    dog.bark -= dt;
    if (inp.mx || inp.my) {
      const n = sqrt(inp.mx ** 2 + inp.my ** 2);
      man.fx = inp.mx / n;
      man.fy = inp.my / n;
      if (abs(man.fx) > .2) man.left = man.fx < 0;
      move(g, man, inp.mx * T.man * dt, inp.my * T.man * dt);
    }
    if (inp.lamp) {
      const l = nearlamp(g);
      if (l && l.lit) { l.lit = false; g.oil++; emit(g, "lampoff"); }
      else if (l && g.oil > 0) { l.lit = true; g.oil--; emit(g, "lamp"); }
      else if (l) emit(g, "nooil");
    }
    refresh(g);

    const s = g.p.dogspeed * dt, wants = inp.dx || inp.dy;
    if (wants) dog.follow = false;
    if (inp.recall) { dog.follow = true; emit(g, "recall"); }
    dog.pulled = !inbubble(g, ...tile(dog));
    dog.edge = false;
    g.howling = false;
    if (dog.pulled) home(g, dog, s);
    else if (inp.howl && dog.stamina > 0 && !dog.tired) {
      g.howling = true;
      dog.stamina -= 25 * dt;
      if (dog.stamina <= 0) { dog.stamina = 0; dog.tired = true; }
    } else if (wants) {
      if (abs(inp.dx) > .2) dog.left = inp.dx < 0;
      const ax = floor(dog.x + (inp.dx > .3 ? .6 : inp.dx < -.3 ? -.6 : 0));
      const ay = floor(dog.y + (inp.dy > .3 ? .6 : inp.dy < -.3 ? -.6 : 0));
      move(g, dog, inp.dx * s, inp.dy * s, true);
      dog.edge = !solid(ax, ay) && !inbubble(g, ax, ay);
    } else if (dog.follow && dist(dog, man) > 1.1) home(g, dog, s);
    if (!g.howling) {
      dog.stamina = min(100, dog.stamina + 12 * dt);
      if (dog.stamina > 30) dog.tired = false;
    }
    if (inp.bark && dog.bark <= 0) {
      dog.bark = BARK_CD;
      emit(g, "bark");
      for (const r of g.rats) {
        const d = dist(r, dog);
        if (d < 3) r.stun = STUN;
        if (d < 7) r.seen = REVEAL;
      }
    }

    const fromdog = steps(...tile(dog));
    for (const r of g.rats) updrat(g, r, dt, fromdog);
    for (let i = g.rats.length - 1; i >= 0; i--) if (dist(g.rats[i], dog) < .65) caught(g, i, "bite");
    if (inp.club && man.swing <= -.15) {
      man.swing = .15;
      emit(g, "swing");
      const head = { x: man.x + man.fx * .7, y: man.y + man.fy * .7 };
      for (let i = g.rats.length - 1; i >= 0; i--) if (dist(g.rats[i], head) < .8) caught(g, i, "club");
    }
  }

  return { VERSION, W, H, MAP, DEFAULTS, range, create, refresh, update, solid, low, level, inbubble, nearlamp };
})();
if (typeof module !== "undefined") module.exports = Logic;
