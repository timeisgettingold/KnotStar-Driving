-- KnotStar Driving: Need for Speed and Asphalt 9 driving in any car. drive.lua does the driving, hud.lua draws, this one talks to the game.
local m3, drive, hud = require("m3"), require("drive"), require("hud")
local N = vh.native
local keys = require("keys")
local cars = require("cars")
local GAMES = {"Most Wanted", "Heat", "Unbound", "Asphalt 9"}
local car
local cfg = vh.settings({
  {key = "on", label = "Arcade driving", default = true},
  {key = "game", label = "Drive like", default = "Heat", options = GAMES},
  {key = "heat", label = "Heat: start a drift with", default = "Gas", options = {"Gas", "Brake"}},
  {key = "slide", label = "Grip to drift (1 is the game's own feel)", default = 1.0, min = 0.5, max = 1.5, step = 0.1},
  {key = "power", label = "Nitro strength", default = 1.0, min = 0.5, max = 2.0, step = 0.1},
  {key = "hud", label = "Speed and nitro display", default = true},
  {key = "units", label = "Units", default = "mph", options = {"mph", "km/h"}},
  {key = "shake", label = "Screen shake", default = true},
}, function() if car and car.s.name ~= car.cfg_game() then car.fresh = true end end)
local SLOW = false
local function time(slow) if slow ~= SLOW then SLOW = slow; N("MISC::SET_TIME_SCALE", slow and drive.SLOW or 1.0) end end
local function leave() time(false); if car and car.owner then vh.input_owner_close(car.owner) end; car = nil end

local function buttons()
  local p = vh.pad() or {}; local function k(n) return keys.down(n) and 1 or 0 end
  local x = p.lx or 0; if math.abs(x) < 0.12 then x = 0 end
  return {steer = m3.clamp(k("D") - k("A") + x, -1, 1), gas = math.max(k("W"), p.rt or 0), brake = math.max(k("S"), p.lt or 0),
    hand = keys.down("SPACE") or p.rb or false, nitro = keys.down("SHIFT") or p.a or false, special = keys.down("X") or p.b or false}
end
local IDLE = {steer = 0, gas = 0, brake = 0}
local function place(v) return N("ENTITY::GET_ENTITY_COORDS", v, true) end
local function get_in(v)
  local model = vh.model_key(v); if not (N("VEHICLE::IS_THIS_MODEL_A_CAR", model) or N("VEHICLE::IS_THIS_MODEL_A_QUADBIKE", model)) then return end
  local top = N("VEHICLE::GET_VEHICLE_ESTIMATED_MAX_SPEED", v); if not (top > 15 and top < 200) then top = 55 end
  car = {v = v, s = drive.new(cfg.game), top = top, pos = place(v), thrown = {}, owner = vh.input_owner("KnotStar Driving", ""), cfg_game = function() return cfg.game end}
