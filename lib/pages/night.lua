-- night mode: the system watches by itself and wakes nobody. in the morning there is a report
local P = { sens = .5, dwell = 40, report = false, next = 0 }
local X, G, S, A, B, T, U
local floor, min, max = math.floor, math.min, math.max
local start
local function begin()
  start = { t = S.t, clock = S.clock():sub(1, 5), date = S.date(), ev = S.counts.events, an = S.counts.anomalies, mo = S.counts.motion, ra = S.counts.rare, tp = T.tseq, rooms = {} }
  for r = 1, 16 do start.rooms[r] = S.room[r].count end
end
local function summary()
  local b, n = 1, -1
  for r = 1, 16 do local d = S.room[r].count - start.rooms[r] if d > n then b, n = r, d end end
  return { from = start.clock, to = S.clock():sub(1, 5), date = start.date, min = floor((S.t - start.t) / 60), ev = S.counts.events - start.ev, an = S.counts.anomalies - start.an, mo = S.counts.motion - start.mo, ra = S.counts.rare - start.ra, tp = T.tseq - start.tp, room = b, n = n }
end
function P.arm(on)
  if on == S.night then return end
  S.night = on
  if on then begin() P.next = S.t + P.dwell
  elseif start then
    local s = summary()
    if s.min >= 1 then table.insert(T.reports, 1, s) T.reports[9] = nil T.save() P.report = true P.ri = 1 end
  end
end
function P.tick()                        -- the watch continues on every screen while armed
  if not S.night then return end
  if U.page ~= 5 then return end
  local best, bv
  for r = 1, 16 do local R = S.room[r] local v = R.level * .7 + R.motion + (R.anom and S.t - R.anom < 12 and .8 or 0) if not bv or v > bv then best, bv = r, v end end
  if best ~= U.room and bv > 1.25 - P.sens and S.t > (P.hold or 0) then U.connect(best, true) P.hold = S.t + 9 P.next = S.t + P.dwell
  elseif S.t > P.next then U.connect((U.room + ({ 3, 5, 7, 11 })[math.random(1, 4)] - 1) % 16 + 1, true) P.next = S.t + P.dwell * (.7 + math.random() * .6) end
end
local function radar(cx, cy, rad, l)
  G.ring(cx, cy, rad, rad, 2, 60) G.ring(cx, cy, rad * .55, rad * .55, 1, 40)
  local a = S.t * .8
  for k = 0, 7 do local q = a - k * .07 G.line(cx, cy, cx + math.cos(q) * rad, cy + math.sin(q) * rad, max(0, l - k)) end
  for r = 1, 16 do
    local q = r / 16 * 6.2832
    local d = rad * (.3 + .62 * ((r * 7) % 16) / 16)
    local since = (a - q) % 6.2832
    local R = S.room[r]
    local v = floor((1 - since / 6.2832) * (3 + R.level * 12 + R.motion * 8))
    if r == U.room then v = max(v, 9) end
    if v > 0 then G.lift(cx + math.cos(q) * d, cy + math.sin(q) * d, min(15, v)) if R.level > .25 or r == U.room then G.ring(cx + math.cos(q) * d, cy + math.sin(q) * d, 2, 2, min(12, v), 8) end end
  end
end
local function report()
  G.clear()
  G.fill(0, 0, 128, 10, 11) G.T(3, 1, "NIGHT REPORT", 0)
  local l = S.night and start and { summary() } or T.reports
  P.ri = max(1, min(#l, P.ri or 1))
  local s = l[P.ri]
  if not s then G.tc(64, 34, "NO NIGHTS ON FILE", 6) return end
  G.tr(125, 3, S.night and "RUNNING" or (P.ri .. "/" .. #l), 0)
  G.t(4, 14, s.date .. "  " .. s.from .. " - " .. s.to, 9) G.tr(124, 14, string.format("%dH%02d", s.min // 60, s.min % 60), 9)
  local rows = { { "EVENTS", s.ev }, { "MOTION", s.mo }, { "ANOMALIES", s.an }, { "UNEXPLAINED", s.ra }, { "TAPES", s.tp } }
  for i, q in ipairs(rows) do local y = 17 + i * 6 G.t(4, y, q[1], 6) for x = 52, 76, 3 do G.px(x, y + 4, 2) end G.tr(92, y, tostring(q[2]), q[2] > 0 and 14 or 5) end
  G.T2(101, 23, U.two(s.room), 13) G.tc(112, 41, "LOUDEST", 5)
  G.h(4, 123, 54, 2)
  local f = s.ra > 1 and "DO NOT SHOW TO DAY STAFF" or s.an > 6 and "SOMEBODY WAS HERE" or s.an > 2 and "REFER TO INVESTIGATION" or s.ev > 8 and "BUILDING RESTLESS" or "NOTHING TO REPORT"
  G.tc(64, 57, f, 10)
end
function P.draw()
  if P.report then report() return end
  G.clear()
  local R = S.room[U.room]
  if S.night then
    local a, b, c = X.pages[2].light(U.room)
    local m = G.room_layers(U.room, R.alt)
    local pan = 32 + floor(math.sin(S.t * .06) * 30)
    if U.room == 16 and S.t > R.glitch and R.level < .25 then G.static(0, 0, 128, 64, 0, 2) else G.scene(m, pan, 0, 0, 0, 128, 64, a * .24, b * .62, c * .32, 1) end
    G.tube(0, 0, 128, 64, S.t)
    G.sh(4, 4, U.two(U.room) .. " " .. B.rooms[U.room].name, 8)
    local l = A.lev[5] or 0
    G.h(4, 4 + l * 3, 60, 8)
    G.T(95, 54, S.clock():sub(1, 5), 9)
    if U.recmark(4, 50) then G.sh(10, 51, "TAPE", 6) end
    if R.motion > .15 and R.mx then G.brackets(floor(R.mx - 8), floor(R.my - 8), 16, 18, 2, 10) end
  else
    radar(31, 33, 27, 7)
    G.T2(68, 8, S.clock():sub(1, 5), 14)
    G.t(68, 26, S.date(), 7)
    G.h(68, 124, 33, 2)
    G.t(68, 36, "SENSITIVITY", 5) G.fill(68, 43, 56, 2, 1) G.fill(68, 43, floor(P.sens * 56), 2, 11)
    G.t(68, 48, "DWELL", 5) G.tr(124, 48, floor(P.dwell) .. " S", 11)
    G.t(68, 57, "STANDBY", G.frame % 30 < 18 and 9 or 3) G.tr(124, 57, "K3 ARM", 5)
  end
end
function P.enc(n, d)
  if P.report then P.ri = (P.ri or 1) + (n == 2 and d or 0) return end
  if n == 2 then P.sens = max(0, min(1, P.sens + d * .05)) U.say("SENSITIVITY " .. floor(P.sens * 100 + .5)) else P.dwell = max(10, min(300, P.dwell + d * 5)) U.say("DWELL " .. floor(P.dwell) .. " S") end
  T.set.sens = P.sens T.set.dwell = P.dwell
end
function P.key(n, z)
  if z == 0 then return end
  if n == 2 then P.report = not P.report P.ri = 1 return end
  P.report = false
  P.arm(not S.night)
  if not P.report then U.say(S.night and "ARMED" or "DISARMED") end
end
function P.leave() P.report = false end
function P.enter() if S.night then P.next = S.t + P.dwell end end
function P.init(x) X = x G, S, A, B, T, U = x.G, x.S, x.A, x.B, x.T, x.U P.sens = T.set.sens or P.sens P.dwell = T.set.dwell or P.dwell end
return P
