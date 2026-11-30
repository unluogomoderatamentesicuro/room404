-- store.lua: the log, the tapes, and everything the system must still know tomorrow
local T = {}
local S, A, B
T.log, T.tapes = {}, {}
T.max_tapes = 48
T.auto = 2                             -- 1 off, 2 anomalies and rare, 3 everything notable
T.decks = 2
local dir, tdir, logfile
local HEX = "0123456789ABCDEF"
local dirty, appended = false, 0

local function exists(p) local f = io.open(p, "r") if f then f:close() return true end return false end

-- the log: one line each, appended as it happens ---------------------------
local FIELDS = { "n", "date", "clock", "room", "class", "label", "conf", "flag", "tape" }
local function line(e)
  local t = {}
  for i, k in ipairs(FIELDS) do t[i] = tostring(e[k] or "") end
  return table.concat(t, "\t")
end
local function parse(l)
  local t, i = {}, 1
  for v in (l .. "\t"):gmatch("(.-)\t") do local k = FIELDS[i] if k then t[k] = v end i = i + 1 end
  t.n = math.tointeger(tonumber(t.n)) t.room = math.tointeger(tonumber(t.room)) t.conf = math.tointeger(tonumber(t.conf)) or 0 t.tape = math.tointeger(tonumber(t.tape))
  if not t.n or not t.room or not t.label or t.room < 1 or t.room > 16 then return nil end
  t.flag = t.flag or "" t.class = t.class or "" t.clock = t.clock or "" t.date = t.date or ""
  return t
end
T.seq = 0
T.hist = {}                            -- events per room per quarter of an hour, for the strip chart
function T.slot() return math.floor(os.time() / 900) end
function T.add(e)
  T.seq = T.seq + 1
  e.n = T.seq e.date = S.date() e.clock = S.clock() e.slot = T.slot() e.t = S.t
  table.insert(T.log, 1, e)
  T.log[401] = nil
  local h = T.hist[e.slot] if not h then h = {} T.hist[e.slot] = h T.hist[e.slot - 97] = nil end
  h[e.room] = (h[e.room] or 0) + ((e.flag == "A" or e.flag == "R") and 3 or 1)
  local f = io.open(logfile, "a")
  if f then f:write(line(e), "\t", e.slot, "\n") f:close() appended = appended + 1 end
  T.fresh = S.t
