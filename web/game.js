{
  const L = Logic, $ = id => document.getElementById(id), { floor, max, min, sin, hypot, abs, PI } = Math;
  const STORE = "szczurolap-ustawienia", DEF = { ...L.DEFAULTS, bubble: true, sound: true };
  let opt = { ...DEF };
  try { opt = { ...DEF, ...JSON.parse(localStorage.getItem(STORE) || "{}") }; } catch {}
  let lvl = opt.lvl in L.LEVELS ? opt.lvl : 0;
  let g, paused = true, clock = 0, msgT = 0;

  /* ---------- obrazki: kazdy w czterech jasnosciach ---------- */
  const PAL = ["000000", "1d2b53", "7e2553", "008751", "ab5236", "5f574f", "c2c3c7", "fff1e8", "ff004d", "ffa300", "ffec27", "00e436", "29adff", "83769c", "ff77a8", "ffccaa"]
    .map(h => [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16)));
  const TINT = [[.17, .17, .3], [.38, .36, .52], [.68, .62, .62], [1, .95, .8]];
  const img = {};
  for (const [n, rows] of Object.entries(SPRITES)) img[n] = TINT.concat([[1, 1, 1], [1.4, 1.4, .7]]).map(t => {
    const c = document.createElement("canvas"), x = c.getContext("2d");
    c.width = c.height = 8;
    const d = x.createImageData(8, 8);
    rows.join("").split("").forEach((ch, i) => {
      const v = parseInt(ch, 16);
      for (let k = 0; k < 3; k++) d.data[i * 4 + k] = min(255, PAL[v][k] * t[k]);
      d.data[i * 4 + 3] = v === 0 && n > 11 ? 0 : 255;
    });
    x.putImageData(d, 0, 0);
    return c;
  });
  const PLAIN = 4, FLASH = 5;

  const cv = $("cv"), cx = cv.getContext("2d");
  let S = 32;
  function fit() {
    const w = $("board").clientWidth * min(3, devicePixelRatio || 1);
    S = max(8, floor(w / L.W));
    cv.width = S * L.W;
    cv.height = S * L.H;
    cx.imageSmoothingEnabled = false;
  }
  const ro = new ResizeObserver(fit);
  ro.observe($("board"));

  function spr(n, x, y, tint = PLAIN, flip) {
    cx.save();
    cx.translate(floor(x * S) + (flip ? S : 0), floor(y * S));
    if (flip) cx.scale(-1, 1);
    cx.drawImage(img[n][tint], 0, 0, S, S);
    cx.restore();
  }
  function lit(x, y) {
    let v = L.level(g, x, y);
    if (L.solid(g, x, y)) for (let a = -1; a < 2; a++) for (let b = -1; b < 2; b++) v = max(v, L.level(g, x + a, y + b));
    return v;
  }
  const rect = (x, y, w, h, c) => { cx.fillStyle = c; cx.fillRect(x * S, y * S, w * S, h * S); };
  const circle = (x, y, r) => { cx.beginPath(); cx.arc(x * S, y * S, r * S, 0, PI * 2); };

  function draw() {
    const { man: m, dog: d } = g;
    for (let y = 0; y < L.H; y++) for (let x = 0; x < L.W; x++) {
      const v = lit(x, y);
      if (L.solid(g, x, y)) spr(L.solid(g, x, y + 1) ? 4 : 5, x, y, v);
      else {
        spr(L.low(g, x, y) ? 1 : (x * 7 + y * 13) % 11 === 0 ? 2 : (x * 5 + y * 3) % 17 === 0 ? 3 : 1, x, y, v);
        if (L.low(g, x, y)) {
          rect(x, y, 1, 1, "#0006");
          const c = ["#1c1512", "#3a2a22", "#664a38", "#8f6a4e"][v];
          if (L.solid(g, x, y - 1)) rect(x, y, 1, .16, c);
          if (L.solid(g, x, y + 1)) rect(x, y + .84, 1, .16, c);
          if (L.solid(g, x - 1, y)) rect(x, y, .16, 1, c);
          if (L.solid(g, x + 1, y)) rect(x + .84, y, .16, 1, c);
        }
      }
    }
    if (opt.bubble) {
      const c = d.edge ? "#9be2ff" : "#6cd0ffb0", t = .07;
      for (let y = 0; y < L.H; y++) for (let x = 0; x < L.W; x++) if (L.inbubble(g, x, y)) {
        rect(x, y, 1, 1, "#4cc4ff1c");
        if (!L.inbubble(g, x, y - 1)) rect(x, y, 1, t, c);
        if (!L.inbubble(g, x, y + 1)) rect(x, y + 1 - t, 1, t, c);
        if (!L.inbubble(g, x - 1, y)) rect(x, y, t, 1, c);
        if (!L.inbubble(g, x + 1, y)) rect(x + 1 - t, y, t, 1, c);
      }
    }
    for (const o of g.holes) {
      const shut = L.level(g, o.x, o.y) === 3, hole = (rx, ry, c) => {
        cx.fillStyle = c;
        cx.beginPath();
        cx.ellipse((o.x + .5) * S, (o.y + .56) * S, rx * S, ry * S, 0, 0, PI * 2);
        cx.fill();
      };
      hole(.47, .36, shut ? "#c08c40" : "#d0404c");
      hole(.37, .26, "#000");
      // swiatlo zamyka nore
      if (shut) for (const k of [-.2, 0, .2]) rect(o.x + .46 + k, o.y + .28, .09, .56, "#ffb02e");
    }
    const near = L.nearlamp(g);
    for (const l of g.lamps) {
      if (l.lit) {
        cx.fillStyle = `rgba(255,200,80,${.2 + .05 * sin(clock * 9 + l.y)})`;
        circle(l.x + .5, l.y + .45, .75);
        cx.fill();
      }
      spr(13, l.x, l.y, l.lit ? PLAIN : 1);
      if (l === near) {
        cx.strokeStyle = "#ffb02e";
        cx.lineWidth = S * .08;
        circle(l.x + .5, l.y + .5, .72);
        cx.stroke();
      }
    }
    for (const r of g.rats) {
      const v = L.level(g, floor(r.x), floor(r.y));
      if (v > 0 || r.seen > 0) spr(21 + floor(r.walk * 4) % 2, r.x - .5, r.y - .56, r.stun > 0 ? FLASH : max(v, 2), r.left);
      else if ((clock + r.x) % 2.2 < 1.4) {
        rect(r.x - .13, r.y - .06, .1, .1, "#ff2850");
        rect(r.x + .09, r.y - .06, .1, .1, "#ff2850");
      }
    }
    if (d.pulled && clock % .3 < .2) {
      cx.strokeStyle = "#ffcc55";
      cx.lineWidth = S * .06;
      cx.beginPath();
      cx.moveTo(m.x * S, m.y * S);
      cx.lineTo(d.x * S, d.y * S);
      cx.stroke();
    }
    spr(18 + floor(d.walk * 3) % 2, d.x - .5, d.y - .62, PLAIN, d.left);
    if (g.howling) {
      cx.strokeStyle = "#6cd0ffb0";
      cx.lineWidth = S * .07;
      for (let k = 0; k < 3; k++) { circle(d.x, d.y, (clock * 2.8 + k * 1.6) % 4.8 + .3); cx.stroke(); }
    } else if (d.bark > .7) {
      cx.fillStyle = "#ffb02e";
      cx.font = `700 ${S * .7}px "Pixelify Sans",monospace`;
      cx.textAlign = "center";
      cx.fillText("HAU!", d.x * S, (d.y - .75) * S);
    }
    spr(16 + floor(m.walk * 3) % 2, m.x - .5, m.y - .68, PLAIN, m.left);
    if (m.swing > 0) {
      const a = Math.atan2(m.fy, m.fx);
      cx.strokeStyle = "#fff";
      cx.lineWidth = S * .1;
      cx.beginPath();
      cx.arc(m.x * S, (m.y - .1) * S, .8 * S, a - .9, a + .9);
      cx.stroke();
    }
  }

  /* ---------- dzwiek ---------- */
  const DEFS = {
    bark: [[420, 260, .07, "sawtooth"], [440, 240, .1, "sawtooth", .11]],
    recall: [[900, 1500, .12, "sine"], [1500, 1300, .12, "sine", .12]],
    bite: [[900, 1400, .06, "square"], [1200, 300, .1, "sawtooth", .06]],
    club: [[1100, 400, .1, "square"]], swing: [[200, 60, .07, "triangle"]],
    lamp: [[300, 800, .2, "triangle"]], lampoff: [[600, 150, .15, "triangle"]], nooil: [[160, 120, .18, "square"]],
    escape: [[1300, 500, .12, "square"], [400, 150, .2, "sine", .12]],
    lose: [[330, 330, .15, "square"], [262, 262, .15, "square", .15], [196, 160, .4, "square", .3]],
    win: [[392, 392, .12, "square"], [494, 494, .12, "square", .12], [587, 587, .12, "square", .24], [784, 784, .3, "square", .36]],
  };
  let ac, wail;
  function wake() {
    try {
      ac ??= new (window.AudioContext || window.webkitAudioContext)();
      ac.resume().catch(() => {});
    } catch {}
  }
  function tone([a, b, len, type, at = 0]) {
    const o = ac.createOscillator(), v = ac.createGain(), t = ac.currentTime + at;
    o.type = type;
    o.frequency.setValueAtTime(a, t);
    o.frequency.linearRampToValueAtTime(b, t + len);
    v.gain.setValueAtTime(.09, t);
    v.gain.linearRampToValueAtTime(0, t + len);
    o.connect(v).connect(ac.destination);
    o.start(t);
    o.stop(t + len);
  }
  const play = n => { if (opt.sound && ac?.state === "running") DEFS[n]?.forEach(tone); };
  function howlSound(on) {
    on = on && opt.sound && ac?.state === "running";
    if (on && !wail) {
      const o = ac.createOscillator(), v = ac.createGain();
      o.frequency.setValueAtTime(300, ac.currentTime);
      o.frequency.linearRampToValueAtTime(620, ac.currentTime + .4);
      v.gain.value = .08;
      o.connect(v).connect(ac.destination);
      o.start();
      wail = o;
    } else if (!on && wail) { wail.stop(); wail = null; }
  }

  /* ---------- sterowanie ---------- */
  const hit = {}, held = {}, keys = {}, stick = { sl: [0, 0], sr: [0, 0] };
  for (const id of ["lamp", "club", "bark", "recall", "howl"]) {
    const b = $(id), up = () => { held[id] = false; b.classList.remove("on"); };
    b.addEventListener("pointerdown", e => { e.preventDefault(); b.setPointerCapture(e.pointerId); wake(); hit[id] = held[id] = true; b.classList.add("on"); });
    for (const n of ["pointerup", "pointercancel", "lostpointercapture"]) b.addEventListener(n, up);
    // Enter lub spacja na przycisku z klawiatury (bez wskaznika)
    b.addEventListener("click", e => { if (e.detail === 0 && !e.pointerType) hit[id] = true; });
  }
  // drazek pojawia sie tam, gdzie dotknie kciuk
  for (const id of ["sl", "sr"]) {
    const z = $(id), base = z.querySelector("u"), RAD = 44;
    let pid = null, ox = 0, oy = 0;
    const set = (x, y) => {
      const n = hypot(x, y), k = n > RAD ? RAD / n : 1;
      base.style.setProperty("--x", x * k + "px");
      base.style.setProperty("--y", y * k + "px");
      const s = n < 7 ? 0 : min(1, (n - 4) / (RAD - 12)) / n;
      stick[id] = [x * s, y * s];
      // za daleko: podstawa idzie za kciukiem
      if (n > RAD * 1.5) { ox += x * (1 - RAD * 1.5 / n); oy += y * (1 - RAD * 1.5 / n); }
    };
    z.addEventListener("pointerdown", e => {
      if (pid !== null) return;
      e.preventDefault();
      wake();
      pid = e.pointerId;
      z.setPointerCapture(pid);
      const r = z.getBoundingClientRect();
      ox = e.clientX;
      oy = e.clientY;
      base.style.left = ox - r.left + "px";
      base.style.top = oy - r.top + "px";
      set(0, 0);
    });
    z.addEventListener("pointermove", e => { if (e.pointerId === pid) set(e.clientX - ox, e.clientY - oy); });
    const end = e => {
      if (e.pointerId !== pid) return;
      pid = null;
      base.style.left = base.style.top = "";
      set(0, 0);
    };
    for (const n of ["pointerup", "pointercancel", "lostpointercapture"]) z.addEventListener(n, end);
  }
  document.addEventListener("contextmenu", e => e.preventDefault());
  document.addEventListener("touchmove", e => { if (!e.target.closest?.("#panel")) e.preventDefault(); }, { passive: false });
  const KEY = { KeyK: "lamp", KeyJ: "club", KeyQ: "bark", KeyE: "recall" };
  addEventListener("keydown", e => {
    if (e.code === "Escape" && !e.repeat) return paused ? resume() : pause();
    if (paused || e.ctrlKey || e.metaKey) return;
    if (/^Arrow|^Space$/.test(e.code)) e.preventDefault();
    if (!e.repeat && KEY[e.code]) hit[KEY[e.code]] = true;
    keys[e.code] = true;
    wake();
  });
  addEventListener("keyup", e => { keys[e.code] = false; });
  const letGo = () => { for (const o of [keys, held, hit]) for (const k in o) o[k] = false; };
  addEventListener("blur", letGo);
  document.addEventListener("visibilitychange", () => { if (document.hidden && !paused) pause(); });

  const padWas = {};
  function input() {
    const ax = (n, p) => (keys[p] ? 1 : 0) - (keys[n] ? 1 : 0);
    const norm = ([x, y]) => { const n = hypot(x, y); return n > 1 ? [x / n, y / n] : [x, y]; };
    let a = norm([ax("KeyA", "KeyD"), ax("KeyW", "KeyS")]), b = norm([ax("ArrowLeft", "ArrowRight"), ax("ArrowUp", "ArrowDown")]);
    if (!a[0] && !a[1]) a = stick.sl;
    if (!b[0] && !b[1]) b = stick.sr;
    let howl = held.howl || keys.Space;
    let pads = [];
    try { pads = navigator.getGamepads?.() || []; } catch {}
    for (const p of pads) if (p?.mapping === "standard") {
      const dz = (x, y) => { const n = hypot(x, y); return n < .25 ? null : [x, y].map(v => v / n * min(1, (n - .25) / .65)); };
      const btn = i => p.buttons[i]?.pressed;
      a = dz(p.axes[0], p.axes[1]) || (btn(12) || btn(13) || btn(14) || btn(15) ? norm([!!btn(15) - !!btn(14), !!btn(13) - !!btn(12)]) : a);
      b = dz(p.axes[2], p.axes[3]) || b;
      howl ||= btn(6) || btn(7);
      for (const [i, n] of [[0, "club"], [2, "lamp"], [4, "bark"], [5, "recall"]]) {
        if (btn(i) && !padWas[n]) hit[n] = true;
        padWas[n] = btn(i);
      }
    }
    const r = { mx: a[0], my: a[1], dx: b[0], dy: b[1], howl, club: hit.club, lamp: hit.lamp, bark: hit.bark, recall: hit.recall };
    for (const k in hit) hit[k] = false;
    return r;
  }

  /* ---------- menu ---------- */
  const say = s => { $("msg").textContent = s; msgT = 2.5; };
  const fmt = t => floor(t / 60) + ":" + String(floor(t) % 60).padStart(2, "0");
  function show(title, lead, how, go) {
    paused = true;
    letGo();
    howlSound(false);
    $("title").textContent = title;
    $("lead").textContent = lead;
    $("how").hidden = !how;
    $("play").textContent = go;
    $("again").hidden = g.lost;
    levels();
    $("panel").hidden = false;
    $("panel").scrollTop = 0;
  }
  const pause = () => show("Przerwa", "Strojenie działa od razu, bez zaczynania od nowa.", true, "Wróć do gry");
  function resume() {
    if (g.won) lvl = (lvl + 1) % L.LEVELS.length;
    if (g.won || g.lost) start();
    paused = false;
    $("panel").hidden = true;
    wake();
  }
  function start() {
    g = L.create(opt, Math.random, lvl);
    opt.lvl = lvl;
    save();
    say(L.LEVELS[lvl].hint);
    msgT = 6;
  }
  function levels() {
    $("lvls").innerHTML = L.LEVELS.map((l, i) => {
      const b = opt.best?.[i];
      return `<button data-n="${i}" aria-pressed="${i === lvl}">${l.name}<small>${b ? +b[0] + " szt., " + fmt(+b[1]) : "bez wyniku"}</small></button>`;
    }).join("");
  }
  // wynik: najpierw liczba szczurow, potem czas
  function record() {
    const b = opt.best?.[lvl];
    if (!b || g.caught > b[0] || g.caught === b[0] && g.time < b[1]) { opt.best = { ...opt.best, [lvl]: [g.caught, g.time] }; save(); }
  }
  $("lvls").onclick = e => {
    const b = e.target.closest("button");
    if (!b) return;
    lvl = +b.dataset.n;
    start();
    resume();
  };
  $("open").onclick = pause;
  $("play").onclick = resume;
  $("again").onclick = () => { start(); resume(); };
  const PARAMS = ["leash", "lamp", "dogspeed", "bubble", "sound"];
  function sync() {
    for (const k of PARAMS) {
      const e = $("p-" + k);
      if (e.type === "checkbox") e.checked = opt[k];
      else { e.value = opt[k]; e.parentNode.querySelector("output").textContent = String(opt[k]).replace(".", ","); }
    }
  }
  const save = () => { try { localStorage.setItem(STORE, JSON.stringify(opt)); } catch {} };
  for (const k of PARAMS) $("p-" + k).addEventListener("input", e => {
    opt[k] = e.target.type === "checkbox" ? e.target.checked : +e.target.value;
    sync();
    save();
    L.refresh(g);
  });
  $("reset").onclick = () => { Object.assign(opt, DEF); /* wyniki zostaja */ sync(); save(); L.refresh(g); };

  const SAY = {
    lamp: () => "Lampa zapalona. Olej: " + g.oil, lampoff: () => "Lampa zgaszona. Olej: " + g.oil,
    escape: () => "Szczur uciekł do nory!",
    nooil: () => "Brak oleju. Zgaś inną lampę", recall: () => "Bodo, do nogi!",
  };
  const put = (e, s) => { if (e.textContent !== s) e.textContent = s; };
  function hud() {
    const d = g.dog, x = floor(d.x), y = floor(d.y), near = L.nearlamp(g);
    put($("rats"), g.caught + "/" + g.need);
    put($("oil"), String(g.oil));
    put($("time"), fmt(g.time));
    put($("leash").lastElementChild, g.fromman[y * L.W + x] + "/" + L.range(L.level(g, x, y), opt.leash));
    $("leash").classList.toggle("end", !!(d.edge || d.pulled));
    $("lamp").classList.toggle("near", !!near && (near.lit || g.oil > 0));
    put($("lamp"), near?.lit ? "Zgaś" : near ? "Zapal" : "Lampa");
    $("howl").classList.toggle("tired", !!d.tired);
    $("howl").firstElementChild.style.transform = `scaleX(${d.stamina / 100})`;
  }

  let last = 0;
  function frame(t) {
    let dt = min(.1, (t - last) / 1000 || 0);
    last = t;
    if (!paused) {
      clock += dt;
      msgT -= dt;
      if (msgT <= 0) put($("msg"), "");
      const i = input();
      // stale kroki, zeby wolny telefon nie zmienial zasad
      for (; dt > 0; dt -= 1 / 30) {
        L.update(g, min(dt, 1 / 30), i);
        i.club = i.lamp = i.bark = i.recall = false;
      }
      for (const e of g.events) { play(e); if (SAY[e]) say(SAY[e]()); }
      g.events = [];
      howlSound(g.howling);
      if (g.won) record();
      const sum = `Złapane ${g.caught} z ${g.total}, uciekło ${g.escaped}. Czas ${fmt(g.time)}.`;
      if (g.won) show(g.caught === g.total ? "Komplet!" : "Plansza zaliczona", sum, false, lvl + 1 < L.LEVELS.length ? "Następna plansza" : "Pierwsza plansza");
      else if (g.lost) show("Za dużo uciekło", sum + " Oświetl nory, zanim puścisz psa.", false, "Spróbuj znowu");
    }
    hud();
    draw();
    requestAnimationFrame(frame);
  }

  function boot(saved) {
    start();
    // nowa wersja strony nie kasuje trwajacej gry
    if (saved?.g?.man && saved.g.map) { lvl = saved.g.level; g = { ...saved.g, p: opt, rng: Math.random, events: [] }; L.refresh(g); }
    sync();
    levels();
    fit();
    window.claude?.hot?.snapshot?.(() => ({ g: { ...g, p: null, rng: null } }));
    requestAnimationFrame(frame);
  }
  window.claude?.hot?.ready ? window.claude.hot.ready(boot) : boot(window.claude?.hot?.data);
}
