-- luajit tests/logic_test.lua (z katalogu repo)
package.path = "love/game/?.lua;tests/?.lua;" .. package.path
local L = require("logic")
local bot = require("bot")
local function params(t)
  local p = {}
  for k, v in pairs(L.DEFAULTS) do p[k] = v end
  for k, v in pairs(t or {}) do p[k] = v end
  return p
end
local function inp(t)
  local i = { mx = 0, my = 0, dx = 0, dy = 0 }
  for k, v in pairs(t or {}) do i[k] = v end
  return i
end
local function tile(e) return math.floor(e.x), math.floor(e.y) end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local tests = {}

function tests.plansza()
  for n, lv in ipairs(L.LEVELS) do
    assert(#lv.map == L.H)
    for i, r in ipairs(lv.map) do assert(#r == L.W, "wiersz " .. i) end
    local g = L.new(params(), nil, n)
    assert(g.need <= g.total)
    for y = 0, L.H - 1 do for x = 0, L.W - 1 do
      if not L.solid(g, x, y) then assert(g.fromman[y * L.W + x], "nieosiagalne pole " .. x .. "," .. y) end
    end end
  end
end

function tests.zasieg()
  assert(L.range(3, 10) == 10 and L.range(2, 10) == 6 and L.range(1, 10) == 3 and L.range(0, 10) == 1)
end

function tests.banka_rosnie_od_lampy()
  local g = L.new(params(), nil, 3)
  local before = count(g.bubble)
  g.lamps[1].lit = true
  L.refresh(g)
  assert(count(g.bubble) > before)
  for k in pairs(g.bubble) do
    assert(g.fromman[k] <= math.max(L.range(g.light[k] or 0, 10), 0))
  end
end

function tests.pies_nie_wyjdzie_z_banki()
  local g = L.new(params(), math.random, 3)
  for i = 1, 600 do
    L.update(g, 1 / 60, inp { dx = 1 })
    assert(L.inbubble(g, tile(g.dog)))
  end
  assert(g.dog.edge, "brak sygnalu konca smyczy")
end

function tests.zgaszenie_lampy_sciaga_psa()
  local g = L.new(params(), nil, 3)
  g.man.x, g.man.y, g.dog.x, g.dog.y = 6.5, 2.5, 6.5, 2.5
  L.update(g, 1 / 60, inp { lamp = true })
  assert(g.oil == L.LEVELS[3].oil - 1 and g.lamps[1].lit)
  for i = 1, 200 do L.update(g, 1 / 60, inp { dx = 1 }) end
  local far = g.fromman[math.floor(g.dog.y) * L.W + math.floor(g.dog.x)]
  assert(far > 3, "pies doszedl tylko na " .. far)
  L.update(g, 1 / 60, inp { lamp = true })
  assert(g.oil == L.LEVELS[3].oil and g.dog.pulled)
  for i = 1, 200 do L.update(g, 1 / 60, inp()) end
  assert(not g.dog.pulled)
end

function tests.brak_oleju()
  local g = L.new(params(), nil, 3)
  g.oil, g.man.x, g.man.y = 0, 6.5, 2.5
  L.update(g, 1 / 60, inp { lamp = true })
  assert(not g.lamps[1].lit and g.oil == 0)
end

function tests.szczur_nie_wejdzie_na_jasne()
  for seed = 1, 10 do
    math.randomseed(seed)
    local g = L.new(params(), math.random, 3)
    for _, l in ipairs(g.lamps) do l.lit = true end
    L.refresh(g)
    local was = {}
    for i = 1, 2000 do
      for _, r in ipairs(g.rats) do was[r] = { r.tx, r.ty, L.level(g, r.tx, r.ty) } end
      L.update(g, 1 / 30, inp())
      for _, r in ipairs(g.rats) do
        if (r.tx ~= was[r][1] or r.ty ~= was[r][2]) and was[r][3] < 3 then
          assert(L.level(g, r.tx, r.ty) < 3)
        end
        assert(not L.solid(g, r.tx, r.ty))
      end
    end
  end
end

function tests.wycie_meczy()
  local g = L.new(params(), nil, 3)
  for i = 1, 60 * 5 do L.update(g, 1 / 60, inp { howl = true }) end
  assert(g.dog.tired or g.dog.stamina < 40)
end

-- wynik bota: ile wygranych na 8 prob
local function wins(n, lamps, plan)
  local w = 0
  for seed = 1, 8 do
    local _, _, _, g = bot.run(params(), lamps, seed, 120, n, plan)
    if g.won then w = w + 1 end
  end
  return w
end

function tests.swiatlo_decyduje_o_wyniku()
  local a, b = wins(1, true), wins(1, false)
  local c, d = wins(2, true, { 2, 3 }), wins(2, false)
  local e, f = wins(3, true), wins(3, false)
  print(string.format("   bot, wygrane na 8 (z lampami / bez): %d/%d  %d/%d  %d/%d", a, b, c, d, e, f))
  assert(a == 8 and c == 8 and e >= 6, "plansza za trudna")
  assert(b < a and d < c and f < e, "swiatlo nie pomaga")
end

local function chase(light)
  local g = L.new(params(), math.random, 2)
  g.rats = { g.rats[1] }
  g.need = 1
  local r = g.rats[1]
  r.x, r.y, r.tx, r.ty = 15.5, 4.5, 15, 4
  g.man.x, g.man.y, g.dog.x, g.dog.y = 13.5, 3.5, 14.5, 2.5
  g.lamps[2].lit = light
  local seen = false
  for _ = 1, 240 do
    L.update(g, 1 / 60, inp { howl = true })
    for _, e in ipairs(g.events) do seen = seen or e == "escape" end
    g.events = {}
  end
  return g, seen
end

function tests.nora_i_swiatlo()
  local g, seen = chase(false)
  assert(seen and g.escaped == 1 and g.lost, "szczur nie uciekl do ciemnej nory")
  g, seen = chase(true)
  assert(not seen and not g.lost, "szczur uciekl do oswietlonej nory")
end

function tests.pan_nie_wejdzie_w_kanalik()
  local g = L.new(params(), nil, 3)
  g.man.x, g.man.y = 6.5, 2.5
  for _ = 1, 120 do L.update(g, 1 / 60, inp { mx = 1 }) end
  assert(g.man.x < 7)
end

function tests.pies_trafia_w_kanalik_mimo_przesuniecia()
  for _, y in ipairs { 2.05, 2.31, 2.5, 2.75, 2.95 } do
    local g = L.new(params(), nil, 3)
    g.rats = { g.rats[#g.rats] }
    g.lamps[1].lit = true
    g.man.x, g.man.y, g.dog.x, g.dog.y = 5.5, 2.5, 6.5, y
    for _ = 1, 60 do L.update(g, 1 / 60, inp { dx = 1, dy = .1 }) end
    assert(g.dog.x > 8, "pies utknal przy y=" .. y)
  end
end

function tests.kazdy_kanalik_w_zasiegu_z_lampa()
  local seen = {}
  for li = 1, 4 do
    local g = L.new(params(), nil, 3)
    local l = g.lamps[li]
    l.lit, g.man.x, g.man.y = true, l.x + .5, l.y + .5
    L.refresh(g)
    for k in pairs(g.bubble) do seen[k] = true end
  end
  local g = L.new(params(), nil, 3)
  for k, low in pairs(g.low) do assert(not low or seen[k], "poza zasiegiem: " .. k) end
end

local bad = 0
for name, f in pairs(tests) do
  local ok, e = pcall(f)
  print((ok and "ok   " or "BLAD ") .. name .. (ok and "" or ": " .. e))
  if not ok then bad = bad + 1 end
end
os.exit(bad == 0 and 0 or 1)
