-- audio.lua: microphones, beds, recorders. decides what has to be heard, and asks the engine only for that
local A = {}
local B, S, O
local floor, max, min = math.floor, math.max, math.min

A.mics = { {}, {}, {}, {} }            -- monitor channels
A.decks = { {}, {} }                   -- recorders
A.gain = {}                            -- how loud each room is, at best, in any open microphone
A.spec, A.lev, A.dlev = {}, {}, { 0, 0 }
for i = 1, 15 do A.spec[i] = 0 end
for i = 1, 5 do A.lev[i] = 0 end
A.pos = 0
A.walls = 1
A.maxbeds = 8
A.cap = 16                             -- lowered by itself when the processor is short of breath
A.tone = { 60, 9000, .002, 1 }         -- microphone: low cut, high cut, hiss, automatic gain
A.leveltrim = 1

local names, lastvar, nextid = {}, {}, 1
function A.load(dir, files)
  for _, f in ipairs(files) do
    local base = f:match("^(.-)_?%d*%.wav$") or f
    if f:match("^num_") or f:match("^say_") then base = f:gsub("%.wav$", "") end
    names[base] = names[base] or {}
    table.insert(names[base], nextid)
    engine.sample(nextid, dir .. f)
    nextid = nextid + 1
  end
end
A.names = names

-- microphones --------------------------------------------------------------
local function acoustics(r)
  local a, t = B.rooms[r].ac, {}
  for i = 1, 11 do t[i] = string.format("%.3f", a[i]) end
  for i = 1, 4 do t[11 + i] = string.format("%.4f", A.tone[i]) end
  return table.concat(t, " ")
end
local function path(m, r)              -- what microphone m, in room r, hears of every room
  local loss, fc = B.hear(r)
  m.g = m.g or {}
  local gl, gr, fs = {}, {}, {}
  for i = 1, 16 do
    local g = i == r and 1 or 10 ^ (-loss[i] * A.walls / 20)
    if g < .0012 then g = 0 end
    m.g[i] = g
    if i == r then gl[i] = "0" gr[i] = "0"
    else
      local p = (B.pan_from(r, i) + 1) * math.pi / 4
      gl[i] = string.format("%.4f", g * math.cos(p) * 1.3) gr[i] = string.format("%.4f", g * math.sin(p) * 1.3)
    end
    fs[i] = string.format("%d", floor(max(60, min(12000, fc[i]))))
  end
  return table.concat(gl, " ") .. " " .. table.concat(gr, " ") .. " " .. table.concat(fs, " ")
end
local function regain()
  for i = 1, 16 do
    local g = 0
    for _, m in ipairs(A.mics) do if m.room and m.lev > 0 then g = max(g, m.g[i] * min(1, m.lev * 1.3)) end end
    for _, d in ipairs(A.decks) do if d.room then g = max(g, d.g[i]) end end
    A.gain[i] = g
  end
end
function A.direct(r) for _, m in ipairs(A.mics) do if m.room == r and m.lev > 0 then return true end end return false end

