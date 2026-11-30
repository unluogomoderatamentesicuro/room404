-- room monitor: the camera, the chart recorder, the file
local P = { view = 1, scroll = 0 }
local X, G, S, A, B, T, U
local floor, min, max = math.floor, math.min, math.max
local V = { "CAMERA", "SCOPE", "FILE" }
local trace, spec, ti = {}, {}, 0
for i = 1, 128 do trace[i] = 0 spec[i] = {} for k = 1, 15 do spec[i][k] = 0 end end
local roll = 0

-- the picture of a room, with whatever light there is. shared with the other screens
function P.light(r)
  local R, b = S.room[r], B.rooms[r]
  local w = S.world
  local lamp = R.lampv
  local glow = b.glow
  if r == 6 or r == 1 or r == 9 or r == 10 then glow = glow * (.65 + .35 * math.sin(S.t * .13 + r) * w.wind) if S.flash and S.t - S.flash < .5 then glow = glow + (math.random() < .6 and .7 or 0) end
  elseif r == 7 then glow = .25 + glow * w.boiler * (.75 + math.random() * .25)
  elseif r ~= 15 and r ~= 16 then glow = glow * (.15 + .85 * w.power) end
  local ir = (1 - min(1, lamp * 1.4)) * .6
  if r == 16 then ir = .22 glow = .5 + .2 * math.sin(S.t * .4) end
  if R.hush < .5 then ir = ir * .55 glow = glow * .6 end
  return lamp * .82, ir, min(1, glow * (.24 + .52 * (1 - lamp)))
end
local function tear()
  local R = S.room[U.room]
  if S.t < (U.sync or 0) then
    local k = (U.sync - S.t) / .38
    return function(r) return floor(math.sin(r * .35 + S.t * 40) * 26 * k + (math.random() - .5) * 10 * k) end
  end
  if S.t < R.glitch then
    local y0, h, d = math.random(0, 56), math.random(2, 14), math.random(-9, 9)
    return function(r) if r >= y0 and r < y0 + h then return d + math.random(-2, 2) end return r % 16 == 0 and math.random(-1, 1) or 0 end
  end
  if math.random() < .012 then local y0 = math.random(0, 60) return function(r) return (r >= y0 and r < y0 + 3) and 3 or 0 end end
end
local ghost
local function camera()
  local r = U.room
  local R = S.room[r]
  local src = r
  if r == 16 then                        -- no camera is installed there. sometimes another one answers
    if not ghost or S.t > ghost.to then ghost = { to = S.t + 4 + math.random() * 9, r = math.random() < .45 and 16 or math.random(1, 15), on = math.random() < .5 } end
    src = ghost.r
    if not (ghost.on or S.t < R.glitch or R.level > .25) then
      G.static(0, 0, 128, 64, 0, 6)
      local y = floor(S.t * 9) % 64 for k = 0, 5 do if y + k < 64 then G.band(0, 128, y + k, 1, -1) end end
      if floor(S.t * 1.4) % 3 > 0 then G.fill(31, 26, 66, 12, 0) G.T(38, 29, "NO SIGNAL", 13) end
      return
    end
  end
  local a, b, c = P.light(src)
  local m = G.room_layers(src, S.room[src].alt)
  local pan = 32 + floor(U.turn * 31.5 + math.sin(S.t * .21) * 1.2 + .5)
  pan = max(0, min(64, pan))
  local sh = tear()
  if src ~= r then b = b * .55 a = a * .4 c = c * .5 local f = sh sh = function(q) return (f and f(q) or 0) + floor(math.sin(q * .11 + S.t * 3) * 5) + (math.random() < .06 and math.random(-20, 20) or 0) end end
  roll = (S.t < (U.sync or 0)) and (roll + 5) % 64 or 0
  G.scene(m, pan, 0, 0, 0, 128, 64, a, b, c, 1, sh)
  if R.motion > .15 and src == r and R.mx then   -- the sensor draws a box around what it believes it has found
    local k = R.motion
    local w, h = 16 + floor((1 - k) * 8), 20 + floor((1 - k) * 8)
    local x, y = floor(R.mx - w / 2 - U.turn * 30), floor(R.my - h / 2 + 4)
    if G.frame % 6 < 4 then G.brackets(x, y, w, h, 3, 15) end
    G.band(floor(R.mx - U.turn * 30) - 4, 9, 14, 40, 1)
  end
  if math.random() < .05 then local y = math.random(0, 63) G.h(math.random(0, 60), math.random(70, 127), y, 11) end
  G.tube(0, 0, 128, 64, S.t)
  G.glass()
end
local function overlay()
  local r = U.room
  local R, b = S.room[r], B.rooms[r]
  G.cap(3, 3, "CAM " .. U.two(r), 15)
  local fresh = S.t < (U.sync or 0) + 4 or S.t - (U.flip or -9) < 4
  if fresh then G.sh(4, 12, b.name, 13) end
  G.sh(127 - G.w(S.clock()) - 3, 3, S.clock(), 14) if fresh then G.sh(127 - G.w(S.date()) - 3, 10, S.date(), 12) end
  if X.manual() then if G.frame % 14 < 9 then G.fill(4, 56, 4, 4, 15) end G.sh(11, 56, "REC " .. string.format("%02d", floor(S.t - X.manual().t0)), 15)
  elseif U.recmark(4, 55) then G.sh(11, 56, "TAPE", 9)
  else G.sh(4, 56, U.SW[U.switch], 8) end
  local l = A.lev[5] or 0
  for i = 0, 9 do G.fill(84 + i * 4, 57, 3, 3, i < l * .75 and (i > 7 and 15 or 11) or 1) end
  if R.motion > .15 then G.sh(48, 56, "MOTION", G.frame % 8 < 5 and 15 or 6) elseif R.hush < .5 then G.sh(46, 56, "NO LEVEL", 10) end
  if R.lampv < .3 and r ~= 16 then G.sh(31, 56, "IR", 9) end
