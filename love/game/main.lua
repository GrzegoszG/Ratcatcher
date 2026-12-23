local L, I, S, SPR = require("logic"), require("input"), require("sound"), require("sprites")
local W, H, T = 640, 480, 32
local g, canvas, tiles, font, small, big
local screen, sel, msg, msgt, clock = "game", 1, "", 0, 0
local params, showbubble, lvl, best = {}, true, 1, {}
local seen, rawlog, exithold = {}, {}, 0
local lg

local PAL = { [0] = { 0, 0, 0 }, { 29, 43, 83 }, { 126, 37, 83 }, { 0, 135, 81 }, { 171, 82, 54 }, { 95, 87, 79 },
  { 194, 195, 199 }, { 255, 241, 232 }, { 255, 0, 77 }, { 255, 163, 0 }, { 255, 236, 39 }, { 0, 228, 54 },
  { 41, 173, 255 }, { 131, 118, 156 }, { 255, 119, 168 }, { 255, 204, 170 } }
-- mnozniki koloru dla mroku, ciemnosci, polmroku i jasnosci
local TINT = { [0] = { .13, .13, .24 }, { .34, .32, .48 }, { .66, .6, .6 }, { 1.0, .95, .8 } }

local MENU = {
  { "Wróć do gry" },
  { "Zacznij od nowa" },
  { "Smycz w jasnym świetle", "leash", 2, 16, 1 },
  { "Promień lampy", "lamp", 1, 6, 1 },
  { "Prędkość psa", "dogspeed", 3, 10, .5 },
  { "Plansza", "level" },
  { "Pokazuj zasięg psa", "bubble" },
  { "Zamień A/B i X/Y", "swap" },
  { "Ustawienia domyślne" },
  { "Test przycisków" },
  { "Wyjście" },
}

local function say(s) msg, msgt = s, 2.5 end