end
local last, note, note_until = vh.ticks(), nil, 0
local function thrown(v) for _, t in ipairs(car.thrown) do if t == v then return true end end return false end
vh.on_frame(function()
  cars.step()
  local now = vh.ticks(); local real = math.min((now - last) / 1000, 0.1); last = now; if real <= 0 then return end
  local ped = N("PLAYER::PLAYER_PED_ID"); local v = ped and cfg.on and N("PED::IS_PED_IN_ANY_VEHICLE", ped, false, false, false) and N("PED::GET_VEHICLE_PED_IS_USING", ped, false) or nil
  if not v or N("ENTITY::IS_ENTITY_DEAD", v) or N("ENTITY::IS_ENTITY_DEAD", ped) or N("VEHICLE::GET_PED_IN_VEHICLE_SEAT", v, -1) ~= ped then if car then leave() end; return end
  if not car or car.v ~= v then leave(); get_in(v) return end
  if car.fresh then time(false); car.s, car.fresh = drive.new(cfg.game), nil end
  local dt = N("MISC::GET_FRAME_TIME"); if dt <= 0 or dt > 0.5 then dt = real * (SLOW and drive.SLOW or 1) end
  local pos = place(v); local vel = m3.mul(m3.sub(pos, car.pos), 1 / dt); car.pos = pos            -- the game has no call for how fast it's going which way
  if m3.len(vel) > 160 then car.s.own, car.s.dir = nil, nil return end                             -- it got teleported
  local rot = m3.from_game(N("ENTITY::GET_ENTITY_ROTATION", v, 2)); local s = car.s
  local i = vh.input_is_top(car.owner) and buttons() or IDLE
  if i ~= IDLE and s.p.extra then vh.block_input("X") end

  local o = drive.update(s, i, {rot = rot, vel = vel, ground = not N("ENTITY::IS_ENTITY_IN_AIR", v), top = car.top}, dt, real, {slide = cfg.slide, power = cfg.power, heat = cfg.heat})
  time(o.slow)
  if o.vel then N("ENTITY::SET_ENTITY_VELOCITY", v, o.vel) end
  if o.spin then N("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", v, o.spin) end
  if o.trick then note, note_until = o.trick, now + 1500 end
  if o.knock then                       -- a 360 throws whoever's too close out of the way
    if cars.waiting() == 0 then local way, side = s.dir or rot[2], rot[1]; cars.find(m3.mad(pos, way, -2), m3.mad(pos, way, 6), 4.0, v, function(near)
      if car and car.v == v and near ~= v and not thrown(near) then car.thrown[#car.thrown + 1] = near; local away = m3.norm(m3.sub(place(near), place(v)), side); N("ENTITY::SET_ENTITY_VELOCITY", near, m3.add(m3.mul(away, 14), m3.v(0, 0, 4))) end end) end
  else car.thrown = {} end
  if cfg.shake then if o.hit then N("CAM::SHAKE_GAMEPLAY_CAM", 0, 0.4) elseif o.boost and o.boost ~= car.boost then N("CAM::SHAKE_GAMEPLAY_CAM", 0, o.boost == 2 and 0.35 or 0.15) end end; car.boost = o.boost
  if cfg.hud then hud.draw(vh.draw, {speed = m3.len(vel), units = cfg.units, nitro = s.nitro, extra = s.extra, extra_name = s.p.extra, mark = s.p.extra == "BURST" and drive.BURST_MIN or nil, zone = s.burn and s.burn.kind == "normal" and {s.burn.from * drive.ZONE[1], s.burn.from * drive.ZONE[2]} or nil, kind = s.burn and s.burn.kind or nil,
    boost = o.boost, slow = o.slow, drift = o.drift, angle = s.angle or 0, note = now < note_until and note or nil}) end
end)
vh.on_unload(leave)
-- For our test mod: change a setting, and hold a key for a moment.
vh.exports.set = function(key, value) if cfg[key] == nil then return false end; cfg[key] = value return true end
vh.exports.press = keys.press
vh.exports.state = function() if not car then return nil end local s = car.s; return {game = s.name, drift = s.drift ~= nil, nitro = s.nitro, extra = s.extra, slow = s.slow or false, burn = s.burn and s.burn.kind or nil} end
vh.exports.pick = function(name) for _, g in ipairs(GAMES) do if g == name then cfg.game = g; if car then car.fresh = true end; note, note_until = g, vh.ticks() + 2000; return true end end return false end

local page = vh.page(vh.mod.name)
for _, line in ipairs({"W, S, A, D: drive, like always", "Space: handbrake. Turn and tap it to drift", "Left Shift, or A on a pad: nitro", "X, or B on a pad: Speedbreaker or burst, depending on the game",
  "Heat: turn, let go of the gas and press it again to drift", "Unbound: let go of the gas in a hard turn", "Asphalt 9: hold Space to drift, tap it twice for a 360, steer off a big jump to roll",
  "Asphalt 9: tap nitro, tap again in the marked zone for a perfect one", "Two quick taps on a full bar: shockwave", "Steer the other way to swing over, straighten up to stop",
  "Parts of this mod were made by other people. If you made something in it", "and want it gone, ask and we'll take the mod down."}) do page:info(line) end