end
local function load_log()
  local f = io.open(logfile, "r")
  if not f then return end
  local all = {}
  for l in f:lines() do
    local e = parse(l)
    if e then e.slot = math.tointeger(tonumber(l:match("\t(%d+)$"))) e.old = true all[#all + 1] = e T.seq = math.max(T.seq, e.n) end
  end
  f:close()
  for i = #all, math.max(1, #all - 399), -1 do
    T.log[#T.log + 1] = all[i]
    local e = all[i]
    if e.slot then T.hist[e.slot] = T.hist[e.slot] or {} T.hist[e.slot][e.room] = (T.hist[e.slot][e.room] or 0) + ((e.flag == "A" or e.flag == "R") and 3 or 1) end
  end
  if #all > 2000 then
    local w = io.open(logfile, "w")
    if w then for i = #all - 999, #all do w:write(line(all[i]), "\t", all[i].slot or 0, "\n") end w:close() end
  end
end

-- tapes --------------------------------------------------------------------
T.tseq = 0
function T.want_tape(r, k, odd, rare)
  if T.auto == 1 then return false end
  if rare then return true end
  if not A.free_deck(T.decks) then return false end
  if odd then return math.random() < .8 end
  if T.auto == 3 then return math.random() < .5 end
  return k[2] == "VOICE" and math.random() < .4
end
function T.begin(r, label, kind, dur)
  if T.auto == 1 and kind ~= "MANUAL" then return nil end
  local i = A.free_deck(kind == "MANUAL" and 2 or T.decks)
  if not i then return nil end
  T.tseq = T.tseq + 1
  local file = string.format("R4_%04d_%02d.wav", T.tseq, r)
  local tp = { id = T.tseq, file = file, path = tdir .. file, room = r, label = label, kind = kind, date = S.date(), clock = S.clock(), dur = dur or 12, keep = false, env = "", deck = i, t0 = S.t }
  A.decks[i].tape = tp
  A.rec(i, r)
  return tp
end
function T.extend(tp, dur) tp.dur = math.max(tp.dur, math.min(58, dur)) end
function T.finish(tp)
  local i = tp.deck
  local d = math.max(1, math.min(59, S.t - tp.t0))
  A.rec_stop(i, d, tp.path)
  A.decks[i].tape = nil
  tp.dur = math.floor(d * 10) / 10 tp.deck = nil tp.t0 = nil tp.ready = S.t + 2
  tp.env = table.concat(tp.e or {}) tp.e = nil
  table.insert(T.tapes, 1, tp)
  -- the oldest tape nobody kept is recorded over
  while #T.tapes > T.max_tapes do
    local k
    for j = #T.tapes, 1, -1 do if not T.tapes[j].keep and not T.tapes[j].playing then k = j break end end
    if not k then break end
    T.erase(k)
  end
  dirty = true
  T.save()
end
function T.erase(k)
  local tp = table.remove(T.tapes, k)
  if tp then pcall(os.remove, tp.path) for _, e in ipairs(T.log) do if e.tape == tp.id then e.tape = nil end end end
  dirty = true
end
function T.by_id(id) for k, tp in ipairs(T.tapes) do if tp.id == id then return tp, k end end end
function T.random()
  local l = {}
  for _, tp in ipairs(T.tapes) do if (tp.ready or 0) < S.t then l[#l + 1] = tp end end
  return #l > 0 and l[math.random(1, #l)] or nil
end
local et = 0
function T.tick(dt)
  et = et + dt
  if et > .1 then
    et = 0
    for i, d in ipairs(A.decks) do
      local tp = d.tape
      if tp then
        tp.e = tp.e or {}
        local v = math.floor(math.max(0, math.min(15, A.dlev[i] or 0)))
        tp.e[#tp.e + 1] = HEX:sub(v + 1, v + 1)
        if S.t - tp.t0 >= tp.dur then T.finish(tp) end
      end
    end
  end
end

-- what must survive --------------------------------------------------------
function T.save()
  local s = { version = 1, first = S.first, total = S.total, seq = T.seq, tseq = T.tseq, set = T.set, host = B.host(), findings = S.findings, counts = S.counts, seen = S.rare_seen, reports = T.reports, rooms = {}, tapes = {}, doors = {} }
  for r = 1, 16 do local R = S.room[r] s.rooms[r] = { heard = R.heard, opened = R.opened, alt = R.alt and 1 or 0, count = R.count, lamp = R.lamp and 1 or 0 } end
  for k, tp in ipairs(T.tapes) do s.tapes[k] = { id = tp.id, file = tp.file, room = tp.room, label = tp.label, kind = tp.kind, date = tp.date, clock = tp.clock, dur = tp.dur, keep = tp.keep and 1 or 0, env = tp.env } end
  for k, e in ipairs(B.doors) do s.doors[k] = e.open end
  local ok = pcall(tab.save, s, dir .. "state.data")
  dirty = not ok
end
T.set, T.reports = {}, {}
function T.load()
  local ok, s = pcall(tab.load, dir .. "state.data")
  if ok and type(s) == "table" and s.rooms then
    S.first = s.first or os.time() S.total = s.total or 0 T.seq = s.seq or 0 T.tseq = s.tseq or 0 T.set = s.set or {} S.findings = s.findings or 0 S.rare_seen = s.seen or {} T.reports = s.reports or {}
    if s.counts then for k, v in pairs(s.counts) do S.counts[k] = v end end
    for r = 1, 16 do local q, R = s.rooms[r], S.room[r] if q then R.heard = q.heard or 0 R.opened = q.opened or 0 R.alt = q.alt == 1 R.count = q.count or 0 if q.lamp then R.lamp = q.lamp == 1 end end end
    for k, e in ipairs(B.doors) do if s.doors and s.doors[k] then B.set_door(e, s.doors[k]) end end
    if s.host and s.host >= 1 and s.host <= 15 then B.move404(s.host) end
    for _, tp in ipairs(s.tapes or {}) do tp.path = tdir .. tp.file tp.keep = tp.keep == 1 if exists(tp.path) then T.tapes[#T.tapes + 1] = tp end end
  else S.first = os.time() S.total = 0 S.findings = 0 S.rare_seen = {} end
  load_log()
end
local st = 0
function T.autosave(dt) st = st + dt if st > 120 then st = 0 T.save() end end
function T.init(building, sim, audio, data, tapes)
  B, S, A = building, sim, audio
  dir, tdir = data, tapes
  logfile = dir .. "log.txt"
  util.make_dir(dir) util.make_dir(tdir)
end
function T.stop() for _, d in ipairs(A.decks) do if d.tape then T.finish(d.tape) end end T.save() end
return T
