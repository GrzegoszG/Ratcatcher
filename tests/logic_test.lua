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
  assert(#L.MAP == L.H)
  for i, r in ipairs(L.MAP) do assert(#r == L.W, "wiersz " .. i) end
  local g = L.new(params())
  for y = 0, L.H - 1 do for x = 0, L.W - 1 do
    if not L.solid(g, x, y) then assert(g.fromman[y * L.W + x], "nieosiagalne pole " .. x .. "," .. y) end
  end end
end

function tests.zasieg()
  assert(L.range(3, 10) == 10 and L.range(2, 10) == 6 and L.range(1, 10) == 3 and L.range(0, 10) == 1)
end

function tests.banka_rosnie_od_lampy()
  local g = L.new(params())
  local before = count(g.bubble)
  g.lamps[1].lit = true
  L.refresh(g)
  assert(count(g.bubble) > before)
  for k in pairs(g.bubble) do
    assert(g.fromman[k] <= math.max(L.range(g.light[k] or 0, 10), 0))
  end
end

function tests.pies_nie_wyjdzie_z_banki()
  local g = L.new(params(), math.random)
  for i = 1, 600 do
    L.update(g, 1 / 60, inp { dx = 1 })
    assert(L.inbubble(g, tile(g.dog)))
  end
  assert(g.dog.edge, "brak sygnalu konca smyczy")
end

function tests.zgaszenie_lampy_sciaga_psa()
  local g = L.new(params())
  g.man.x, g.man.y, g.dog.x, g.dog.y = 6.5, 2.5, 6.5, 2.5
  L.update(g, 1 / 60, inp { lamp = true })
  assert(g.oil == L.OIL - 1 and g.lamps[1].lit)
  for i = 1, 200 do L.update(g, 1 / 60, inp { dx = 1 }) end
  local far = g.fromman[math.floor(g.dog.y) * L.W + math.floor(g.dog.x)]
  assert(far > 3, "pies doszedl tylko na " .. far)
  L.update(g, 1 / 60, inp { lamp = true })
  assert(g.oil == L.OIL and g.dog.pulled)
  for i = 1, 200 do L.update(g, 1 / 60, inp()) end
  assert(not g.dog.pulled)
end

function tests.brak_oleju()
  local g = L.new(params())
  g.oil, g.man.x, g.man.y = 0, 6.5, 2.5
  L.update(g, 1 / 60, inp { lamp = true })
  assert(not g.lamps[1].lit and g.oil == 0)
end

function tests.szczur_nie_wejdzie_na_jasne()
  for seed = 1, 10 do
    math.randomseed(seed)
    local g = L.new(params(), math.random)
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
  local g = L.new(params())
  for i = 1, 60 * 5 do L.update(g, 1 / 60, inp { howl = true }) end
  assert(g.dog.tired or g.dog.stamina < 40)
end

-- bot gra z lampami i bez: z lampami musi skonczyc, a swiatlo ma realnie skracac gre
function tests.swiatlo_pomaga()
  local with, without = 0, 0
  for seed = 1, 6 do
    local t, _, left = bot.run(params(), true, seed)
    assert(left == 0, "bot z lampami nie skonczyl, seed " .. seed)
    with, without = with + t, without + bot.run(params(), false, seed)
  end
  print(string.format("   bot: z lampami %.0fs, bez lamp %.0fs (srednio, limit 240s)", with / 6, without / 6))
  assert(with < without * .8)
end

function tests.pan_nie_wejdzie_w_kanalik()
  local g = L.new(params())
  g.man.x, g.man.y = 6.5, 2.5
  for _ = 1, 120 do L.update(g, 1 / 60, inp { mx = 1 }) end
  assert(g.man.x < 7)
end

function tests.pies_trafia_w_kanalik_mimo_przesuniecia()
  for _, y in ipairs { 2.05, 2.31, 2.5, 2.75, 2.95 } do
    local g = L.new(params())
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
    local g = L.new(params())
    local l = g.lamps[li]
    l.lit, g.man.x, g.man.y = true, l.x + .5, l.y + .5
    L.refresh(g)
    for k in pairs(g.bubble) do seen[k] = true end
  end
  local g = L.new(params())
  for k, low in pairs(g.low) do assert(not low or seen[k], "poza zasiegiem: " .. k) end
end

local bad = 0
for name, f in pairs(tests) do
  local ok, e = pcall(f)
  print((ok and "ok   " or "BLAD ") .. name .. (ok and "" or ": " .. e))
  if not ok then bad = bad + 1 end
end
os.exit(bad == 0 and 0 or 1)
