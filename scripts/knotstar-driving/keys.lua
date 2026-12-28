-- Which keys are held. ViceHook can't be asked about Shift and Ctrl by name, but it says when they go down and up, as their Windows codes.
-- press() holds a key for a moment, so our test mod can try a mod without anyone at the keyboard.
local K = {}
local CODES = {["0X10"] = "SHIFT", ["0XA0"] = "SHIFT", SHIFT = "SHIFT", LSHIFT = "SHIFT", ["0X11"] = "CTRL", ["0XA2"] = "CTRL", CTRL = "CTRL", CONTROL = "CTRL", LCONTROL = "CTRL"}
local held, pressed = {}, {}
vh.on_key(function(key, down) local n = CODES[key:upper()]; if n then held[n] = down end end)
function K.down(n) if pressed[n] then if vh.ticks() < pressed[n] then return true end; pressed[n] = nil end; if CODES[n] then return held[n] or false end return vh.key_down(n) end
function K.press(n, ms) pressed[n] = vh.ticks() + ms return true end
return K
