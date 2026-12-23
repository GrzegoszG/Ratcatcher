-- proste dzwieki generowane w kodzie: lista {czestotliwosc_od, do, sekundy, fala}
local M, src = {}, {}
local RATE = 22050
local DEF = {
  bark = { { 420, 260, .07, "saw" }, { 0, 0, .04 }, { 440, 240, .09, "saw" } },
  recall = { { 900, 1500, .12, "sine" }, { 1500, 1300, .12, "sine" } },
  howl = { { 300, 620, .3, "sine" }, { 620, 600, .5, "sine" }, { 600, 380, .3, "sine" } },
  bite = { { 900, 1400, .06, "square" }, { 1200, 300, .1, "saw" } },
  club = { { 200, 60, .1, "noise" }, { 1100, 400, .08, "square" } },
  swing = { { 200, 60, .06, "noise" } },
  lamp = { { 200, 700, .15, "noise" }, { 500, 800, .1, "sine" } },
  lampoff = { { 700, 200, .12, "noise" } },
  nooil = { { 160, 120, .15, "square" } },
  escape = { { 1300, 500, .12, "square" }, { 400, 150, .2, "sine" } },
  lose = { { 330, 330, .15, "square" }, { 262, 262, .15, "square" }, { 196, 160, .4, "square" } },
  win = { { 392, 392, .12, "square" }, { 494, 494, .12, "square" }, { 587, 587, .12, "square" }, { 784, 784, .3, "square" } },
}

local function make(parts)
  local n = 0
  for _, p in ipairs(parts) do n = n + math.floor(p[3] * RATE) end
  local d, i, ph = love.sound.newSoundData(n, RATE, 16, 1), 0, 0
  for _, p in ipairs(parts) do
    local len = math.floor(p[3] * RATE)
    for k = 0, len - 1 do
      ph = (ph + (p[1] + (p[2] - p[1]) * k / len) / RATE) % 1
      local v = 0
      if p[4] == "sine" then v = math.sin(ph * 2 * math.pi)
      elseif p[4] == "square" then v = (ph < .5 and 1 or -1) * .5
      elseif p[4] == "saw" then v = (ph * 2 - 1) * .7
      elseif p[4] == "noise" then v = love.math.random() * 2 - 1 end
      d:setSample(i, v * .35 * math.min(1, k / 60, (len - k) / 200))
      i = i + 1
    end
  end
  return love.audio.newSource(d)
end

function M.load()
  for k, v in pairs(DEF) do src[k] = make(v) end
end

function M.play(k)
  if src[k] then src[k]:stop() src[k]:play() end
end

function M.hold(k, on)
  if on and not src[k]:isPlaying() then src[k]:play() elseif not on and src[k]:isPlaying() then src[k]:stop() end
end

return M
