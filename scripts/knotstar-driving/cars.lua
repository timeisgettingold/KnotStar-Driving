-- Finds cars, planes and boats between two spots. The game has its own call for the closest one, but in the real game it broke over and over
-- up in the air, and ViceHook then turns it off for every mod. So this sweeps a thick line, the way look.lua looks for walls.
local N = vh.native
local C, asked = {}, {}
-- found(e) runs once the game has its answer, which can take a frame or two. Nothing there: it never runs.
function C.find(from, to, thick, skip, found) if #asked >= 8 then return false end; asked[#asked + 1] = {h = N("SHAPETEST::START_SHAPE_TEST_CAPSULE", from, to, thick + 0.0, 2, skip, 7), found = found, tries = 0} return true end
function C.waiting() return #asked end
function C.forget() asked = {} end
-- Call it every frame.
function C.step()
  for i = #asked, 1, -1 do local a = asked[i]; a.tries = a.tries + 1; local hit, at, face, what = vh.buffer(16), vh.buffer(16), vh.buffer(16), vh.buffer(16)
    local said = N("SHAPETEST::GET_SHAPE_TEST_RESULT", a.h, hit, at, face, what, false)
    if said ~= 1 or a.tries > 30 then table.remove(asked, i); local e = hit:i32(0) & 0xFF ~= 0 and what:entity(0) or nil; if e and N("ENTITY::IS_ENTITY_A_VEHICLE", e) then a.found(e) end end end      -- 1: not done yet
end
return C
