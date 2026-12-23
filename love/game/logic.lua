-- Zasady gry bez grafiki i bez LOVE (testy: luajit tests/logic_test.lua).
-- Jednostka = pole planszy; pole (x,y) zajmuje [x,x+1) na [y,y+1), srodek to +0.5.
local L = {}

L.VERSION = "0.2"
L.W, L.H = 20, 14
-- P Ulrich, D Bodo, L lampa, O nora, r szczur; = niski kanalik (tylko pies i szczury), R szczur w kanaliku
L.LEVELS = {
  { name = "Piwnica", oil = 1, need = 4, hint = "Zapal lampę, a Bodo sięgnie głębiej. Zgaszona oddaje olej.", map = {
    "####################",
    "####################",
    "####################",
    "#P.....#############",
    "#D.....#===#########",
    "#......#=R=#########",
    "#.....L====###===###",
    "#......#=R=###=R=###",
    "#..r...#===###===###",
    "#......########=####",
    "#..............L...#",
    "#..................#",
    "####################",
    "####################",
  } },
  { name = "Spichlerz", oil = 2, need = 4, hint = "Spłoszony szczur biegnie do nory. Światło zamyka norę.", map = {
    "####################",
    "#......######......#",
    "#......######......#",
    "#......######......#",
    "#.....L==R=R=L..O..#",
    "#......######......#",
    "###.############.###",
    "#......######......#",
    "#..O..L=R=R==L.....#",
    "#......######......#",
    "#......######......#",
    "#..P...........r...#",
    "#..D...............#",
    "####################",
  } },
  { name = "Kanały", oil = 2, need = 5, hint = "Więcej nor niż oleju. Przenoś światło tam, gdzie polujesz.", map = {
    "####################",
    "#P.....######......#",
    "#D....L==R===L.....#",
    "#......#=##=#......#",
    "#......#=##=#....O.#",
    "###.####R##R####.###",
    "#......#=##=#......#",
    "#..r..L==R===L..r..#",
    "#......#=##=#......#",
    "#.O....#=R==#......#",
    "###.############.###",
    "#........L.........#",
    "#..........O.......#",
    "####################",
  } },
}

L.DEFAULTS = { leash = 10, lamp = 4, dogspeed = 6 }
-- strojenie: szczur ucieka szybciej niz pan chodzi, wiec lapie glownie pies
L.T = { man = 3.2, rat = 4.4, sight = 4, mansight = 3, squeeze = 1.2, smell = 9 }
local T, R = L.T, 0.3
local BARK_CD, STUN, REVEAL, HOWL_R = 1, 1.2, 2, 7
local N4 = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local floor, abs, sqrt, max, min = math.floor, math.abs, math.sqrt, math.max, math.min

local finish
local function key(x, y) return y * L.W + x end
local function tile(e) return floor(e.x), floor(e.y) end
local function dist(a, b) return sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end

-- zasieg smyczy na polu o danej jasnosci: 3 jasno, 2 polmrok, 1 ciemno, 0 mrok
function L.range(level, leash)
  if level == 3 then return leash end
  if level == 2 then return floor(leash * .6 + .5) end
  if level == 1 then return floor(leash * .3 + .5) end
  return 1
end

