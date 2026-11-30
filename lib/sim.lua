-- sim.lua: the building. it goes on whether or not anyone is listening,
-- and it prefers not to be listened to.
local S = {}
local B, E, A, O            -- building, events, audio, options/hooks
local rnd, irnd
local floor, min, max = math.floor, math.min, math.max
local function clamp(x, a, b) return x < a and a or (x > b and b or x) end

S.t = 0
S.room = {}
S.world = { power = 1, vent = .5, boiler = 0, wind = .4, rain = 0 }
S.alerts = {}
S.cases = {}
S.counts = { events = 0, motion = 0, anomalies = 0, rare = 0, cases = 0 }
S.sess = 0                  -- seconds of uninterrupted watch
S.night = false
S.trace = {}                -- recent propagating events, for the map
S.rare_next = {}

-- time ---------------------------------------------------------------------
local queue, qn, seq = {}, 0, 0
function S.at(dt, f)
  seq = seq + 1
  queue[#queue + 1] = { S.t + max(dt, 0), seq, f }
  qn = #queue
end
local function run_queue()
  local i, due = 1, nil
  while i <= #queue do
    if queue[i][1] <= S.t then
      due = due or {} due[#due + 1] = queue[i]
      queue[i] = queue[#queue] queue[#queue] = nil
    else i = i + 1 end
  end
  if due then
    table.sort(due, function(a, b) if a[1] == b[1] then return a[2] < b[2] end return a[1] < b[1] end)
    for _, q in ipairs(due) do q[3]() end
  end
end
function S.pending() return #queue end

local MON = { "JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC" }
S.first = 0
local daykey, daystr
function S.date()
  local d = floor((os.time() - S.first) / 86400)
  if d < 0 then d = 0 end
  if d ~= daykey then
    daykey = d
    local x = os.date("*t", os.time{ year = 1991, month = 11, day = 14, hour = 12 } + d * 86400)
    daystr = string.format("%02d %s %d", x.day, MON[x.month], x.year)
  end
  return daystr
end
function S.clock() return os.date("%H:%M:%S") end
function S.hour() return tonumber(os.date("%H")) end
function S.dark() local h = S.hour() return S.night or h >= 22 or h < 6 end

-- helpers ------------------------------------------------------------------
function S.observed(r) return A.direct(r) end
local function excite(r, a, dur)
  local R = S.room[r]
  R.lev = max(R.lev, min(1, a))
  if dur and dur > .5 then R.sus = max(R.sus, a * .7) R.sust = max(R.sust, S.t + dur) end
end
function S.alert(r, text, level)
  table.insert(S.alerts, 1, { t = S.t, room = r, text = text, level = level or 1, clock = os.date("%H:%M:%S") })
  S.alerts[13] = nil
  if level and level >= 2 and S.room[r] then S.room[r].alarm = S.t end
  if O.on_alert then O.on_alert(S.alerts[1]) end
end
function S.motion(r, strength)
  local R = S.room[r]
  if R.motion < .25 and strength > .5 then
    S.counts.motion = S.counts.motion + 1
    if S.t - (R.motion_alert or -999) > 110 then
      R.motion_alert = S.t
      S.alert(r, "MOTION", 2)
      O.log{ room = r, class = "MOTION", label = "MOTION SENSOR", conf = irnd(61, 98) }
    end
  end
  R.motion = max(R.motion, strength)
  R.mx, R.my = R.mx and clamp(R.mx + rnd(-14, 14), 22, 100) or rnd(30, 90), rnd(22, 40)
end
local function ripple(r, a) S.trace[#S.trace + 1] = { r = r, t = S.t, a = a } if #S.trace > 12 then table.remove(S.trace, 1) end end

-- sounds in a room ---------------------------------------------------------
local function hands(r, lead)
  local o = { room = r }
  local R = B.rooms[r]
  function o.chance(p) return math.random() < p end
  function o.smp(t, name, amp, pan, rate, lpf)
    S.at(lead + t, function() excite(r, amp * 1.3) A.smp(r, name, amp, pan or 0, rate or 1, lpf or 16000) end)
  end
  function o.ev(t, kind, amp, p1, p2, dur, a, b, atk)
    S.at(lead + t, function() excite(r, amp, dur) A.ev(kind, r, amp, p1, p2, dur, atk or .2, a or .5, b or .5) end)
  end
  function o.flicker(t, d) S.at(lead + t, function() S.room[r].flick = S.t + d if math.random() < .5 then S.room[r].lamp = true end end) end
  function o.say(t, list, amp)
    for _, w in ipairs(list) do
      o.smp(t, w, amp, .1, 1, 3600)
      t = t + ((w:sub(1, 3) == "num") and .78 or 1.5)
    end
    return t + 1
  end
  function o.steps(n, gap, amp, p0, p1)
    p0 = p0 or rnd(-.9, .9) p1 = p1 or rnd(-.9, .9)
    local t = 0
    for i = 1, n do
      o.smp(t, "step_" .. R.step, amp * rnd(.75, 1.1), p0 + (p1 - p0) * (i - 1) / max(1, n - 1), rnd(.94, 1.05))
      t = t + gap * rnd(.92, 1.08)
    end
    return t
  end
  function o.door(heavy)
    local w = B.ways(r)
    if #w == 0 then o.smp(0, "knock_low", .5, 0, .9) return 2 end
    local d = w[irnd(1, #w)]
    return S.door(d.e, r, lead, heavy)
  end
  function o.echo()
    local tape = O.random_tape and O.random_tape()
    local d = rnd(8, 18)
    if tape then
      S.at(lead, function() excite(r, .3, d) A.echo(tape.path, r, rnd(.3, .5), ({ .25, .5, .5, .75, 1, -.5 })[irnd(1, 6)], d, rnd(0, .5)) end)
    else
      local nm = ({ "step_tile", "door_close", "phone_ring", "chair", "knock_pipe" })[irnd(1, 5)]
      for i = 0, irnd(2, 5) do o.smp(i * rnd(.9, 1.6), nm, .3, rnd(-.3, .3), rnd(.3, .5), 1400) end
    end
    return d
  end
  return o
end

function S.door(e, from, lead, heavy, want)
  lead = lead or 0
  local to = B.other(e, from)
  local p = rnd(-.7, .7)
  local open = want
  if open == nil then open = e.open < .5 end
  local name = open and "door_open" or ((heavy or e.heavy) and "door_heavy" or "door_close")
  local amp, rate = rnd(.3, .5), rnd(.85, 1.1)
  S.at(lead, function()
    excite(from, .5) excite(to, .4)
    A.smp(from, name, amp, p, rate, 12000)
    A.smp(to, name, amp * .75, -p, rate, 5000)
    ripple(from, .8)
  end)
  S.at(lead + (open and .5 or .9), function() B.set_door(e, open and rnd(.3, 1) or 0) end)
  return 2.6
end

-- an event happens ---------------------------------------------------------
-- returns its duration. a recorder is started a second before the sound, because the system has always been able to do that
function S.emit(r, kind, opt)
  opt = opt or {}
  local k = E.kinds[kind]
  if not k then return 0 end
  local odd = opt.odd
  if odd == nil then odd = k.odd and math.random() < k.odd end
  local note = opt.force or not k.quiet or odd or math.random() < .18
  local tape = nil
  local lead = .02
  if note and O.want_tape and O.want_tape(r, k, odd, opt.rare) then
    tape = O.begin_tape(r, opt.label or k[1], opt.rare and "RARE" or (odd and "ANOMALY" or "EVENT"), opt.rare and 24 or nil)
    if tape then lead = 1.0 end
  end
  local o = hands(r, lead)
  local d = k.f(o) or 3
  local R = S.room[r]
  R.busy = S.t + lead + d
  ripple(r, opt.rare and 1 or .6)
  if k.glitch then S.at(lead, function() R.glitch = S.t + min(d, 5) end) end
  if tape then O.extend_tape(tape, lead + d + 1.2) end
  if note then
    R.count = R.count + 1
    S.counts.events = S.counts.events + 1
    local e = { room = r, class = k[2], label = opt.label or k[1], conf = odd and irnd(8, 46) or irnd(52, 97), flag = opt.rare and "R" or (odd and "A" or ""), tape = tape and tape.id }
    S.at(lead, function()
      O.log(e)
      R.last = S.t R.last_label = e.label
      if odd and not opt.rare then S.anomaly(({ VOICE = "VOICE", FOOTSTEPS = "NO MOTION", ["SIGNAL 16"] = "INPUT 16" })[k[2]] or "UNCLASSIFIED", r) end
    end)
  end
  if k.alt and math.random() < k.alt then S.at(lead + d, function() if not S.observed(r) then R.alt = not R.alt end end) end
  return d, tape
end

-- anomalies ----------------------------------------------------------------
local KIND = { ["NO MOTION"] = 1, ["NO SOUND"] = 4, VOICE = 0, SILENCE = 4, TRANSIT = 1, PATTERN = 1, ["INPUT 16"] = 2, TEMPERATURE = 2, UNCLASSIFIED = 3 }
function S.anomaly(kind, r, quiet)
  if kind ~= "INPUT 16" and (S.t - (S.lastanom or -999) < 170 or S.t - (S.room[r].anom or -999) < 300) then return end
  S.lastanom = S.t
  S.counts.anomalies = S.counts.anomalies + 1
  S.room[r].anom = S.t
  if not quiet then S.alert(r, "ANOMALY: " .. kind, 3) end
  local open = 0
  for _, c in ipairs(S.cases) do
    if c.state == "open" then open = open + 1 if c.room == r and S.t - c.t < 240 then return end end
  end
  if open >= 5 then return end
  local src = r
  if math.random() < .45 then local w = B.ways(r) if #w > 0 then src = w[irnd(1, #w)].to end end
  S.counts.cases = S.counts.cases + 1
  table.insert(S.cases, 1, { id = S.counts.cases, kind = kind, room = r, src = src, t = S.t, clock = os.date("%H:%M"), freq = 170 * (24 ^ math.random()), tone = KIND[kind] or 3,
    amp = rnd(.12, .24), life = rnd(480, 1100), prog = 0, state = "open" })
  S.cases[25] = nil
end

-- the ones who walk --------------------------------------------------------
local ROUND = { 2, 5, 1, 5, 9, 5, 8, 5, 13, 14, 7, 12, 14, 13, 6, 10, 6, 4, 6, 3, 11, 6, 13, 5, 2 }
S.who = {
  { id = "ROUNDS", gap = .58, amp = .4, at = 2, k = 1, sound = true, motion = .95, out = true },
  { id = "WANDERER", gap = .82, amp = .3, at = 12, sound = true, motion = .55, out = true },
  { id = "PIPES", at = 7, out = true },
  { id = "ABSENCE", at = 15, out = true },
  { id = "OTHER", gap = .7, amp = .34, at = 13, sound = true, motion = 0, out = true },
}
local function enter(w, to, t)         -- walk through the door into the next room
  local from = w.at
  local e = B.door_between(from, to)
  if e and e.open < .3 and w.sound then S.door(e, from, t, false, true) t = t + 1.5 end
  local n = irnd(4, 10)
  local see = math.random() < w.motion
  local dur = n * w.gap
  S.at(t, function() w.at = to w.moving = true end)
  if w.sound then
    local heard = math.random() < .93
    local tape = heard and O.want_tape and O.want_tape(to, { "FOOTSTEPS", "FOOTSTEPS" }, not see, false) and O.begin_tape(to, "FOOTSTEPS", see and "EVENT" or "ANOMALY")
    if tape then t = t + .8 O.extend_tape(tape, 1 + dur + 2) end
    if heard then hands(to, t).steps(n, w.gap, w.amp, B.pan_from(to, from), rnd(-.4, .4)) end
    S.at(t, function()
      ripple(to, .5)
      if see then S.motion(to, 1) end
      if heard then O.log{ room = to, class = "FOOTSTEPS", label = "FOOTSTEPS", conf = irnd(40, 95), flag = see and "" or "A", tape = tape and tape.id } S.room[to].count = S.room[to].count + 1 S.counts.events = S.counts.events + 1 S.room[to].last = S.t S.room[to].last_label = "FOOTSTEPS" end
      if see and not heard then S.anomaly("NO SOUND", to) elseif heard and not see and math.random() < .3 then S.anomaly("NO MOTION", to) end
      if not S.observed(to) and math.random() < .12 then S.room[to].alt = not S.room[to].alt end
      if not S.observed(to) and math.random() < .10 then S.room[to].lamp = not S.room[to].lamp A.smp(to, "relay", .25, .6, 1.3, 12000) end
    end)
    if see then for i = 1, floor(dur) do S.at(t + i, function() S.motion(to, rnd(.5, 1)) end) end end
  end
  t = t + dur
  if e and w.sound and math.random() < .7 then S.door(e, to, t + .6, false, false) t = t + 2.2 end
  S.at(t, function() w.moving = false end)
  return t
end
local function unwatched(list, p)      -- it would rather not be where you are
  local t = {}
  for _, x in ipairs(list) do if not S.observed(x) or math.random() > p then t[#t + 1] = x end end
  return #t > 0 and t[irnd(1, #t)] or list[irnd(1, #list)]
end
local shy = .55
local act = {}
function act.ROUNDS(w)
  if w.out then return end
  w.k = w.k + 1
  if w.k > #ROUND then w.out = true w.next = S.t + rnd(900, 2400) / O.activity() return end
  local t = enter(w, ROUND[w.k], 0)
  if w.k % 3 == 0 and math.random() < .5 then hands(ROUND[w.k], t).smp(.4, "keys", rnd(.2, .35), rnd(-.5, .5), 1) t = t + 2 end
  w.next = S.t + t + rnd(1.5, 14)
end
function act.WANDERER(w)
  local ways = {}
  for _, x in ipairs(B.ways(w.at)) do ways[#ways + 1] = x.to end
  local t = enter(w, unwatched(ways, shy), 0)
  if math.random() < .2 then S.at(t + rnd(1, 5), function() S.emit(w.at, ({ "knock", "chair", "drag", "paper", "breath", "knocklow" })[irnd(1, 6)]) end) t = t + 8 end
  w.legs = (w.legs or irnd(2, 7)) - 1
  if w.legs <= 0 then w.out = true w.legs = nil w.next = S.t + t + rnd(240, 1100) / O.activity()
  else w.next = S.t + t + (math.random() < .35 and rnd(15, 70) or rnd(2, 12)) end
end
function act.PIPES(w)
  local p = B.pipes(w.at)
  if #p == 0 then w.at = 7 p = B.pipes(7) end
  local to = unwatched(p, .3)
  w.at = to
  hands(to, 0).smp(0, "knock_pipe", rnd(.2, .45), rnd(-.6, .6), rnd(.75, .95))
  if math.random() < .4 then hands(to, 0).smp(.35, "knock_pipe", rnd(.1, .3), rnd(-.6, .6), rnd(.75, .95)) end
  if math.random() < .25 then O.log{ room = to, class = "PIPES", label = "MOVEMENT IN PIPE", conf = irnd(25, 60) } S.room[to].count = S.room[to].count + 1 end
  S.room[to].vib = 1 ripple(to, .4)
  w.legs = (w.legs or irnd(4, 12)) - 1
  if w.legs <= 0 then w.out = true w.legs = nil w.next = S.t + rnd(300, 1500) / O.activity()
  else w.next = S.t + (math.random() < .2 and rnd(6, 25) or rnd(.8, 3.5)) end
end
function act.ABSENCE(w)
  local R = S.room[w.at]
  R.hush = 1 A.duck(w.at, 1)
  w.legs = (w.legs or irnd(2, 5)) - 1
  if w.legs < 0 then w.out = true w.legs = nil w.next = S.t + rnd(900, 2800) / O.activity() return end
  local to = unwatched(B.pipes(w.at)[1] and B.pipes(w.at) or { 7 }, .2)
  if w.legs == 0 then to = B.host() end
  w.at = to
  S.room[to].hush = .04 A.duck(to, .04)
  S.room[to].cold = 1
  local stay = rnd(25, 90)
  if math.random() < .5 then S.at(rnd(12, 20), function() if w.at == to and S.room[to].hush < .5 then S.anomaly("SILENCE", to) O.log{ room = to, class = "ANOMALY", label = "LEVEL BELOW FLOOR", conf = irnd(70, 99), flag = "A" } end end) end
  w.next = S.t + stay
end
function act.OTHER(w)                  -- crosses rooms that have no door between them
  local to = irnd(1, 15)
  if S.observed(to) and math.random() < .6 then to = irnd(1, 15) end
  local n = irnd(3, 7)
  hands(to, 0).steps(n, w.gap, w.amp, rnd(-.8, .8), rnd(-.8, .8))
  O.log{ room = to, class = "FOOTSTEPS", label = "FOOTSTEPS", conf = irnd(20, 70), flag = "A" }
  S.room[to].count = S.room[to].count + 1 S.room[to].last = S.t S.room[to].last_label = "FOOTSTEPS"
  w.legs = (w.legs or irnd(2, 4)) - 1
  if w.legs <= 0 then S.anomaly("TRANSIT", to) w.out = true w.legs = nil w.next = S.t + rnd(1200, 3600) / O.activity()
  else w.next = S.t + n * w.gap + rnd(1, 4) end
  w.at = to
end
local function set_out(w)              -- it begins to move again
  w.out = false
  if w.id == "ROUNDS" then w.k = 1 w.at = 2 hands(2, 0).smp(0, "chair", .35, .2, .9) hands(2, 0).smp(1.2, "keys", .3, .3, 1) w.next = S.t + 3
  elseif w.id == "ABSENCE" then w.at = 15 w.next = S.t
  else w.next = S.t end
end

-- rare events --------------------------------------------------------------
local rare = {}
function rare.storm()
  S.world.raint = rnd(.7, 1) S.world.windt = 1 S.world.storm = S.t + rnd(240, 600)
  for i = 1, irnd(4, 9) do S.at(rnd(5, 400), function()
    local a = rnd(.3, .6)
    for _, r in ipairs{ 1, 6, 10, 13, 9 } do A.smp(r, "thunder", a * (r == 6 and 1 or .6), rnd(-.4, .4), rnd(.7, 1), 400) excite(r, a) end
    S.flash = S.t
  end) end
  return 1
end
function rare.echo() S.emit(16, "echo", { rare = true, label = "ROOM 404 REPLAYS", force = true, odd = true }) S.anomaly("INPUT 16", 16) return 16 end
function rare.call()
  local tape = O.begin_tape and O.begin_tape(1, "TELEPHONE", "RARE", 34)
  local o = hands(1, tape and 1 or 0)
  local n = irnd(4, 7)
  for i = 0, n - 1 do o.smp(i * 4, "phone_ring", .42, .2, 1) end
  local t = n * 4 - 1.6
  o.smp(t, "phone_lift", .5, .2, 1)
  hands(16, t).smp(1.2, "say_line", .2, 0, .97, 2400)
  hands(1, t).smp(4, "murmur", .09, .2, .92, 1600)
  o.smp(t + 11, "phone_lift", .4, .2, .9)
  S.at(t + 1, function() S.motion(1, 1) end)
  return 1, tape
end
function rare.reply()
  local a, b = 7, ({ 12, 14, 15, 11 })[irnd(1, 4)]
  local tape = O.begin_tape and O.begin_tape(a, "KNOCKS ANSWERED", "RARE", 30)
  local t = tape and 1 or 0
  for k = 1, 2 do
    for i = 0, 3 do hands(a, t).smp(i * .52, "knock_pipe", .42, -.3, .86) end t = t + 2.08 + 1.2
    for i = 0, 3 do hands(a, t).smp(i * .52, "knock_pipe", .42, -.3, .86) end t = t + 2.08 + rnd(4, 7)
    for i = 0, (k == 1 and 3 or 4) do hands(b, t).smp(i * .6, "knock_low", .6, .2, .9) hands(a, t).smp(i * .6, "knock_pipe", .10, .5, .6, 700) end t = t + 4
  end
  S.at(t, function() S.anomaly("PATTERN", b) end)
  return a, tape
end
function rare.blackout()
  S.world.dark = S.t + rnd(35, 80)
  for r = 1, 15 do S.room[r].flick = S.t + 1.2 end
  for _, r in ipairs{ 8, 2, 5 } do hands(r, 0).smp(0, "relay", .6, 0, .6) hands(r, 0).smp(.1, "knock_low", .3, 0, .8) end
  local r = ({ 5, 6, 13, 12 })[irnd(1, 4)]
  S.at(rnd(14, 24), function() hands(r, 0).steps(irnd(5, 9), .74, .34) O.log{ room = r, class = "FOOTSTEPS", label = "FOOTSTEPS IN DARK", conf = irnd(50, 90), flag = "A" } end)
  return 8
end
function rare.rollcall()
  local tape = O.begin_tape and O.begin_tape(5, "ROLL CALL", "RARE", 60)
  local t = tape and 1 or 0
  local o5, o6, o1 = hands(5, t), hands(6, t), hands(1, t)
  local function say(at, w, amp) o5.smp(at, w, amp, 0, 1, 3600) o6.smp(at + .04, w, amp * .7, .3, 1, 3000) o1.smp(at + .03, w, amp * .5, -.3, 1, 2600) end
  say(0, "say_attention", .3)
  local at = 2.4
  for i = 1, 15 do
    say(at, string.format("num_%02d", i), .3)
    local a = at
    S.at(t + a, function() S.room[i].ping = S.t end)
    if i == 12 or i == 7 then hands(i, t).smp(at + 1.1, "knock_low", .4, 0, .95) end
    at = at + 2.1
  end
  at = at + 3 say(at, "num_16", .3)
  hands(16, t).smp(at + 4.5, "say_present", .26, 0, .82, 2600)
  S.at(t + at + 5, function() S.room[16].ping = S.t S.anomaly("INPUT 16", 16) end)
  if tape then O.extend_tape(tape, 50) end
  return 5, tape
end
function rare.waltz()
  local r = math.random() < .5 and 9 or 10
  local tape = O.begin_tape and O.begin_tape(r, "MUSIC", "RARE", 32)
  hands(r, tape and 1 or 0).smp(0, "music", .3, rnd(-.3, .3), rnd(.8, .96), 2600)
  S.room[r].sus = .5 S.room[r].sust = S.t + 28
  return r, tape
end
function rare.doors()
  local l, t = { 10, 4, 3, 11, 6, 13, 1, 2, 9, 8, 5, 14, 7, 12 }, 0
  for _, r in ipairs(l) do for _, w in ipairs(B.ways(r)) do if w.e.open > .1 then local e, rr = w.e, r S.at(t, function() S.door(e, rr, 0, true, false) end) t = t + rnd(.5, 1.6) break end end
    hands(r, t).smp(0, "door_close", rnd(.25, .45), rnd(-.5, .5), rnd(.85, 1)) t = t + rnd(.6, 1.4) end
  hands(16, t).smp(3, "door_open", .35, 0, .7, 2500)
  return 13
end
function rare.procession()
  local path, t = { 13, 5, 1 }, 0
  local tape = O.begin_tape and O.begin_tape(5, "MANY FOOTSTEPS", "RARE", 40)
  for _, r in ipairs(path) do
    for k = 1, 5 do hands(r, t + k * rnd(.2, .7)).steps(irnd(8, 12), rnd(.6, .72), rnd(.12, .24), B.pan_from(r, 13), B.pan_from(r, 1)) end
    local rr = r
    S.at(t, function() S.motion(rr, 1) ripple(rr, 1) end)
    t = t + 7
  end
  return 5, tape
end
function rare.hush()
  for r = 1, 16 do S.room[r].hush = .02 A.duck(r, .02) end
  S.quiet = S.t + 34
  S.at(34, function() local r = irnd(1, 15) hands(r, 0).steps(1, 1, .4) end)
  S.at(38, function() for r = 1, 16 do S.room[r].hush = 1 A.duck(r, 1) end end)
  return 16
end
function rare.transmit()
  local tape = O.begin_tape and O.begin_tape(16, "INPUT 16 TRANSMITS", "RARE", 30)
  local o = hands(16, tape and 1 or 0)
  o.ev(0, "radio", .2, 0, 0, 6, 0, .8, .3) o.smp(5, "say_hear", .3, 0, .94, 3000) o.smp(9, "say_room", .26, 0, .94, 3000) o.smp(10.2, "num_04", .26, 0, .94, 3000) o.smp(11, "num_zero", .26, 0, .94, 3000) o.smp(11.9, "num_04", .26, 0, .94, 3000) o.ev(13, "data", .16, 0, 0, 5, .3, .5, .1)
  S.room[16].glitch = S.t + 20
  S.anomaly("INPUT 16", 16)
  return 16, tape
end
local function do_rare(d)
  local r, tape = rare[d.id]()
  S.rare_next[d.id] = S.t + d.wait * 60
  S.counts.rare = S.counts.rare + 1
  S.rare_seen = S.rare_seen or {} S.rare_seen[d.id] = (S.rare_seen[d.id] or 0) + 1
  if d.id ~= "echo" then
    O.log{ room = r or 16, class = "RARE", label = d.label, conf = irnd(5, 99), flag = "R", tape = tape and tape.id }
    S.at(4, function() S.alert(r or 16, d.label, 4) end)
    S.room[r or 16].count = S.room[r or 16].count + 1
  end
end
function S.force_rare(id) for _, d in ipairs(E.rare) do if d.id == id then do_rare(d) end end end
local function rare_tick()             -- every 20 seconds
  local m = S.sess / 60
  if S.hour() == 4 and os.date("%M") == "04" and not S.hour_done then
    S.hour_done = true
    for r = 1, 15 do S.room[r].hush = .03 A.duck(r, .03) end
    S.quiet = S.t + 244
    S.alert(16, "04:04", 4) O.log{ room = 16, class = "RARE", label = "THE HOUR IS FOUR", conf = 4, flag = "R" }
    hands(16, 6).smp(0, "say_hour", .28, 0, .9, 2400)
    for i = 1, 10 do S.at(i * 22, function() S.emit(16, ({ "echo", "unknown", "murmur" })[irnd(1, 3)], { odd = false }) end) end
    S.at(244, function() for r = 1, 15 do S.room[r].hush = 1 A.duck(r, 1) end end)
    return
  elseif os.date("%M") ~= "04" then S.hour_done = false end
  if S.quiet and S.t < S.quiet then return end
  local p = 20 / 1300 * O.rarity() * (S.dark() and 1.4 or 1)
  if math.random() > p then return end
  local pool, tot = {}, 0
  for _, d in ipairs(E.rare) do if m >= d.min and S.t >= (S.rare_next[d.id] or 0) then tot = tot + d.w pool[#pool + 1] = d end end
  if tot == 0 then return end
  local x = math.random() * tot
  for _, d in ipairs(pool) do x = x - d.w if x <= 0 then do_rare(d) return end end
end

-- each room ----------------------------------------------------------------
local MOOD = { dormant = { 240, 1400 }, calm = { 90, 420 }, restless = { 40, 160 }, active = { 25, 80 } }
local RATE = { dormant = 1 / 1300, calm = 1 / 115, restless = 1 / 32, active = 1 / 9 }
local function pick_kind(b)
  local tot = 0
  for _, w in pairs(b.ev) do tot = tot + w end
  local x = math.random() * tot
  for _, k in ipairs(b.evk) do x = x - b.ev[k] if x <= 0 then return k end end
end
local function new_mood(R, b)
  local x = math.random() / max(.15, b.mood * O.activity())
  R.mood = x < .12 and "active" or x < .42 and "restless" or x < 1.0 and "calm" or "dormant"
  local d = MOOD[R.mood] R.moodt = S.t + rnd(d[1], d[2])
end
local function room_second(r)          -- once a second
  local R, b = S.room[r], B.rooms[r]
  if S.t > R.moodt then new_mood(R, b) end
  local seen = S.observed(r)
  local p = RATE[R.mood] * O.activity() * (seen and .6 or 1.1)
  if S.t < R.freeze or S.t < (S.quiet or 0) or R.hush < .5 or S.t < R.busy then p = 0 end
  if math.random() < p then S.emit(r, pick_kind(b)) end
  -- sensors
  R.temp = R.temp + ((b.temp + (r == 7 and S.world.boiler * 5 or 0) - R.cold * 6) - R.temp) * .02 + rnd(-.03, .03)
  R.hum = clamp(R.hum + (b.hum + S.world.rain * 8 - R.hum) * .02 + rnd(-.1, .1), 2, 99)
  if R.cold > 0 then R.cold = max(0, R.cold - .008) end
  if r == 15 and math.random() < .01 then R.temp = R.temp + rnd(-9, 9) end
  if math.random() < .0005 and r ~= 16 then S.motion(r, .8) if math.random() < .25 then S.anomaly("NO SOUND", r) end end   -- sensors are old, or they are right
  if math.random() < .0016 then R.flick = S.t + rnd(.5, 3) end
  if not seen and math.random() < .0008 then R.lamp = math.random() < b.lamp end
end

function S.listen(r)                   -- called when a microphone is opened in r
  local R = S.room[r]
  if math.random() < .5 and R.mood ~= "active" then R.freeze = S.t + rnd(3, 14) end
end

-- once per frame -----------------------------------------------------------
local sec, rsec, wsent = 0, 0, ""
local W = {}
function S.tick(dt)
  S.t = S.t + dt
  S.sess = S.sess + dt
  run_queue()
  for r = 1, 16 do
    local R = S.room[r]
    R.lev = R.lev * (1 - min(1, dt * 2.6))
    if S.t > R.sust then R.sus = R.sus * (1 - min(1, dt * 2)) end
    R.motion = max(0, R.motion - dt * .16)
    R.vib = max(0, R.vib - dt * .5)
    local base = (R.mood == "dormant" and .03 or .06) * (R.hush < .5 and .2 or 1)
    R.level = clamp(base + max(R.lev, R.sus * (.6 + .4 * math.random())) + math.random() * .03, 0, 1)
    -- light
    local want = (R.lamp and S.world.power or 0)
    if S.t < R.flick then want = want * (math.random() < .45 and rnd(0, .4) or 1) end
    R.lampv = R.lampv + (want - R.lampv) * min(1, dt * 22)
  end
  for _, w in ipairs(S.who) do
    if S.t >= w.next and not w.moving and S.t >= (S.quiet or 0) then if w.out then set_out(w) else act[w.id](w) end end
  end
  sec = sec + dt
  if sec >= 1 then
    sec = sec - 1
    for r = 1, 16 do room_second(r) end
    local L = S.room
    for r = 1, 16 do if S.observed(r) then L[r].heard = L[r].heard + 1 O.heard(r) end end
    for _, c in ipairs(S.cases) do if c.state == "open" and S.t - c.t > c.life then c.state = "cold" end end
    -- weather and machines
    local w = S.world
    w.boilert = w.boilert or S.t + rnd(60, 300)
    if S.t > w.boilert then w.bon = not w.bon w.boilert = S.t + (w.bon and rnd(240, 660) or rnd(300, 840)) if w.bon then hands(7, 0).smp(0, "relay", .5, 0, .7) hands(7, 0).smp(.4, "knock_low", .5, 0, .8) else hands(7, 0).smp(0, "creak_metal", .3, 0, .6) end end
    w.ventt = w.ventt or S.t + rnd(60, 300)
    if S.t > w.ventt then w.von = not w.von w.ventt = S.t + rnd(260, 900) end
    w.windt = clamp((w.windt or .4) + rnd(-.05, .05), .08, (w.storm and S.t < w.storm) and 1 or .85)
    if not (w.storm and S.t < w.storm) then
      if math.random() < .0012 then w.raint = math.random() < .55 and 0 or rnd(.2, .7) end
      w.storm = nil
    end
    w.boiler = w.boiler + ((w.bon and 1 or 0) - w.boiler) * .12
    w.vent = w.vent + ((w.von and 1 or .12) - w.vent) * .1
    w.wind = w.wind + (w.windt - w.wind) * .06
    w.rain = w.rain + ((w.raint or 0) - w.rain) * .03
    if math.random() < .004 then w.sag = S.t + rnd(.3, 2.5) end
    if math.random() < .0009 then local h = B.host() local n repeat n = irnd(1, 15) until n ~= h and not S.observed(n) B.move404(n) end
  end
  local w = S.world
  local pt = (w.dark and S.t < w.dark) and 0 or ((w.sag and S.t < w.sag) and rnd(.45, .9) or 1)
  if w.dark and S.t >= w.dark then w.dark = nil hands(8, 0).smp(0, "relay", .6, 0, .8) for r = 1, 15 do S.room[r].flick = S.t + rnd(.5, 3) end end
  w.power = w.power + (pt - w.power) * min(1, dt * 9)
  W[1], W[2], W[3], W[4], W[5] = w.power, w.vent, w.boiler, w.wind, w.rain
  A.world(W)
  rsec = rsec + dt
  if rsec >= 20 then rsec = rsec - 20 rare_tick() end
  local i = 1
  while i <= #S.trace do if S.t - S.trace[i].t > 4 then table.remove(S.trace, i) else i = i + 1 end end
end

-- investigation ------------------------------------------------------------
-- how clearly a case is heard from room r through a filter at f
function S.clarity(c, r, f)
  local loss = B.hear(r)
  local near = clamp(1 - loss[c.src] / 46, 0, 1)
  local d = math.abs(math.log(f / c.freq) / math.log(2))
  return near * near * math.exp(-d * d * 7), near, math.exp(-d * d * 7)
end
function S.close_case(c, verdict) c.state = "closed" c.verdict = verdict end

function S.init(building, events, audio, options)
  B, E, A, O = building, events, audio, options
  rnd, irnd = E.rnd, E.irnd
  for r = 1, 16 do
    local b = B.rooms[r]
    b.evk = {}
    for k in pairs(b.ev) do b.evk[#b.evk + 1] = k end
    table.sort(b.evk)
    S.room[r] = { lev = 0, sus = 0, sust = 0, motion = 0, vib = 0, level = 0, lamp = math.random() < b.lamp, lampv = 0, flick = 0, busy = 0, freeze = 0, hush = 1, cold = 0, glitch = 0,
      temp = b.temp, hum = b.hum, count = 0, heard = 0, mood = "calm", moodt = 0, alt = false, opened = 0 }
    new_mood(S.room[r], b)
  end
  S.who[1].next = rnd(180, 700) S.who[2].next = rnd(40, 220) S.who[3].next = rnd(60, 400) S.who[4].next = rnd(300, 1200) S.who[5].next = rnd(500, 1800)
  for _, e in ipairs(B.doors) do if math.random() < .25 then e.open = rnd(.15, .9) end end
  S.world.bon = math.random() < .5 S.world.von = math.random() < .5
  B.move404(irnd(1, 15))
end
return S