local function save()
  local o = {}
  for _, k in ipairs { "leash", "lamp", "dogspeed" } do o[#o + 1] = k .. "=" .. tostring(params[k]) end
  o[#o + 1] = "bubble=" .. tostring(showbubble)
  o[#o + 1] = "swap=" .. tostring(I.swap)
  for n, b in pairs(best) do o[#o + 1] = ("best%d=%d,%.1f"):format(n, b[1], b[2]) end
  love.filesystem.write("ustawienia.txt", table.concat(o, "\n"))
end

local function load()
  for k, v in pairs(L.DEFAULTS) do params[k] = v end
  for line in (love.filesystem.read("ustawienia.txt") or ""):gmatch("[^\n]+") do
    local k, v = line:match("^(%w+)=(.+)$")
    local b = v == "true"
    if k == "bubble" then showbubble = b
    elseif k == "swap" then I.swap = b
    elseif k and k:match("^best%d$") then
      local c, t = v:match("^(%d+),([%d.]+)$")
      if c then best[tonumber(k:sub(5))] = { tonumber(c), tonumber(t) } end
    elseif k and L.DEFAULTS[k] then params[k] = tonumber(v) or params[k] end
  end
end

local function restart()
  g = L.new(params, love.math.random, lvl)
  say(L.LEVELS[lvl].hint)
  msgt = 6
end

function love.load()
  lg = love.graphics
  lg.setDefaultFilter("nearest", "nearest")
  canvas = lg.newCanvas(W, H)
  local ttf = "DejaVuSans.ttf"
  font, small, big = lg.newFont(ttf, 15), lg.newFont(ttf, 12), lg.newFont(ttf, 28)
  tiles = {}
  for n, rows in pairs(SPR) do
    local d = love.image.newImageData(8, 8)
    for y = 1, 8 do
      for x = 1, 8 do
        local c = tonumber(rows[y]:sub(x, x), 16)
        local p = PAL[c]
        -- 0 jest przezroczyste, poza kaflami planszy
        d:setPixel(x - 1, y - 1, p[1] / 255, p[2] / 255, p[3] / 255, (c == 0 and n > 11) and 0 or 1)
      end
    end
    tiles[n] = lg.newImage(d)
  end
  S.load()
  love.mouse.setVisible(false)
  load()
  restart()
  for _, j in ipairs(love.joystick.getJoysticks()) do love.joystickadded(j) end
end

-- trafia do log.txt na konsoli, pomaga przy zlym mapowaniu
function love.joystickadded(j)
  print(("pad: %s | guid %s | gamepad %s | przyciski %d, osie %d"):format(j:getName(), j:getGUID(),
    tostring(j:isGamepad()), j:getButtonCount(), j:getAxisCount()))
end

local function enter(s)
  screen, sel, exithold = s, 1, 0
  if s == "test" then seen, rawlog = {}, {} end
end

local function updmenu()
  local n = #MENU
  if I.pressed("dpup") then sel = (sel - 2) % n + 1 end
  if I.pressed("dpdown") then sel = sel % n + 1 end
  local m = MENU[sel]
  local d = (I.pressed("dpright") and 1 or 0) - (I.pressed("dpleft") and 1 or 0)
  local ok = I.pressed("a")
  if m[3] and d ~= 0 then
    params[m[2]] = math.max(m[3], math.min(m[4], params[m[2]] + d * m[5]))
    save()
  elseif (m[2] and not m[3]) and (ok or d ~= 0) then
    if m[2] == "level" then
      lvl = (lvl - 1 + (d ~= 0 and d or 1)) % #L.LEVELS + 1
      restart()
    elseif m[2] == "bubble" then showbubble = not showbubble
    else I.swap = not I.swap end
    save()
  elseif ok then
    if sel == 1 then enter("game")
    elseif sel == 2 then restart() enter("game")
    elseif sel == 9 then
      for k, v in pairs(L.DEFAULTS) do params[k] = v end
      showbubble, I.swap = true, false
      save()
    elseif sel == 10 then enter("test")
    elseif sel == 11 then love.event.quit() end
    return
  end
  if I.pressed("b") or I.pressed("start") then enter("game") end
end

local function updtest(dt)
  for _, b in ipairs(I.BUTTONS) do
    if I.raw(b) and not seen[b] then
      seen[b] = true
      print("widze: " .. I.LABEL[b])
    end
  end
  for _, s in ipairs { "left", "right" } do
    local x, y = I.stick(s)
    -- krzyzak i klawiatura nie zaliczaja analogu
    for _, j in ipairs(love.joystick.getJoysticks()) do
      if j:isGamepad() and (math.abs(j:getGamepadAxis(s .. "x")) > .6 or math.abs(j:getGamepadAxis(s .. "y")) > .6) then
        seen[s] = true
      end
    end
  end
  exithold = I.raw("start") and exithold + dt or 0
  if exithold > 1 then enter("game") end
end

function love.joystickpressed(_, b)
  table.insert(rawlog, 1, "przycisk " .. b)
  rawlog[7] = nil
  if screen == "test" then print("surowy przycisk " .. b) end
end

-- najlepszy wynik: najpierw liczba szczurow, potem czas
local function record()
  local b = best[lvl]
  if not b or g.caught > b[1] or g.caught == b[1] and g.time < b[2] then
    best[lvl] = { g.caught, g.time }
    save()
  end
end

local SAY = {
  escape = function() return "Szczur uciekł do nory!" end,
  lamp = function() return "Lampa zapalona. Olej: " .. g.oil end,
  lampoff = function() return "Lampa zgaszona, olej wraca. Olej: " .. g.oil end,
  nooil = function() return "Brak oleju. Zgaś inną lampę (X)" end,
  recall = function() return "Bodo, do nogi!" end,
}

function love.update(dt)
  dt = math.min(dt, 1 / 20)
  clock, msgt = clock + dt, msgt - dt
  I.poll()
  local howl = false
  if screen == "menu" then updmenu()
  elseif screen == "test" then updtest(dt)
  elseif I.pressed("start") then enter("menu")
  elseif g.won or g.lost then
    if I.pressed("a") then
      if g.won then lvl = lvl % #L.LEVELS + 1 end
      restart()
    elseif I.pressed("x") then restart() end
  else
    local i = { club = I.pressed("a"), lamp = I.pressed("x"), bark = I.pressed("leftshoulder"),
      recall = I.pressed("rightshoulder"), howl = I.held("L2") or I.held("R2") }
    if I.pressed("y") then showbubble = not showbubble save() end
    i.mx, i.my = I.stick("left")
    i.dx, i.dy = I.stick("right")
    L.update(g, dt, i)
    for _, e in ipairs(g.events) do
      S.play(e)
      if SAY[e] then say(SAY[e]()) end
      if e == "win" then record() end
    end
    g.events = {}
    howl = g.howling
  end
  S.hold("howl", howl)
end

---------------------------------------------------------------- rysowanie

local function spr(n, x, y, flip, s)
  s = (s or 1) * 4
  lg.draw(tiles[n], math.floor(x), math.floor(y), 0, flip and -s or s, s, flip and 8 or 0, 0)
end

local function level(x, y)
  local v = L.level(g, x, y)
  if L.solid(g, x, y) then
    for a = -1, 1 do for b = -1, 1 do v = math.max(v, L.level(g, x + a, y + b)) end end
  end
  return v
end

local function text(s, x, y, f, c, align, w)
  lg.setFont(f)
  lg.setColor(c or { 1, 1, 1 })
  lg.printf(s, x, y, w or W - x, align or "left")
end

local GOLD, GREY, RED, GREEN, BLUE = { 1, .75, .2 }, { .6, .6, .65 }, { 1, .3, .4 }, { .3, .9, .4 }, { .3, .7, 1 }

local function clockstr(t) return ("%d:%02d"):format(math.floor(t / 60), math.floor(t) % 60) end

local function drawboard()
  for y = 0, L.H - 1 do
    for x = 0, L.W - 1 do
      local t = TINT[level(x, y)]
      lg.setColor(t)
      if L.solid(g, x, y) then
        spr(L.solid(g, x, y + 1) and 4 or 5, x * T, y * T)
      elseif L.lowtile(g, x, y) then
        -- niski kanalik: ciemniejsza podloga z murowanym obrzezem
        lg.setColor(t[1] * .6, t[2] * .6, t[3] * .75)
        spr(1, x * T, y * T)
        lg.setColor(t[1] * .55, t[2] * .45, t[3] * .4)
        for _, n in ipairs { { 0, -1, 0, 0, T, 5 }, { 0, 1, 0, T - 5, T, 5 }, { -1, 0, 0, 0, 5, T }, { 1, 0, T - 5, 0, 5, T } } do
          if L.solid(g, x + n[1], y + n[2]) then lg.rectangle("fill", x * T + n[3], y * T + n[4], n[5], n[6]) end
        end
      else
        spr((x * 7 + y * 13) % 11 == 0 and 2 or (x * 5 + y * 3) % 17 == 0 and 3 or 1, x * T, y * T)
      end
    end
  end
end

local function drawbubble()
  lg.setLineWidth(2)
  for y = 0, L.H - 1 do
    for x = 0, L.W - 1 do
      if L.inbubble(g, x, y) then
        lg.setColor(.3, .8, 1, .10)
        lg.rectangle("fill", x * T, y * T, T, T)
        lg.setColor(.4, .85, 1, g.dog.edge and .95 or .55)
        local a, b = x * T, y * T
        if not L.inbubble(g, x, y - 1) then lg.line(a, b + 1, a + T, b + 1) end
        if not L.inbubble(g, x, y + 1) then lg.line(a, b + T - 1, a + T, b + T - 1) end
        if not L.inbubble(g, x - 1, y) then lg.line(a + 1, b, a + 1, b + T) end
        if not L.inbubble(g, x + 1, y) then lg.line(a + T - 1, b, a + T - 1, b + T) end
      end
    end
  end
end

local function drawgame()
  lg.push()
  lg.translate(0, T)
  drawboard()
  if showbubble then drawbubble() end
  for _, o in ipairs(g.holes) do
    local x, y, shut = o.x * T + 16, o.y * T + 18, L.level(g, o.x, o.y) == 3
    lg.setColor(shut and { .75, .55, .25 } or { .8, .25, .3 })
    lg.ellipse("fill", x, y, 15, 11)
    lg.setColor(0, 0, 0)
    lg.ellipse("fill", x, y, 12, 8)
    if shut then
      -- swiatlo zamyka nore
      lg.setColor(1, .75, .25)
      for k = -6, 6, 6 do lg.rectangle("fill", x + k - 1, y - 9, 3, 18) end
    end
  end
  local near = L.nearlamp(g)
  for _, l in ipairs(g.lamps) do
    local x, y = l.x * T, l.y * T
    if l.lit then
      lg.setColor(1, .8, .3, .16 + .04 * math.sin(clock * 9 + l.y))
      lg.circle("fill", x + 16, y + 14, 22)
      lg.setColor(1, 1, 1)
    else
      lg.setColor(.5, .5, .6)
    end
    spr(13, x, y)
    if l == near then text("X", x - 16, y - 16, font, (g.oil > 0 or l.lit) and GOLD or RED, "center", T * 2) end
  end
  for _, r in ipairs(g.rats) do
    local v = L.level(g, math.floor(r.x), math.floor(r.y))
    local x, y = r.x * T - 16, r.y * T - 18
    if v > 0 or r.seen > 0 then
      lg.setColor(r.stun > 0 and { 1, 1, .5 } or v > 0 and TINT[math.max(v, 2)] or { .6, .5, .7 })
      spr(21 + math.floor(r.walk * 4) % 2, x, y, r.left)
    elseif (clock + r.x) % 2.2 < 1.4 then
      lg.setColor(1, .1, .3)
      lg.rectangle("fill", x + 12, y + 16, 3, 3)
      lg.rectangle("fill", x + 19, y + 16, 3, 3)
    end
  end
  local d, m = g.dog, g.man
  if d.pulled and clock % .3 < .2 then
    lg.setColor(1, .8, .3, .8)
    lg.line(m.x * T, m.y * T, d.x * T, d.y * T)
  end
  lg.setColor(1, 1, 1)
  spr(18 + math.floor(d.walk * 3) % 2, d.x * T - 16, d.y * T - 20, d.left)
  if g.howling then
    lg.setColor(.4, .8, 1, .7)
    for k = 0, 2 do lg.circle("line", d.x * T, d.y * T, (clock * 90 + k * 50) % 150 + 10) end
  elseif d.bark > .7 then
    text("HAU!", d.x * T - 40, d.y * T - 38, font, GOLD, "center", 80)
  end
  lg.setColor(1, 1, 1)
  spr(16 + math.floor(m.walk * 3) % 2, m.x * T - 16, m.y * T - 22, m.left)
  if m.swing > 0 then
    lg.setLineWidth(3)
    local a = math.atan2(m.fy, m.fx)
    lg.arc("line", "open", m.x * T, m.y * T - 4, 26, a - .9, a + .9)
  end
  lg.pop()

  -- pasek u gory
  lg.setColor(.06, .06, .1)
  lg.rectangle("fill", 0, 0, W, T)
  lg.setColor(1, 1, 1)
  spr(21, 2, -4)
  text(g.caught .. "/" .. g.need, 38, 6, font, g.caught >= g.need and GREEN or nil)
  lg.setColor(1, 1, 1)
  spr(13, 88, 0)
  text("x" .. g.oil, 120, 6, font)
  lg.setColor(1, 1, 1)
  spr(18, 160, -4)
  lg.setColor(.2, .2, .3)
  lg.rectangle("fill", 198, 11, 80, 10)
  lg.setColor(d.tired and RED or BLUE)
  lg.rectangle("fill", 198, 11, .8 * d.stamina, 10)
  local dx, dy = math.floor(d.x), math.floor(d.y)
  local far = g.fromman[dy * L.W + dx]
  text(("smycz %d/%d"):format(far, L.range(L.level(g, dx, dy), params.leash)), 296, 6, font, (d.edge or d.pulled) and RED or BLUE)
  text(clockstr(g.time), 430, 6, font)
  text("v" .. L.VERSION .. "  START: menu", 480, 8, small, GREY, "right", 154)
  if msgt > 0 then
    lg.setColor(0, 0, 0, .75)
    lg.rectangle("fill", 0, H - 26, W, 26)
    text(msg, 0, H - 23, font, GOLD, "center", W)
  end
  if g.won or g.lost then
    lg.setColor(0, 0, 0, .8)
    lg.rectangle("fill", 0, 140, W, 180)
    local full = g.caught == g.total
    text(g.lost and "Za dużo uciekło" or full and "Komplet!" or "Plansza zaliczona", 0, 156, big, g.lost and RED or GOLD, "center", W)
    text(("Złapane %d z %d, uciekło %d. Czas %s"):format(g.caught, g.total, g.escaped, clockstr(g.time)), 0, 200, font, nil, "center", W)
    local b = best[lvl]
    if b then text(("Rekord: %d z %d, %s"):format(b[1], g.total, clockstr(b[2])), 0, 226, font, GREY, "center", W) end
    text(g.lost and "A: spróbuj znowu     START: menu" or "A: następna plansza     X: jeszcze raz     START: menu", 0, 278, font, GREY, "center", W)
  end
end

local function drawmenu()
  lg.setColor(0, 0, 0, .85)
  lg.rectangle("fill", 0, 0, W, H)
  text("Szczurołap v" .. L.VERSION, 0, 14, big, GOLD, "center", W)
  for i, m in ipairs(MENU) do
    local y = 58 + i * 23
    local c = i == sel and GOLD or GREY
    if i == sel then text(">", 96, y, font, c) end
    text(m[1], 116, y, font, c)
    local v
    if m[2] == "level" then v = lvl .. ". " .. L.LEVELS[lvl].name elseif m[2] == "bubble" then v = showbubble elseif m[2] == "swap" then v = I.swap elseif m[2] then v = params[m[2]] end
    if type(v) == "boolean" then v = v and "tak" or "nie" end
    if v then text((m[3] and "< %s >" or "%s"):format(v), 400, y, font, c, "center", 150) end
  end
  text("Lewy analog / krzyżak: Ulrich      Prawy analog: Bodo\nL1: szczek (ogłusza)   R1: do nogi   L2 / R2: wycie (płoszy)\n"
    .. "A: pałka   X: zapal lub zgaś lampę   Y: pokaż / ukryj zasięg\nW kanaliki wchodzi tylko pies. Światło zamyka nory.", 0, 356, font, nil, "center", W)
  text("Komputer: WASD, strzałki, J, K, U, Q, E, spacja, Enter", 0, 450, small, GREY, "center", W)
end

local function chip(id, label, x, y, w, on)
  lg.setColor(on and GREEN or seen[id] and { .15, .4, .2 } or { .18, .18, .25 })
  lg.rectangle("fill", x, y, w, 34, 5)
  text(label, x, y + 8, font, on and { 0, 0, 0 } or { 1, 1, 1 }, "center", w)
end

local function drawtest()
  lg.clear(.05, .05, .09)
  text("Test przycisków", 0, 12, big, GOLD, "center", W)
  text("Naciśnij wszystko po kolei. Zielone = gra widzi przycisk.", 0, 52, font, GREY, "center", W)
  local at = { L2 = { 40, 84 }, leftshoulder = { 40, 124 }, R2 = { 520, 84 }, rightshoulder = { 520, 124 },
    back = { 230, 104 }, start = { 330, 104 }, dpup = { 80, 176 }, dpleft = { 34, 214 }, dpright = { 126, 214 },
    dpdown = { 80, 252 }, y = { 480, 176 }, x = { 434, 214 }, b = { 526, 214 }, a = { 480, 252 },
    leftstick = { 200, 252 }, rightstick = { 360, 252 } }
  for _, b in ipairs(I.BUTTONS) do chip(b, I.LABEL[b], at[b][1], at[b][2], 80, I.raw(b)) end
  for s, x in pairs { left = 240, right = 400 } do
    local a, b = I.stick(s)
    lg.setColor(seen[s] and GREEN or GREY)
    lg.setLineWidth(2)
    lg.circle("line", x, 206, 32)
    lg.setColor(1, 1, 1)
    lg.circle("fill", x + a * 26, 206 + b * 26, 7)
  end
  local y = 304
  local js = love.joystick.getJoysticks()
  if #js == 0 then text("Nie widzę pada (działa tylko klawiatura).", 30, y, font, RED) end
  for n, j in ipairs(js) do
    if n > 2 then break end
    text(("%s: %s"):format(j:getName(), j:isGamepad() and "rozpoznany" or "NIEROZPOZNANY, potrzebne mapowanie"), 30, y, small,
      j:isGamepad() and GREEN or RED)
    local ax = {}
    for a = 1, math.min(j:getAxisCount(), 8) do ax[a] = ("%d:%.1f"):format(a, j:getAxis(a)) end
    text("osie  " .. table.concat(ax, "  "), 30, y + 18, small, GREY)
    y = y + 42
  end
  text("ostatnie: " .. (#rawlog > 0 and table.concat(rawlog, ", ") or "-"), 30, 396, small, GREY)
  text("Przytrzymaj START, żeby wyjść", 0, 440, font, GOLD, "center", W)
  lg.setColor(GOLD)
  lg.rectangle("fill", 220, 464, 200 * math.min(1, exithold), 4)
end

function love.draw()
  lg.setCanvas(canvas)
  lg.clear(0, 0, 0)
  if screen == "test" then drawtest() else
    drawgame()
    if screen == "menu" then drawmenu() end
  end
  lg.setCanvas()
  lg.setColor(1, 1, 1)
  local w, h = lg.getDimensions()
  local s = math.min(w / W, h / H)
  if s >= 1 then s = math.floor(s * 2) / 2 end
  lg.draw(canvas, math.floor((w - W * s) / 2), math.floor((h - H * s) / 2), 0, s, s)
end
