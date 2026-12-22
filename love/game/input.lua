-- Pad (nazwy SDL) + klawiatura do testow na komputerze.
local M = { swap = false }
local DEAD, TRIG = .25, .4
M.BUTTONS = { "dpup", "dpdown", "dpleft", "dpright", "a", "b", "x", "y",
  "leftshoulder", "rightshoulder", "L2", "R2", "leftstick", "rightstick", "back", "start" }
M.LABEL = { dpup = "góra", dpdown = "dół", dpleft = "lewo", dpright = "prawo", a = "A", b = "B", x = "X", y = "Y",
  leftshoulder = "L1", rightshoulder = "R1", L2 = "L2", R2 = "R2", leftstick = "L3", rightstick = "R3",
  back = "SELECT", start = "START" }
local KEYS = { a = { "j" }, x = { "k" }, b = { "escape" }, y = { "u" }, leftshoulder = { "q" }, rightshoulder = { "e" },
  L2 = { "space" }, R2 = { "lshift" }, start = { "return" }, back = { "tab" },
  dpup = { "w" }, dpdown = { "s" }, dpleft = { "a" }, dpright = { "d" } }
local SWAP = { a = "b", b = "a", x = "y", y = "x" }

local function pads()
  local r = {}
  for _, j in ipairs(love.joystick.getJoysticks()) do
    if j:isGamepad() then r[#r + 1] = j end
  end
  return r
end

-- surowy stan przycisku, bez zamiany A/B
function M.raw(b)
  for _, k in ipairs(KEYS[b] or {}) do if love.keyboard.isDown(k) then return true end end
  for _, j in ipairs(pads()) do
    if b == "L2" or b == "R2" then
      -- SDL podaje trigger jako os takze wtedy, gdy sprzetowo jest zwyklym przyciskiem
      if j:getGamepadAxis(b == "L2" and "triggerleft" or "triggerright") > TRIG then return true end
    elseif j:isGamepadDown(b) then
      return true
    end
  end
  return false
end

function M.down(b) return M.raw(M.swap and SWAP[b] or b) end

function M.stick(side)
  local x, y = 0, 0
  for _, j in ipairs(pads()) do
    local a, b = j:getGamepadAxis(side .. "x"), j:getGamepadAxis(side .. "y")
    if a * a + b * b > x * x + y * y then x, y = a, b end
  end
  if side == "right" then
    local d = love.keyboard.isDown
    if d("left") then x = -1 end
    if d("right") then x = 1 end
    if d("up") then y = -1 end
    if d("down") then y = 1 end
  else
    if M.raw("dpleft") then x = -1 end
    if M.raw("dpright") then x = 1 end
    if M.raw("dpup") then y = -1 end
    if M.raw("dpdown") then y = 1 end
  end
  local n = math.sqrt(x * x + y * y)
  if n < DEAD then return 0, 0 end
  local s = math.min(1, (n - DEAD) / (1 - DEAD - .1))
  return x / n * s, y / n * s
end

-- nacisniecia: raz na klatke
local was, now = {}, {}
function M.poll()
  for _, b in ipairs(M.BUTTONS) do was[b], now[b] = now[b], M.down(b) end
end
function M.pressed(b) return now[b] and not was[b] end
function M.held(b) return now[b] end

return M
