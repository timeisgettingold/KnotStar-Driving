-- How the car drives. Only numbers go in and out, so it can be tested without the game.
-- The game keeps its own physics. This only takes over while you drift, use nitro or slow time, and gives the car back after.
local m3 = require("m3")
local D = {}
-- slip: how far sideways (radians). turn: how fast the drift bends the road (radians a second). lose: speed lost a second while
-- drifting. push: nitro (metres a second, every second). lasts: seconds in a full nitro bar.
D.presets = {
  ["Most Wanted"] = {slip = 0.34, turn = 1.05, lose = 2.2, push = 11, lasts = 4.5, refill = 0.06, drift_fill = 0, start = 1, extra = "SPEEDBREAKER", extra_start = 1},
  Heat = {slip = 0.62, turn = 0.95, lose = 1.6, push = 13, lasts = 3.5, refill = 0, drift_fill = 0.16, start = 0.5},
  Unbound = {slip = 0.70, turn = 1.00, lose = 1.3, push = 12, lasts = 4.0, refill = 0.035, drift_fill = 0.04, start = 0.5, extra = "BURST", extra_start = 0},
  ["Asphalt 9"] = {slip = 0.55, turn = 1.15, lose = 1.0, push = 10, lasts = 3.2, refill = 0.025, drift_fill = 0.2, start = 0.5, asphalt = true},
}
-- Asphalt: tap for nitro. Tap again while the bar is in the zone for a perfect one. Two quick taps on a full bar: shockwave.
D.ZONE, D.KINDS = {0.40, 0.58}, {normal = {push = 1, eats = 1}, perfect = {push = 1.45, eats = 0.8}, shockwave = {push = 2.4, eats = 2.2}}
D.SPIN, D.ROLL, D.ROLL_UP = 0.8, 1.05, 6          -- seconds for a 360 and a barrel roll, and how hard a jump has to throw you up
local TAU = 2 * math.pi
D.SLOW, D.SLOW_LASTS, D.BURST_MIN = 0.35, 5, 0.25
function D.new(name) local p = D.presets[name]; return {p = p, name = name, nitro = p.start, extra = p.extra_start or 0, air = 0, hurt = 0, gas_off = 0, straight = 0, counter = 0, idle = 0, was = {}} end

local clamp = m3.clamp
local function sign(x) return x < 0 and -1 or 1 end
local function side_angle(dir, nose, up) return math.atan(m3.dot(nose, m3.cross(dir, up)), m3.dot(nose, dir)) end   -- plus is right
local function asphalt_nitro(s, i, real, ok)
  s.tapped = (s.tapped or 9) + real; local tap = i.nitro and not s.was.nitro
  if tap then
    if not s.burn and s.nitro > 0.15 and ok then s.burn, s.full = {kind = "normal", from = s.nitro}, s.nitro > 0.98
    elseif s.burn and s.full and s.tapped < 0.4 then s.burn.kind, s.full = "shockwave", false
    elseif s.burn and s.burn.kind == "normal" then local part = s.nitro / s.burn.from; if part >= D.ZONE[1] and part <= D.ZONE[2] then s.burn.kind = "perfect" end end
    s.tapped = 0
  end
  if s.burn and (not ok or s.nitro <= 0) then s.burn = nil end
  return s.burn ~= nil
end
local function wants_drift(s, i, o)
  if math.abs(i.steer) < 0.25 then return false end
  if i.hand then return true end
  if s.p.asphalt then return false end
  if s.name == "Heat" then
    if o.heat == "Brake" then return i.brake > 0.3 and not s.was.brake and i.gas > 0.1 end
    return i.gas > 0.5 and s.gas_off > 0.04 and s.gas_off < 0.4                              -- let go and press again
  end
  return s.name == "Unbound" and math.abs(i.steer) > 0.6 and i.gas < 0.1 and s.was.gas        -- let go
end
local function give_back(s) s.drift, s.own, s.dir, s.boost = nil, nil, nil, nil end

