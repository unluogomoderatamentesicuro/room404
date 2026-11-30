-- system: the machine looks at itself
local P = { p = 1, scroll = 1, test = nil, cpu = 0 }
local X, G, S, A, B, T, U
local floor, min, max = math.floor, math.min, math.max
local NM = { "SENSORS", "PATCH FIELD", "PLANT", "FINDINGS", "STATUS" }
local hist, ht = {}, 0
for k = 1, 5 do hist[k] = {} for i = 1, 64 do hist[k][i] = 0 end end
local hi = 0
function P.tick(dt)
  ht = ht + dt
  if ht < 2 then return end
  ht = 0 hi = hi % 64 + 1
  local w = S.world
  hist[1][hi] = w.power hist[2][hi] = w.vent hist[3][hi] = w.boiler hist[4][hi] = w.wind hist[5][hi] = w.rain
end
local function sensors()
  for r = 1, 16 do
    local R = S.room[r]
    local x = 2 + (r - 1) * 7 + (r > 8 and 10 or 0)
    if r == U.room or (r % 2 == 1 and math.abs(r - U.room) ~= 1) then G.t(x - 1, 57, U.two(r), r == U.room and 15 or 4) end
    local t = max(0, min(1, (R.temp + 5) / 35)) G.v(x, 12, 54, 1) G.v(x, floor(54 - t * 42), 54, r == U.room and 14 or 7)
    local h = R.hum / 100 G.v(x + 2, 12, 54, 1) G.v(x + 2, floor(54 - h * 42), 54, r == U.room and 10 or 4)
    local l = min(1, R.level) G.v(x + 4, floor(54 - l * 42), 54, 12)
    if R.motion > .1 then G.fill(x, 10, 5, 1, 15) end
  end
  for y = 12, 54, 14 do G.h(59, 67, y, 2) end
  G.t(60, 20, "T", 7) G.t(60, 30, "H", 4) G.t(60, 40, "L", 12)