end
local function scope()
  G.clear()
  U.bar(U.two(U.room) .. " " .. B.rooms[U.room].tag)
  local R = S.room[U.room]
  -- waterfall
  for x = 0, 127 do
    local s = spec[(ti + x) % 128 + 1]
    for k = 1, 15 do local v = s[k] if v > 0 then local y = 40 - k * 2 local fb = G.fb fb[y * 128 + x + 1] = v if v > 1 then fb[(y + 1) * 128 + x + 1] = v - 1 end end end
  end
  G.h(0, 127, 41, 2)
  -- paper trace
  for x = 0, 127 do
    local v = trace[(ti + x) % 128 + 1]
    local l = 4 + floor(v * .7) G.v(x, floor(51 - v * .55), floor(51 + v * .55), l)
    if (ti + x) % 16 == 0 then G.px(x, 51, 9) end
  end
  for i = 0, 5 do G.px(i * 25, 42, 5) end
  G.t(1, 58, string.format("%.1fC", R.temp), 8) G.t(27, 58, string.format("%dRH", floor(R.hum)), 6)
  G.t(50, 58, "VIB", 4) G.fill(64, 59, 20, 3, 1) G.fill(64, 59, floor(min(1, max(R.vib, R.lev)) * 20), 3, 10)
  G.t(89, 58, "PIR", 4) G.fill(103, 59, 24, 3, 1) G.fill(103, 59, floor(R.motion * 24), 3, 14)
end
local function file()
  G.clear()
  local r = U.room
  local R, b = S.room[r], B.rooms[r]
  local m = G.room_layers(r, R.alt)
  G.scene(m, 40, 0, 0, 0, 128, 64, 0, .10, .05, 0)
  G.fill(0, 0, 128, 10, 12) G.T(3, 1, U.two(r), 0) G.t(19, 3, b.name, 0) G.tr(125, 3, "FILE " .. math.min(5, R.opened) .. "/5", 0)
  local e = X.D.rooms[r]
  local items = {}
  for i = R.opened, 1, -1 do items[#items + 1] = e[i] end
  local y = 14 - floor(P.scroll * 24)
  if R.opened < 5 then
    local need = X.D.minutes[R.opened + 1]
    if y > 8 then G.t(3, y, "NEXT ENTRY: " .. need .. " MIN LISTENING", 5) G.fill(3, y + 7, 100, 1, 1) G.fill(3, y + 7, floor(100 * min(1, R.heard / 60 / need)), 1, 8) end
    y = y + 12
  end
  for _, it in ipairs(items) do
    if y > 6 and y < 60 then
      G.t(3, y, it[1], 14) G.h(3 + G.w(it[1]) + 3, 124, y + 2, 2)
    end
    if y + 7 > 8 and y + 7 < 62 then G.t(3, y + 7, it[2], 10) end
    if y + 14 > 8 and y + 14 < 62 then G.t(3, y + 14, it[3], 10) end
    y = y + 24
  end
  if #items == 0 then G.t(3, y + 10, "FILE CLOSED. KEEP LISTENING.", 7) end
  -- the last things that happened here
  if y < 56 then
    G.t(3, y, "THIS WATCH", 6) y = y + 7
    local n = 0
    for _, l in ipairs(T.log) do if l.room == r and not l.old then if y < 60 then G.t(3, y, l.clock .. " " .. l.label, 6) end y = y + 7 n = n + 1 if n > 4 then break end end end
    if n == 0 and y < 60 then G.t(3, y, "NOTHING RECORDED", 4) end
  end
end
function P.draw()
  if P.view == 1 then camera() overlay() elseif P.view == 2 then scope() else file() end
end
function P.tick()                        -- the chart recorder runs on every screen
  ti = ti + 1
  local k = ti % 128 + 1
  trace[k] = (A.lev[5] or 0)
  local s = spec[k]
  for i = 1, 15 do s[i] = A.spec[i] or 0 end
end
function P.history() return spec, ti, trace end
function P.enc(n, d)
  if n == 2 then U.connect((U.room - 1 + d) % 16 + 1) P.scroll = 0 ghost = nil
  elseif P.view == 3 then P.scroll = max(0, min(4, P.scroll + d * .25))
  else U.turn = max(-1, min(1, U.turn + d * .06)) A.aim(U.turn) end
end
function P.key(n, z)
  if z == 0 then return end
  if n == 2 then P.view = P.view % 3 + 1 P.scroll = 0 U.say(V[P.view]) elseif n == 3 then X.record() end
end
function P.init(x) X = x G, S, A, B, T, U = x.G, x.S, x.A, x.B, x.T, x.U end
return P