-- i: steer (-1 left to 1 right), gas and brake (0 to 1), hand, nitro, special. car: rot (right, nose, up), vel, ground, top.
-- dt: game time. real: time on the clock, which is what the bars run on. o: slide (0.5 to 1.5), power, heat.
-- Gives vel and spin when the car should get them (nil: leave it alone), and slow while time should be slowed.
function D.update(s, i, car, dt, real, o)
  local p, nose, up = s.p, car.rot[2], car.rot[3]; local lift = m3.dot(car.vel, up)
  local flat = m3.sub(car.vel, m3.mul(up, lift)); local speed = m3.len(flat); local ahead = m3.dot(flat, nose) > 0
  s.air = car.ground and 0 or s.air + dt; s.hurt = math.max(0, s.hurt - dt); local out = {}

  -- Lost a lot of speed all at once? That was a wall. The game gets the car back.
  if s.own and not s.slow and s.settle == nil and speed < s.own * 0.7 - 2 then give_back(s); s.hurt = 0.7; out.hit = true end
  s.settle = s.settle and s.settle > dt and s.settle - dt or nil

  -- bars
  local special = i.special and not s.was.special
  if p.extra == "SPEEDBREAKER" then
    if special and (s.slow or s.extra > 0.1) and speed > 8 then s.slow = not s.slow; s.settle = 0.3 end
    if s.slow then s.extra = s.extra - real / D.SLOW_LASTS; if s.extra <= 0 or speed < 2 or s.hurt > 0 then s.slow, s.settle = false, 0.3 end
    else s.extra = s.extra + real / 20 end
  elseif p.extra == "BURST" then
    if special and s.extra >= D.BURST_MIN and s.hurt == 0 then s.burst = s.extra * 1.6; s.extra = 0 end
    s.idle = s.idle + real; if s.idle > 3 then s.extra = s.extra - real * 0.15 end
    if s.drift or s.air > 0.4 then s.extra = s.extra + real * (s.drift and 0.30 or 0.20); s.idle = 0 end
  end
  local able = s.hurt == 0 and speed > 3 and ahead and s.air < 0.2; local using = i.nitro and s.nitro > 0 and able
  if p.asphalt then using = asphalt_nitro(s, i, real, able or (s.air > 0 and s.burn ~= nil and s.hurt == 0)) end
  local kind = p.asphalt and using and D.KINDS[s.burn.kind] or {push = 1, eats = 1}
  if using and not p.asphalt and not s.boost and s.nitro < 0.08 then using = false end                          -- no stuttering on an empty bar
  s.nitro = using and s.nitro - real * kind.eats / p.lasts or s.nitro + real * (p.refill * (0.3 + math.min(1, speed / car.top)) + (s.drift and p.drift_fill or 0) + (s.air > 0.4 and p.drift_fill * 0.6 or 0))
  s.nitro, s.extra = clamp(s.nitro, 0, 1), clamp(s.extra, 0, 1)
  s.burst = s.burst and s.burst > real and s.hurt == 0 and s.air < 0.3 and s.burst - real or nil
  s.boost = ((s.burst or (p.asphalt and using and s.burn.kind ~= "normal")) and 2) or (using and 1) or nil

  -- into and out of a drift
  local ready = car.ground and speed > 11 and ahead and s.hurt == 0 and not s.whirl
  if not s.drift and ready and wants_drift(s, i, o) then s.drift = {side = sign(i.steer), t = 0}; s.straight, s.counter = 0, 0 end
  local d = s.drift
  if p.asphalt then
    s.since = (s.since or 9) + dt; local tap = i.hand and not s.was.hand
    if tap and s.since < 0.35 and ready and not s.whirl then s.whirl = {left = TAU, side = math.abs(i.steer) > 0.2 and sign(i.steer) or 1}; s.drift, d = nil, nil end
    if tap then s.since = 0 end
    if not car.ground and s.air < 0.15 then s.up = math.max(s.up or 0, car.vel.z) elseif car.ground then s.up = nil; if s.roll then s.roll = nil end end
    if s.up and s.up > D.ROLL_UP and s.air > 0.1 and not s.roll and not s.rolled and math.abs(i.steer) > 0.5 then s.roll = {left = TAU, side = sign(i.steer)}; s.rolled = true end
    if car.ground then s.rolled = nil end
  end
  if d then
    d.t = d.t + dt; local lean = i.steer * d.side
    s.straight = math.abs(i.steer) < 0.12 and s.straight + dt or 0; s.counter = lean < -0.5 and s.counter + dt or 0
    if s.counter > 0.3 and not d.out then d.side, s.counter = -d.side, 0 end                  -- swing over to the other side
    if s.air > 0.3 or speed < 8 then s.drift, d = nil, nil
    elseif (p.asphalt and not i.hand) or s.straight > 0.3 or (i.gas < 0.1 and s.gas_off > 1.0) then d.out = (d.out or 0) + dt
    elseif d.out and math.abs(i.steer) > 0.25 then d.out = nil end
  end

  local flying = s.air >= 0.2
  if s.whirl and (s.hurt > 0 or flying or speed < 3) then s.whirl = nil end
  if s.roll then                                                                              -- barrel roll: only the spin, the jump stays the game's
    local rate = math.min(TAU / D.ROLL, s.roll.left / dt); s.roll.left = s.roll.left - rate * dt; out.spin = m3.mul(nose, s.roll.side * rate)
    if s.roll.left <= 0.001 then s.roll = nil; s.nitro = math.min(1, s.nitro + 0.25); out.trick = "BARREL ROLL" end
  end
  if (d or s.boost or s.slow or s.whirl) and speed > 1 and not flying then
    s.own = s.own or speed; local seen = m3.mul(flat, 1 / speed)
    if not s.dir or m3.angle(s.dir, seen) > 0.5 then s.dir = seen end                         -- something shoved the car, go along with it
    s.dir = m3.norm(m3.sub(s.dir, m3.mul(up, m3.dot(s.dir, up))), seen)                       -- follow the hill
    if s.boost and s.own < car.top * (s.boost == 2 and 1.35 or 1.25) then s.own = s.own + p.push * (o.power or 1) * (p.asphalt and kind.push or s.boost == 2 and 1.7 or 1) * dt
    elseif not d and not s.slow then s.own = math.max(speed, s.own - 4 * dt) end
    if s.whirl then
      local rate = math.min(TAU / D.SPIN, s.whirl.left / dt); s.whirl.left = s.whirl.left - rate * dt; out.spin = m3.mul(up, -s.whirl.side * rate); out.knock = true; s.own = s.own - 1.5 * dt
      if s.whirl.left <= 0.001 then s.whirl = nil; s.nitro = math.min(1, s.nitro + 0.2); out.trick = "360" end
    elseif d then
      local lean, k = i.steer * d.side, math.min(1, 30 / math.max(s.own, 1)); local slip = side_angle(s.dir, nose, up) * d.side
      local want, bend = p.slip * (o.slide or 1) * (0.62 + 0.38 * lean), p.turn * k * (0.55 + 0.45 * lean)
      if d.out then want, bend = 0, 0 end
      s.own = s.own - ((s.boost and 0) or p.lose * (i.gas > 0.1 and 0.4 or 2.5)) * dt - i.brake * (o.heat == "Brake" and s.name == "Heat" and d.t < 0.6 and 0 or 7) * dt
      s.dir = m3.apply(m3.axis(up, -bend * d.side * dt), s.dir)
      out.spin = m3.mul(up, -d.side * clamp(bend + (want - slip) * 5, -3.2, 3.2)); s.angle = math.abs(slip)
      if d.out and (math.abs(slip) < 0.07 or d.out > 0.7) then s.drift = nil end
    elseif s.slow then                                                                        -- time is slow: the nose turns fast and the car follows it
      out.spin = m3.mul(up, -i.steer * 1.5); s.dir = m3.toward(s.dir, nose, 3 * dt); s.own = math.max(0, s.own - i.brake * 9 * dt)
    else s.dir = seen end                                                                     -- only nitro: the game steers
    s.own = math.max(s.own, 0); out.vel = m3.add(m3.mul(s.dir, s.own), m3.mul(up, lift))
  else s.own, s.dir = nil, nil; if flying and not s.slow then s.boost = nil end end
  if not s.drift then s.angle = 0 end
  out.slow, out.boost, out.drift = s.slow or false, s.boost, s.drift ~= nil
  s.gas_off = i.gas < 0.1 and s.gas_off + dt or 0
  s.was = {gas = i.gas > 0.5 or (s.was.gas and i.gas >= 0.1), brake = i.brake > 0.3, special = i.special, nitro = i.nitro, hand = i.hand}
  return out
end
return D