end
local mtx, mv = {}, -1
local function matrix()
  if mv ~= B.version then mv = B.version for m = 1, 16 do mtx[m] = B.hear(m) end end
  for m = 1, 16 do for s = 1, 16 do
    local l = m == s and 15 or max(0, min(13, floor(13 - mtx[m][s] / 5.2)))
    if l > 0 then local x, y = 12 + (s - 1) * 4, 10 + (m - 1) * 3 G.fill(x, y, 3, 2, l) end
    if S.room[s].lev > .15 and l > 0 then G.px(12 + (s - 1) * 4 + 1, 10 + (m - 1) * 3, 15) end
  end end
  G.box(11 + (U.room - 1) * 4, 9, 5, 49, 5) G.box(11, 9 + (U.room - 1) * 3, 65, 4, 9)
  local t = floor(S.t * 6) % 16 G.px(12 + t * 4, 59, 12)
  G.t(80, 11, "INPUT " .. U.two(U.room), 14) G.t(80, 18, B.rooms[U.room].short, 8)
  local l = {}
  for s = 1, 16 do if s ~= U.room then l[#l + 1] = { s, mtx[U.room][s] } end end
  table.sort(l, function(a, b) if a[2] == b[2] then return a[1] < b[1] end return a[2] < b[2] end)
  for i = 1, 4 do G.t(80, 21 + i * 7, U.two(l[i][1]), 10) G.tr(124, 21 + i * 7, string.format("-%d DB", floor(l[i][2])), 6) end
  G.t(80, 57, "404 AT " .. (floor(S.t) % 7 == 0 and "--" or U.two(B.host())), G.frame % 20 < 14 and 9 or 4)
end
local PN = { "MAINS", "VENT", "BOILER", "WIND", "RAIN" }
local function plant()
  local w = S.world
  local val = { w.power, w.vent, w.boiler, w.wind, w.rain }
  for k = 1, 5 do
    local y = 10 + (k - 1) * 10
    G.t(2, y + 2, PN[k], 8)
    local cx, cy = 37, y + 7
    local a = -2.6 + val[k] * 2.1
    G.ring(cx, cy, 8, 8, 4, 40, .57, .93) G.line(cx, cy, cx + math.cos(a) * 7, cy + math.sin(a) * 7, 15)
    G.fill(48, y, 64, 8, 0)
    for i = 0, 63 do local v = hist[k][(hi + i) % 64 + 1] G.lift(48 + i, y + 7 - floor(v * 7), 4 + i // 8) end
    G.h(48, 111, y + 8, 1)
    G.tr(127, y + 2, k == 1 and tostring(floor(225 * val[1])) or tostring(floor(val[k] * 100)), 9)
  end
end
local function findings()
  local n = min(12, S.findings or 0)
  for i = 0, 2 do
    local k = P.scroll + i
    local y = 11 + i * 17
    if k <= 12 then
      G.t(0, y, U.two(k), k <= n and 14 or 3)
      if k <= n then G.t(10, y, X.D.findings[k][1], 11) G.t(10, y + 7, X.D.findings[k][2], 11) else for x = 10, 118, 4 do G.fill(x, y + 2, 3, 1, 2) G.fill(x, y + 9, (x * 7) % 3 + 1, 1, 2) end end
      G.h(0, 127, y + 14, 1)
    end
  end
  G.fill(0, 61, floor(127 * n / 12), 2, 8)
end
local function status()
  local up = floor(S.sess)
  local rows = { { "WATCH", string.format("%d:%02d:%02d", up // 3600, up // 60 % 60, up % 60) }, { "TOTAL LISTENING", string.format("%d H %02d", floor(S.total or 0) // 3600, floor(S.total or 0) // 60 % 60) }, { "EVENTS", tostring(S.counts.events) }, { "ANOMALIES", tostring(S.counts.anomalies) }, { "TAPES", #T.tapes .. "/" .. T.max_tapes }, { "ROOMS SOUNDING", tostring(A.nbeds or 0) }, { "PROCESSOR", string.format("%d%%", floor(P.cpu)) } }
  for i, q in ipairs(rows) do local y = 5 + i * 7 G.t(2, y, q[1], 6) for x = 66, 84, 3 do G.px(x, y + 4, 2) end G.tr(126, y, q[2], 12) end
  G.h(0, 127, 60, 1) for i = 0, 127 do if (i * 13 + floor(S.t * 20)) % 29 == 0 then G.px(i, 60, 9) end end
end
function P.draw()
  G.clear()
  U.bar(NM[P.p])
  if P.p == 1 then sensors() elseif P.p == 2 then matrix() elseif P.p == 3 then plant() elseif P.p == 4 then findings() else status() end
  if P.test then
    local s = S.t - P.test
    G.dim(0, 9, 128, 55, .25)
    G.fill(14, 14, 100, 44, 0) G.box(14, 14, 100, 44, 8)
    G.T(20, 18, "SELF TEST", 15)
    local k = floor(s * 9)
    for i = 1, 16 do
      local x, y = 20 + ((i - 1) % 8) * 11, 30 + ((i - 1) // 8) * 9
      if i <= k then
        if i == 16 then G.t(x, y, "??", G.frame % 8 < 5 and 15 or 3) else G.t(x, y, U.two(i), 10) end
      else G.t(x, y, "--", 3) end
    end
    if k > 16 then G.t(20, 49, k > 26 and "16 ANSWERS BEFORE ASKED" or "15 OF 15 INPUTS PRESENT", 9) end
    if s > 5 then P.test = nil end
  end
end
function P.enc(n, d)
  if n == 2 then P.p = max(1, min(5, P.p + d))
  elseif P.p == 4 then P.scroll = max(1, min(10, P.scroll + d))
  else U.connect((U.room - 1 + d) % 16 + 1) end
end
function P.key(n, z)
  if z == 0 then return end
  if n == 2 then P.test = S.t
  else A.ev("tone", U.room, .5, 0, 0, 1.6, .05, .095, 0) S.trace[#S.trace + 1] = { r = U.room, t = S.t, a = 1 } S.room[U.room].lev = 1 U.say("1 KHZ IN " .. U.two(U.room)) end
end
function P.init(x) X = x G, S, A, B, T, U = x.G, x.S, x.A, x.B, x.T, x.U end
return P
