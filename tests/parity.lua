package.path = "love/game/?.lua;" .. package.path
local L = require("logic")
local function lcg(s) return function() s = (s * 16807) % 2147483647 return s / 2147483647 end end
for seed = 1, 6 do
  local r, g = lcg(seed * 77), L.new({ leash = 6 + seed, lamp = 1 + seed % 5, dogspeed = 6}, lcg(seed), seed % 3 + 1)
  local i = {}
  for f = 1, 6000 do
    if f % 20 == 1 then
      i = { mx = math.floor(r() * 3) - 1, my = math.floor(r() * 3) - 1, dx = math.floor(r() * 3) - 1, dy = math.floor(r() * 3) - 1, howl = r() < .1 }
    end
    i.club, i.lamp, i.bark, i.recall = r() < .05, r() < .05, r() < .02, r() < .01
    L.update(g, 1 / 60, i)
    if f % 20 == 0 then
      local n = 0
      for _ in pairs(g.bubble) do n = n + 1 end
      local o = { seed, f, g.caught, g.escaped, g.oil, n, #g.events, string.format("%.5f %.5f %.5f %.5f %.3f", g.man.x, g.man.y, g.dog.x, g.dog.y, g.dog.stamina) }
      for _, q in ipairs(g.rats) do o[#o + 1] = string.format("%.5f %.5f", q.x, q.y) end
      print(table.concat(o, " "))
    end
  end
end
