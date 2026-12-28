-- Small 3D math. Vectors are {x, y, z} tables by name, like the game's.
-- A turn is three columns: where right (x), forward (y) and up (z) point after it.
local M = {}
local sin, cos, sqrt, abs, max, min = math.sin, math.cos, math.sqrt, math.abs, math.max, math.min

function M.v(x, y, z) return {x = x, y = y, z = z} end
function M.add(a, b) return {x = a.x + b.x, y = a.y + b.y, z = a.z + b.z} end
function M.sub(a, b) return {x = a.x - b.x, y = a.y - b.y, z = a.z - b.z} end
function M.mul(a, s) return {x = a.x * s, y = a.y * s, z = a.z * s} end
function M.mad(a, b, s) return {x = a.x + b.x * s, y = a.y + b.y * s, z = a.z + b.z * s} end   -- a + b * s
function M.dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
function M.cross(a, b) return {x = a.y * b.z - a.z * b.y, y = a.z * b.x - a.x * b.z, z = a.x * b.y - a.y * b.x} end
function M.len(a) return sqrt(a.x * a.x + a.y * a.y + a.z * a.z) end
function M.dist(a, b) return M.len(M.sub(a, b)) end
function M.norm(a, other)
  local n = M.len(a)
  if n < 1e-9 then return other or {x = 0, y = 0, z = 1} end
  return M.mul(a, 1 / n)
end
function M.clamp(x, lo, hi) return max(lo, min(hi, x)) end
function M.ease(rate, dt) return 1 - math.exp(-rate * dt) end   -- how far to go this frame, the same at any fps

function M.id() return {M.v(1, 0, 0), M.v(0, 1, 0), M.v(0, 0, 1)} end
function M.apply(m, v)
  local a, b, c = m[1], m[2], m[3]
  return {x = a.x * v.x + b.x * v.y + c.x * v.z, y = a.y * v.x + b.y * v.y + c.y * v.z, z = a.z * v.x + b.z * v.y + c.z * v.z}
end
function M.times(a, b) return {M.apply(a, b[1]), M.apply(a, b[2]), M.apply(a, b[3])} end   -- b first, then a
function M.flip(m)   -- the opposite turn
  local a, b, c = m[1], m[2], m[3]
  return {M.v(a.x, b.x, c.x), M.v(a.y, b.y, c.y), M.v(a.z, b.z, c.z)}
end
function M.tidy(m)   -- keeps the three at right angles after many small turns
  local f = M.norm(m[2]); local r = M.norm(M.cross(f, m[3])); return {r, f, M.cross(r, f)}
end
function M.mix(a, b, f)   -- part of the way from turn a to turn b, for turns that are close
  local function one(i) return M.add(M.mul(a[i], 1 - f), M.mul(b[i], f)) end
  return M.tidy({one(1), one(2), one(3)})
end
function M.axis(u, a)   -- a turn of a radians around the unit vector u
  local s, c = sin(a), cos(a); local t = 1 - c; local x, y, z = u.x, u.y, u.z
  return {M.v(t * x * x + c, t * x * y + s * z, t * x * z - s * y), M.v(t * x * y - s * z, t * y * y + c, t * y * z + s * x),
    M.v(t * x * z + s * y, t * y * z - s * x, t * z * z + c)}
end
function M.angle(a, b) return math.atan(M.len(M.cross(a, b)), M.dot(a, b)) end
function M.between(a, b)   -- the shortest turn from unit a to unit b
  local ang = M.angle(a, b); if ang < 1e-6 then return M.id() end
  local ax = M.cross(a, b)
  if M.len(ax) < 1e-6 then ax = M.cross(a, abs(a.x) < 0.9 and M.v(1, 0, 0) or M.v(0, 1, 0)) end
  return M.axis(M.norm(ax), ang)
end
function M.toward(a, b, most)   -- unit a turned to unit b, by at most `most` radians
  local ang = M.angle(a, b); if ang <= most then return b end
  local ax = M.cross(a, b); if M.len(ax) < 1e-6 then ax = M.cross(a, abs(a.x) < 0.9 and M.v(1, 0, 0) or M.v(0, 1, 0)) end
  return M.apply(M.axis(M.norm(ax), most), a)
end
-- vh.bone_rotation: x, then y, then z, each about the bone's own axes. In degrees.
function M.bone_angles(m)
  local d = 180 / math.pi
  return math.atan(-m[3].y, m[3].z) * d, math.asin(M.clamp(m[3].x, -1, 1)) * d, math.atan(-m[2].x, m[1].x) * d
end
-- The game's rotation order 2, in radians: {x = nose up, y = roll right, z = turn left}.
function M.from_game(r)
  return M.times(M.axis(M.v(0, 0, 1), r.z), M.times(M.axis(M.v(1, 0, 0), r.x), M.axis(M.v(0, 1, 0), r.y)))
end
function M.to_game(m)
  return {x = math.asin(M.clamp(m[2].z, -1, 1)), y = math.atan(-m[1].z, m[3].z), z = math.atan(-m[2].x, m[2].y)}
end
return M
