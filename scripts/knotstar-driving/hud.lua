-- Speed, bars and a word or two, bottom right. Plain numbers in, drawing out.
local m3 = require("m3")
local H = {}
local C = {back = 0x0A0E1499, white = 0xF4F8FFFF, dim = 0xF4F8FF99, nitro = 0x37C6FFFF, special = 0xFFC23DFF, drift = 0xFF4FA3FF, empty = 0xFFFFFF26}
local function bar(d, x, y, w, h, full, c, mark) d.rect(x, y, w, h, C.empty); d.rect(x, y, w * m3.clamp(full, 0, 1), h, c); if mark then d.rect(x + w * mark - 0.0008, y - 0.002, 0.0016, h + 0.004, C.white) end end
local BURN = {normal = 0xFFC83DFF, perfect = 0x39A7FFFF, shockwave = 0xB04DFFFF}
-- s: speed (metres a second), units, nitro, extra, extra_name, mark, boost, slow, drift, angle, note
function H.draw(d, s)
  local x, w = 0.80, 0.17
  d.rect(x - 0.01, 0.795, w + 0.02, s.extra_name and 0.125 or 0.095, C.back)
  d.text(tostring(math.floor(s.speed * (s.units == "mph" and 2.23694 or 3.6) + 0.5)), x + w - 0.032, 0.798, 0.052, s.boost and C.nitro or C.white, 2); d.text(s.units, x + w, 0.825, 0.018, C.dim, 2)
  if s.drift then d.text("DRIFT " .. math.floor(math.deg(s.angle) + 0.5) .. "°", x, 0.82, 0.024, C.drift) end
  bar(d, x, 0.862, w, 0.012, s.nitro, s.kind and BURN[s.kind] or C.nitro); if s.zone then d.rect(x + w * s.zone[1], 0.859, w * (s.zone[2] - s.zone[1]), 0.018, 0xFFFFFF66) end
  d.text(s.kind and s.kind ~= "normal" and s.kind:upper() or "NITRO", x, 0.876, 0.013, C.dim)
  if s.extra_name then bar(d, x, 0.892, w, 0.012, s.extra, C.special, s.mark); d.text(s.extra_name, x, 0.905, 0.013, C.dim) end
  if s.slow then d.rect(0, 0, 1, 0.055, 0x00000099); d.rect(0, 0.945, 1, 0.055, 0x00000099) end
  if s.note then d.text(s.note, 0.5, 0.76, 0.024, C.white, 1) end
end
return H
