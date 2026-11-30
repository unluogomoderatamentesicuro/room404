-- investigation: somewhere in the building, in a narrow band, something is making this sound.
-- walk the microphone nearer, close the filter around it, hold it until the system is sure.
local P = { f = 700, case = nil, hold = 0, down = false }
local X, G, S, A, B, T, U
local floor, min, max = math.floor, math.min, math.max
local LO, HI = 120, 6500
local function y_of(f) return 47 - math.log(f / LO) / math.log(HI / LO) * 36 end
local rowband = {}
for y = 10, 48 do local f = LO * (HI / LO) ^ ((47 - y) / 36) rowband[y] = max(1, min(15, floor(math.log(f / 45) / math.log(1.46) + 1.5))) end
local function open() local l = {} for _, c in ipairs(S.cases) do if c.state == "open" then l[#l + 1] = c end end return l end
local function pick(c)
  P.case = c P.hold = 0
  if c then engine.anom(c.src, c.tone, c.freq, c.amp) else engine.anom(1, 0, 500, 0) end
end
local function probe() engine.probe(P.case and .9 or 0, P.f, .13) end
local verdict
local function solve(c)
  S.close_case(c, true)
  S.findings = (S.findings or 0) + 1
  local k = (S.findings - 1) % #X.D.findings + 1
  verdict = { t = S.t, c = c, k = k }
  T.add{ room = c.src, class = "RARE", label = "CASE " .. c.id .. " IDENTIFIED", conf = floor(80 + math.random() * 19), flag = "R" }
  local R = S.room[c.src]
  if R.opened < 5 then R.opened = R.opened + 1 R.heard = max(R.heard, X.D.minutes[R.opened] * 60) S.alert(c.src, "FILE OPENED", 1) end
  T.begin(c.src, "CASE " .. c.id, "EVIDENCE", 12)
  pick(nil) probe()
  T.save()
end
function P.draw(dt)
  G.clear()
  if verdict then
    local s = S.t - verdict.t
    local m = G.room_layers(verdict.c.src, true)
    G.scene(m, 32, 0, 0, 0, 128, 64, 0, .20, .10, 1) G.tube(0, 0, 128, 64, S.t)
    G.fill(0, 0, 128, 11, 13) G.T(3, 2, "CASE " .. verdict.c.id, 0) G.tr(125, 3, "FINDING " .. verdict.k .. "/" .. #X.D.findings, 0)
    G.sh(5, 18, "SOURCE " .. U.two(verdict.c.src) .. " " .. B.rooms[verdict.c.src].name, 12) G.sh(5, 26, string.format("%d HZ   %s", floor(verdict.c.freq), verdict.c.kind), 8)
    local f = X.D.findings[verdict.k]
    local n = floor(max(0, s - .8) * 18)
    G.fill(0, 38, 128, 19, 0)
    G.t(5, 41, f[1]:sub(1, n), 15) if n > #f[1] then G.t(5, 49, f[2]:sub(1, n - #f[1]), 15) end
    if s > 3 and G.frame % 24 < 14 then G.tr(124, 58, "K3", 6) end
    return
  end
  U.bar("CASE")
  local l = open()
  if not P.case or P.case.state ~= "open" then if P.case then pick(nil) end if l[1] then pick(l[1]) end probe() end
  local c = P.case
  -- waterfall, with the filter drawn across it
  local spec, ti = X.pages[2].history()
  local fb = G.fb
  local k0 = ti % 128
  for x = 0, 83 do
    local s = spec[(k0 + 44 + x) % 128 + 1]
    for y = 10, 48 do local v = s[rowband[y]] if v > 0 then fb[y * 128 + x + 1] = v end end
  end
  for i, f in ipairs{ 200, 400, 800, 1600, 3200 } do local y = floor(y_of(f)) G.h(0, 2, y, 5)  end
  if c then
    local q, near, band = S.clarity(c, U.room, P.f)
    P.q = q
    if P.down and q > .42 then P.hold = P.hold + dt * (.10 + q * .22) else P.hold = max(0, P.hold - dt * .3) end
    if P.hold >= 1 then solve(c) return end
    local y = floor(y_of(P.f))
    G.h(0, 83, y - 2, 4) G.h(0, 83, y + 2, 4) for x = floor(S.t * 30) % 4, 83, 4 do G.lift(x, y, 13) end
    G.t(86, y - 2 < 10 and 10 or min(40, y - 2), string.format("%d", floor(P.f)), 15)
    -- what the probe makes of it
    for x = 0, 83 do local a = math.sin(x * P.f / 900 + S.t * 9) * q * 2.6 + (math.random() - .5) * (1 - q) * 2.4 G.lift(x, floor(52 + a), 5 + floor(q * 9)) end
    G.tr(127, 11, "C" .. c.id, 9)
    local s = c.kind while G.w(s) > 40 do s = s:sub(1, -2) end G.tr(127, 18, s, 6)
    -- field strength, a needle
    local a = -2.5 + q * 1.9 + math.sin(S.t * 13) * .02
    G.ring(113, 42, 13, 13, 4, 60, .58, .93)
    G.line(113, 42, 113 + math.cos(a) * 12, 42 + math.sin(a) * 12, 15)
    for i = 0, 2 do G.px(110 + i * 3, 44, near > i * .3 + .2 and 14 or 2) end
    G.tr(127, 49, U.two(U.room) .. " " .. B.rooms[U.room].tag, 12)
    G.fill(0, 58, 128, 5, 1) G.fill(0, 58, floor(P.hold * 128), 5, 14)
    G.tc(64, 58, P.hold > .02 and "IDENTIFYING" or (q > .42 and "SIGNAL. HOLD K3" or (near > .6 and "ROOM CORRECT. TUNE" or band > .6 and "BAND CORRECT. MOVE" or "SEARCHING")), P.hold > .5 and 0 or 9)
  else
    for x = 0, 83 do G.lift(x, 52 + floor((math.random() - .5) * 2.4), 4) end
    local a = S.t * 1.1
    G.ring(106, 32, 18, 18, 3, 60) for k = 0, 6 do G.line(106, 32, 106 + math.cos(a - k * .06) * 18, 32 + math.sin(a - k * .06) * 18, max(0, 8 - k)) end
    G.t(2, 58, "NO OPEN CASES. KEEP LISTENING.", 8) G.tr(127, 58, string.format("%02d/12", min(12, S.findings or 0)), 6)
  end
  if #l > 1 then G.t(90, 1, "", 0) for i = 1, #l do G.fill(102 + i * 3, 25, 2, 2, l[i] == c and 15 or 4) end end
end
function P.enc(n, d)
  if verdict then return end
  if n == 2 then U.connect((U.room - 1 + d) % 16 + 1) else P.f = max(LO * 1.1, min(HI * .94, P.f * 2 ^ (d / 24))) probe() end
end
function P.key(n, z)
  if n == 3 then P.down = z == 1 end
  if z == 0 then return end
  if verdict then if S.t - verdict.t > 2.5 then verdict = nil end P.down = false return end
  if n == 2 then local l = open() local k = 0 for i, c in ipairs(l) do if c == P.case then k = i end end if #l > 0 then pick(l[k % #l + 1]) probe() end end
end
function P.enter() local l = open() pick(l[1]) probe() verdict = nil P.down = false end
function P.leave() engine.probe(0, 600, .13) engine.anom(1, 0, 500, 0) P.case = nil P.down = false end
function P.init(x) X = x G, S, A, B, T, U = x.G, x.S, x.A, x.B, x.T, x.U end
return P