function L.new(params, rng, n)
  n = n or 1
  local lv = L.LEVELS[n]
  local g = {
    level = n, need = lv.need, holes = {}, escaped = 0, lost = false,
    p = params, rng = rng or math.random, solid = {}, low = {}, lamps = {}, rats = {},
    oil = lv.oil, caught = 0, time = 0, events = {}, won = false,
  }
  for y = 0, L.H - 1 do
    for x = 0, L.W - 1 do
      local c = lv.map[y + 1]:sub(x + 1, x + 1)
      g.solid[key(x, y)] = c == "#"
      g.low[key(x, y)] = c == "=" or c == "R"
      if c == "P" then
        g.man = { x = x + .5, y = y + .5, fx = 1, fy = 0, walk = 0, swing = 0 }
      elseif c == "D" then
        g.dog = { x = x + .5, y = y + .5, follow = true, walk = 0, bark = 0, stamina = 100, left = false }
      elseif c == "L" then
        g.lamps[#g.lamps + 1] = { x = x, y = y, lit = false }
      elseif c == "O" then
        g.holes[#g.holes + 1] = { x = x, y = y }
      elseif c == "r" or c == "R" then
        g.rats[#g.rats + 1] = { x = x + .5, y = y + .5, tx = x, ty = y, wait = 1, stun = 0, seen = 0, walk = 0, squeeze = 0 }
      end
    end
  end
  g.total = #g.rats
  L.refresh(g)
  return g
end

function L.solid(g, x, y)
  if x < 0 or y < 0 or x >= L.W or y >= L.H then return true end
  return g.solid[key(x, y)]
end

function L.lowtile(g, x, y) return g.low[key(x, y)] or false end

-- liczba krokow od pola (sx,sy) po wolnych polach
function L.steps(g, sx, sy, limit)
  local d, q, h = { [key(sx, sy)] = 0 }, { { sx, sy } }, 1
  while q[h] do
    local x, y = q[h][1], q[h][2]
    h = h + 1
    local v = d[key(x, y)]
    if not limit or v < limit then
      for _, n in ipairs(N4) do
        local a, b = x + n[1], y + n[2]
        if not L.solid(g, a, b) and not d[key(a, b)] then
          d[key(a, b)] = v + 1
          q[#q + 1] = { a, b }
        end
      end
    end
  end
  return d
end

local function spill(g, x, y, r3, r2, r1)
  for k, d in pairs(L.steps(g, x, y, r1)) do
    local v = d <= r3 and 3 or d <= r2 and 2 or 1
    g.light[k] = max(g.light[k] or 0, v)
  end
end

-- przelicza swiatlo, odleglosci od pana i banke zasiegu psa
function L.refresh(g)
  local mx, my = tile(g.man)
  local r = g.p.lamp
  g.light = {}
  for _, l in ipairs(g.lamps) do
    if l.lit then spill(g, l.x, l.y, r, r + 2, r + 4) end
  end
  spill(g, mx, my, 1, 2, 3)
  g.fromman = L.steps(g, mx, my)
  -- pies musi dojsc do celu polami, ktore same mieszcza sie w zasiegu
  g.bubble = { [key(mx, my)] = true }
  local q, h = { { mx, my } }, 1
  while q[h] do
    local x, y = q[h][1], q[h][2]
    h = h + 1
    for _, n in ipairs(N4) do
      local a, b = x + n[1], y + n[2]
      local k = key(a, b)
      if not L.solid(g, a, b) and not g.bubble[k] and g.fromman[k] <= L.range(g.light[k] or 0, g.p.leash) then
        g.bubble[k] = true
        q[#q + 1] = { a, b }
      end
    end
  end
end

function L.level(g, x, y) return g.light[key(x, y)] or 0 end
function L.inbubble(g, x, y) return g.bubble[key(x, y)] or false end

local function blocked(g, x, y, tall)
  for _, c in ipairs { { -R, -R }, { R, -R }, { -R, R }, { R, R } } do
    local a, b = floor(x + c[1]), floor(y + c[2])
    if L.solid(g, a, b) or tall and L.lowtile(g, a, b) then return true end
  end
end

local function move(g, e, dx, dy, leashed)
  local function ok(x, y)
    return not blocked(g, x, y, e == g.man) and (not leashed or L.inbubble(g, floor(x), floor(y)))
  end
  local ox, oy = e.x, e.y
  local fx, fy = ok(e.x + dx, e.y), ok(e.x, e.y + dy)
  if fx then e.x = e.x + dx end
  if ok(e.x, e.y + dy) then e.y = e.y + dy end
  -- naprowadzanie: zaczepiony o rog wejscia zsuwa sie na jego srodek
  local tx, ty = floor(e.x), floor(e.y)
  if not fx and abs(dx) > abs(dy) and ok(tx + (dx > 0 and 1.5 or -.5), ty + .5) then
    local c = ty + .5 - e.y
    local n = e.y + max(-abs(dx), min(abs(dx), c))
    if ok(e.x, n) then e.y = n end
  elseif not fy and abs(dy) > abs(dx) and ok(tx + .5, ty + (dy > 0 and 1.5 or -.5)) then
    local c = tx + .5 - e.x
    local n = e.x + max(-abs(dy), min(abs(dy), c))
    if ok(n, e.y) then e.x = n end
  end
  e.walk = e.walk + abs(e.x - ox) + abs(e.y - oy)
  return e.x ~= ox or e.y ~= oy
end

local function toward(g, e, x, y, s)
  local dx, dy = x - e.x, y - e.y
  local d = sqrt(dx * dx + dy * dy)
  if d < .01 then return end
  s = min(s, d)
  if abs(dx) > .05 and e.left ~= nil then e.left = dx < 0 end
  move(g, e, dx / d * s, dy / d * s)
end

-- krok psa w strone pana najkrotsza droga
local function home(g, dog, s)
  local x, y = tile(dog)
  local v = g.fromman[key(x, y)]
  if v == 0 then return toward(g, dog, g.man.x, g.man.y, s) end
  for _, n in ipairs(N4) do
    if g.fromman[key(x + n[1], y + n[2])] == v - 1 and not L.solid(g, x + n[1], y + n[2]) then
      return toward(g, dog, x + n[1] + .5, y + n[2] + .5, s)
    end
  end
end

local function emit(g, e) g.events[#g.events + 1] = e end

-- plansza konczy sie, gdy nie ma juz szczurow albo celu nie da sie osiagnac
function finish(g)
  if g.caught + #g.rats < g.need then
    g.lost = true
    emit(g, "lose")
  elseif #g.rats == 0 then
    g.won = true
    emit(g, "win")
  end
end

local function catch(g, i, how)
  table.remove(g.rats, i)
  g.caught = g.caught + 1
  emit(g, how)
  finish(g)
end

function L.nearlamp(g)
  local best, bd
  for _, l in ipairs(g.lamps) do
    local d = dist(g.man, { x = l.x + .5, y = l.y + .5 })
    if d < 1.4 and (not bd or d < bd) then best, bd = l, d end
  end
  return best
end

-- odleglosc do najblizszej nory po polach, na ktore szczur wejdzie (jasne odpadaja)
local function tohole(g)
  local d, q, h = {}, {}, 1
  for _, o in ipairs(g.holes) do
    if L.level(g, o.x, o.y) < 3 then
      d[key(o.x, o.y)] = 0
      q[#q + 1] = { o.x, o.y }
    end
  end
  while q[h] do
    local x, y = q[h][1], q[h][2]
    h = h + 1
    for _, n in ipairs(N4) do
      local a, b = x + n[1], y + n[2]
      if not L.solid(g, a, b) and not d[key(a, b)] and L.level(g, a, b) < 3 then
        d[key(a, b)] = d[key(x, y)] + 1
        q[#q + 1] = { a, b }
      end
    end
  end
  return d
end

-- jak dobre jest pole dla uciekajacego szczura: daleko od psa i pana, blisko nory
local function safety(g, x, y, fromdog, hole, bolt)
  local k = key(x, y)
  local v = fromdog[k] + min(3, dist({ x = x + .5, y = y + .5 }, g.man))
  if bolt then v = v - 2.5 * min(hole[k] or 20, 20) end
  return v
end

local function updrat(g, r, dt, fromdog, hole)
  r.stun, r.seen = r.stun - dt, r.seen - dt
  if r.stun > 0 then return end
  local dd = dist(r, g.dog)
  local howl = g.howling and dd < HOWL_R
  local scared = howl or dd < T.sight or dist(r, g.man) < T.mansight
  local cx, cy = r.tx + .5, r.ty + .5
  local s = T.rat * (howl and 1.3 or scared and 1 or .35) * dt
  local dx, dy = cx - r.x, cy - r.y
  local d = sqrt(dx * dx + dy * dy)
  if d > s then
    r.x, r.y, r.walk = r.x + dx / d * s, r.y + dy / d * s, r.walk + s
    if abs(dx) > .05 then r.left = dx < 0 end
    return
  end
  r.x, r.y = cx, cy
  -- przed psem szczur ucieka do nory, jesli ma ja blisko; przeciskanie sie chwile trwa
  local hd = hole[key(r.tx, r.ty)]
  local bolt = hd and hd <= T.smell and (howl or dd < T.sight)
  if hd == 0 and (bolt or r.squeeze > 0) then
    r.squeeze = r.squeeze + dt
    r.gone = r.squeeze > T.squeeze
    return
  end
  r.squeeze = 0
  r.wait = r.wait - dt
  local here = L.level(g, r.tx, r.ty)
  if not scared and here < 3 and r.wait > 0 then return end
  -- wybor nastepnego pola; na jasne pole szczur nie wejdzie z ciemniejszego
  local opts, best, bv = {}, nil, nil
  for _, n in ipairs(N4) do
    local x, y = r.tx + n[1], r.ty + n[2]
    if not L.solid(g, x, y) and not (here < 3 and L.level(g, x, y) == 3) then
      opts[#opts + 1] = { x, y }
      local v = safety(g, x, y, fromdog, hole, bolt) + g.rng() * .5
      if not bv or v > bv then best, bv = opts[#opts], v end
    end
  end
  if scared then
    if best and bv > safety(g, r.tx, r.ty, fromdog, hole, bolt) then r.tx, r.ty = best[1], best[2] end
  elseif #opts > 0 then
    local o = opts[min(#opts, floor(g.rng() * #opts) + 1)]
    r.tx, r.ty = o[1], o[2]
    r.wait = g.rng() * 1.2
  end
end

-- inp: mx,my (Ulrich), dx,dy (Bodo), club, lamp, bark, recall (nacisniecia), howl (trzymane)
function L.update(g, dt, inp)
  if g.won or g.lost then return end
  local man, dog = g.man, g.dog
  g.time = g.time + dt
  man.swing, dog.bark = man.swing - dt, dog.bark - dt

  if inp.mx ~= 0 or inp.my ~= 0 then
    local n = sqrt(inp.mx ^ 2 + inp.my ^ 2)
    man.fx, man.fy = inp.mx / n, inp.my / n
    if abs(man.fx) > .2 then man.left = man.fx < 0 end
    move(g, man, inp.mx * T.man * dt, inp.my * T.man * dt)
  end
  if inp.lamp then
    local l = L.nearlamp(g)
    if l and l.lit then
      l.lit, g.oil = false, g.oil + 1
      emit(g, "lampoff")
    elseif l and g.oil > 0 then
      l.lit, g.oil = true, g.oil - 1
      emit(g, "lamp")
    elseif l then
      emit(g, "nooil")
    end
  end
  L.refresh(g)

  -- Bodo
  local s = g.p.dogspeed * dt
  local wants = inp.dx ~= 0 or inp.dy ~= 0
  if wants then dog.follow = false end
  if inp.recall then
    dog.follow = true
    emit(g, "recall")
  end
  dog.pulled = not L.inbubble(g, tile(dog))
  dog.edge = false
  g.howling = false
  if dog.pulled then
    home(g, dog, s)
  elseif inp.howl and dog.stamina > 0 and not dog.tired then
    g.howling = true
    dog.stamina = dog.stamina - 25 * dt
    if dog.stamina <= 0 then dog.stamina, dog.tired = 0, true end
  elseif wants then
    if abs(inp.dx) > .2 then dog.left = inp.dx < 0 end
    local ax, ay = floor(dog.x + (inp.dx > .3 and .6 or inp.dx < -.3 and -.6 or 0)),
      floor(dog.y + (inp.dy > .3 and .6 or inp.dy < -.3 and -.6 or 0))
    move(g, dog, inp.dx * s, inp.dy * s, true)
    dog.edge = not L.solid(g, ax, ay) and not L.inbubble(g, ax, ay)
  elseif dog.follow and dist(dog, man) > 1.1 then
    home(g, dog, s)
  end
  if not g.howling then
    dog.stamina = min(100, dog.stamina + 12 * dt)
    if dog.stamina > 30 then dog.tired = false end
  end
  if inp.bark and dog.bark <= 0 then
    dog.bark = BARK_CD
    emit(g, "bark")
    for _, r in ipairs(g.rats) do
      local d = dist(r, dog)
      if d < 3 then r.stun = STUN end
      if d < 7 then r.seen = REVEAL end
    end
  end

  local fromdog = L.steps(g, tile(dog))
  local hole = tohole(g)
  for _, r in ipairs(g.rats) do updrat(g, r, dt, fromdog, hole) end
  for i = #g.rats, 1, -1 do
    if dist(g.rats[i], dog) < .65 then catch(g, i, "bite") end
  end
  for i = #g.rats, 1, -1 do
    if g.rats[i].gone then
      table.remove(g.rats, i)
      g.escaped = g.escaped + 1
      emit(g, "escape")
      finish(g)
    end
  end
  if inp.club and man.swing <= -.15 then
    man.swing = .15
    emit(g, "swing")
    local head = { x = man.x + man.fx * .7, y = man.y + man.fy * .7 }
    for i = #g.rats, 1, -1 do
      if dist(g.rats[i], head) < .8 then catch(g, i, "club") end
    end
  end
end

return L