local beds = {}
function A.beds()
  local l = {}
  for i = 1, 16 do local w = A.gain[i] * B.rooms[i].bed if w > .005 then l[#l + 1] = { i, w } end end
  table.sort(l, function(a, b) return a[2] > b[2] end)
  local want = {}
  local cap = min(A.maxbeds, A.cap)
  for k = 1, min(#l, cap) do want[l[k][1]] = B.rooms[l[k][1]].bed end
  for i = 1, 16 do
    if want[i] and not beds[i] then engine.bed(i, want[i]) beds[i] = true
    elseif not want[i] and beds[i] then engine.bed(i, 0) beds[i] = nil end
  end
  A.nbeds = min(#l, cap)
end
function A.set_mic(slot, room, lev, bal)
  local m = A.mics[slot]
  if not room then
    if m.room then engine.mic(slot, 0, 0, 0, "0", "0") end
    m.room = nil m.lev = 0
  elseif m.room ~= room then
    local fresh = not A.direct(room)
    m.room, m.lev, m.bal = room, lev, bal
    local mat = path(m, room)
    engine.mic(slot, room, lev * A.leveltrim, bal, acoustics(room), mat)
    if m.aim then engine.mic_lev(slot, lev * A.leveltrim, bal, m.aim) end
    if fresh then S.listen(room) end
  elseif m.lev ~= lev or m.bal ~= bal then
    m.lev, m.bal = lev, bal
    engine.mic_lev(slot, lev * A.leveltrim, bal, m.aim or 0)
  end
  regain() A.beds()
end
A.turn = 1
function A.single(room)                -- one room: two channels take turns, so that one can fade while the other opens
  if A.mics[A.turn].room == room then A.set_mic(A.turn, room, 1, 0)
  else
    local o = A.turn
    A.turn = 3 - A.turn
    A.set_mic(A.turn, room, 1, 0)
    A.set_mic(o, nil)
  end
  A.set_mic(3, nil) A.set_mic(4, nil)
  local other = 3 - A.turn
  if A.mics[other].room then A.set_mic(other, nil) end
end
function A.quad(rooms, levs)
  local BAL = { -.55, .55, -.35, .35 }
  for i = 1, 4 do A.set_mic(i, rooms[i], (levs[i] or 1) * .72, BAL[i]) end
end
function A.aim(x) local m = A.mics[A.turn] if m.room and m.aim ~= x then m.aim = x engine.mic_lev(A.turn, m.lev * A.leveltrim, m.bal or 0, x) end end
function A.set_level(k) A.leveltrim = k for i, m in ipairs(A.mics) do if m.room then engine.mic_lev(i, m.lev * k, m.bal or 0, m.aim or 0) end end end
function A.retone() engine.mic_tone(A.tone[1], A.tone[2], A.tone[3], A.tone[4]) end

-- sound --------------------------------------------------------------------
function A.smp(r, name, amp, pan, rate, lpf)
  if (A.gain[r] or 0) < .0015 then return end
  local l = names[name]
  if not l then return end
  local k = math.random(1, #l)
  if #l > 1 and k == lastvar[name] then k = k % #l + 1 end
  lastvar[name] = k
  engine.smp(l[k], r, amp, max(-1, min(1, pan)), rate, lpf)
end
function A.ev(kind, r, amp, pan, pan2, dur, atk, a, b)
  if (A.gain[r] or 0) < .0015 then return end
  engine.ev(kind, r, amp, pan, pan2, dur, atk, a, b)
end
function A.echo(file, r, amp, rate, dur, start)
  if (A.gain[r] or 0) < .0015 then return end
  engine.echo(file, r, amp, rate, dur, start)
end
function A.duck(r, k) engine.duck(r, k) end
local wl, wn = { 9, 9, 9, 9, 9 }, 0
function A.world(w)
  local d = 0
  for i = 1, 5 do d = max(d, math.abs(w[i] - wl[i])) end
  wn = wn + 1
  if d > .15 or (d > .008 and wn > 6) then
    for i = 1, 5 do wl[i] = w[i] end
    wn = 0
    engine.world(w[1], w[2], w[3], w[4], w[5])
  end
end

-- recorders ----------------------------------------------------------------
function A.free_deck(limit) for i = 1, limit or 2 do local d = A.decks[i] if not d.room and S.t > (d.ready or 0) then return i end end end
function A.rec(i, room)
  local d = A.decks[i]
  local mat = path(d, room)
  d.room = room
  regain() A.beds()
  engine.rec(i, room, 60, acoustics(room), mat)
end
function A.rec_stop(i, dur, file)
  local d = A.decks[i]
  d.room = nil d.ready = S.t + 2.5
  engine.rec_save(i, dur, file)
  regain() A.beds()
end

-- doors move, room 404 moves: the paths change
local ver, vt = 0, 0
function A.tick(dt)
  vt = vt + dt
  if vt > .3 and ver ~= B.version then
    vt = 0 ver = B.version
    for i, m in ipairs(A.mics) do if m.room then engine.matrix(i, path(m, m.room)) end end
    for _, d in ipairs(A.decks) do if d.room then path(d, d.room) end end
    regain() A.beds()
  end
end
function A.repath() ver = -1 end
function A.breathe(cpu)
  if cpu > 78 and A.cap > 3 then A.cap = max(3, min(A.cap, A.nbeds or 8) - 1) A.beds()
  elseif cpu < 58 and A.cap < 16 then A.cap = A.cap + 1 A.beds() end
end

-- numbers come back five at a time
local function unpack5(v, t, k) v = floor(v + .5) for i = 1, 5 do t[k + i] = v % 16 v = v // 16 end end
function A.polls()
  local function p(name, f) local ok, x = pcall(poll.set, name, f) if ok and x then x.time = 1 / 15 x:start() A.plist[#A.plist + 1] = x end end
  A.plist = {}
  p("r4_spec1", function(v) unpack5(v, A.spec, 0) end)
  p("r4_spec2", function(v) unpack5(v, A.spec, 5) end)
  p("r4_spec3", function(v) unpack5(v, A.spec, 10) end)
  p("r4_lev", function(v) unpack5(v, A.lev, 0) end)
  p("r4_deck", function(v) v = floor(v + .5) A.dlev[1] = v % 16 A.dlev[2] = v // 16 % 16 end)
  p("r4_pos", function(v) A.pos = v end)
end
function A.stop_polls() for _, x in ipairs(A.plist or {}) do pcall(function() x:stop() end) end end
function A.init(building, sim, opt) B, S, O = building, sim, opt for i = 1, 16 do A.gain[i] = 0 end for i = 1, 4 do A.mics[i].lev = 0 end end
return A
