-- ROOM 404
-- v1.0.0 un luogo moderatamente sicuro
--
-- acoustic surveillance of an
-- abandoned building. sixteen
-- inputs, fifteen rooms.
-- the system is still on.
--
-- E1 screen
-- E2 E3 K2 K3 see the operator
--    card: hold K1
-- K1+E1 level
-- K1+E2 hold / tour / follow
-- K1+K2 bookmark the moment
-- K1+K3 go to the last alert

engine.name = "Room404"

local G = include("lib/gfx")
local B = include("lib/building")
local E = include("lib/events")
local D = include("lib/dossier")
local S = include("lib/sim")
local A = include("lib/audio")
local T = include("lib/store")
local U = include("lib/ui")
local X = { G = G, B = B, E = E, D = D, S = S, A = A, T = T, U = U, pages = {} }
for i, n in ipairs{ "map", "monitor", "multi", "log", "night", "invest", "tape", "system" } do X.pages[i] = include("lib/pages/" .. n) end

local ready, ticker, manual = false, nil, nil
local boot_t, booting = 0, true
local idle, awake_t, tour_t = 0, 0, 0
local frame, cost, skip = 0, .02, 2
local clamp = function(x, a, b) return math.min(math.max(x, a), b) end
local code = function() return norns.state.path end

-- what the other parts ask of this one -------------------------------------
local O = {}
function O.activity() return params:get("r4_activity") end
function O.rarity() return params:get("r4_rarity") end
function O.log(e) T.add(e) end
function O.want_tape(r, k, odd, rare) return T.want_tape(r, k, odd, rare) end
function O.begin_tape(r, label, kind, dur) return T.begin(r, label, kind, dur) end
function O.extend_tape(tp, d) T.extend(tp, d) end
function O.random_tape() return T.random() end
function O.heard(r)                    -- a room has been listened to for one more second
  local R = S.room[r]
  S.total = (S.total or 0) + 1
  if R.opened < 5 and R.heard >= D.minutes[R.opened + 1] * 60 then
    R.opened = R.opened + 1
    S.alert(r, "FILE " .. R.opened .. "/5 OPENED", 2)
  end
end
function O.on_alert(a) if a.level >= 2 and a.level <= 3 then U.last_alert = a end if a.level >= 4 then U.last_alert = a end end
X.O = O
function X.dark() return S.dark() end
function X.manual() return manual and manual.deck and manual or nil end
function X.record()                    -- the operator's own recordings
  if X.manual() then T.finish(manual) manual = nil U.say("TAPE STOPPED") return end
  local tp = T.begin(U.room, "OPERATOR", "MANUAL", 58)
  if tp then manual = tp engine.click(1) else U.say("NO FREE DECK") end
end

-- parameters ---------------------------------------------------------------
local TONES = { { 160, 4200, .006, 1 }, { 60, 9000, .002, 1 }, { 25, 12000, .0006, .6 } }
local function add_params()
  params:add_separator("r4_sep", "ROOM 404")
  params:add_control("r4_activity", "activity", controlspec.new(.1, 3, "exp", 0, 1, "x"))
  params:add_control("r4_rarity", "rare events", controlspec.new(0, 4, "lin", .1, 1, "x"))
  params:add_control("r4_level", "level", controlspec.new(0, 1.5, "lin", .01, 1, ""))
  params:set_action("r4_level", function(v) engine.level(v) end)
  params:add_option("r4_mic", "microphones", { "worn", "standard", "studio" }, 2)
  params:set_action("r4_mic", function(v) A.tone = TONES[v] A.retone() end)
  params:add_control("r4_walls", "walls", controlspec.new(.3, 1.6, "lin", .05, .85, "x"))
  params:set_action("r4_walls", function(v) A.walls = v A.repath() end)
  params:add_number("r4_beds", "rooms sounding at once", 3, 16, 8)
  params:set_action("r4_beds", function(v) A.maxbeds = v A.repath() end)
  params:add_separator("r4_sep2", "recorders")
  params:add_option("r4_auto", "automatic recording", { "off", "anomalies", "everything" }, 2)
  params:set_action("r4_auto", function(v) T.auto = v end)
  params:add_number("r4_tapes", "tapes kept", 8, 200, 48)
  params:set_action("r4_tapes", function(v) T.max_tapes = v end)
  params:add_option("r4_decks", "decks", { "1", "2" }, 2)
  params:set_action("r4_decks", function(v) T.decks = v end)
  params:add_separator("r4_sep3", "watch")
  params:add_number("r4_tour", "tour dwell (s)", 5, 300, 30)
  params:add_option("r4_auto_night", "arm night mode when idle", { "never", "after 10 min", "after 30 min" }, 1)
  params:add_control("r4_line", "line in heard from 404", controlspec.new(0, 1, "lin", .01, 0, ""))
  params:set_action("r4_line", function(v) engine.line(v) end)
  params:add_option("r4_rev", "norns reverb", { "leave", "off" }, 2)
  params:add_option("r4_awake", "keep screen awake", { "no", "yes" }, 2)
  params:add_option("r4_fps", "picture", { "economy", "automatic" }, 2)
  params:add_option("r4_skipboot", "power on sequence", { "full", "skip" }, 1)
end

-- time ---------------------------------------------------------------------
local lastt = 0
local function switcher(dt)            -- hold, tour, follow
  if U.switch == 1 or U.page == 3 or U.page == 5 or U.page == 6 or U.page == 7 or X.manual() then return end
  tour_t = tour_t + dt
  if U.switch == 2 then
    if tour_t > params:get("r4_tour") then tour_t = 0 U.connect(U.room % 16 + 1) end
  elseif tour_t > 5 then
    local a = S.alerts[1]
    local best, bv = nil, .62
    for r = 1, 16 do local R = S.room[r] local v = R.level * .8 + R.motion * .9 if r ~= U.room and v > bv then best, bv = r, v end end
    if a and a.level >= 3 and S.t - a.t < 1 and a.room ~= U.room then best = a.room end
    if best then tour_t = 0 U.connect(best) end
  end
end
local function tick()
  local now = util.time()
  local dt = clamp(now - lastt, .012, .066)
  lastt = now
  if not ready then return end
  local ok, menu = pcall(function() return norns.menu.status() end)
  menu = ok and menu
  if menu and U.shift then U.shift = false end
  S.tick(dt)
  A.tick(dt)
  T.tick(dt)
  T.autosave(dt)
  switcher(dt)
  X.pages[5].tick(dt)
  X.pages[8].tick(dt)
  if manual and not manual.deck then manual = nil end
  frame = frame + 1
  if frame % 2 == 0 then X.pages[2].tick(dt) end
  idle = idle + dt
  local an = params:get("r4_auto_night")
  if an > 1 and not S.night and idle > (an == 2 and 600 or 1800) then X.pages[5].arm(true) U.goto_page(5) end
  if booting then
    boot_t = boot_t + dt
    if boot_t > U.BOOT then booting = false U.title = S.t end
  end
  if frame % skip == 0 and not menu then
    local t0 = util.time()
    X.dt = dt * skip
    redraw()
    cost = cost + ((util.time() - t0) - cost) * .06
    -- draw as often as this machine comfortably can
    if params:get("r4_fps") == 1 then skip = 4
    elseif skip == 2 and cost > .032 then skip = 3
    elseif skip == 3 and cost > .052 then skip = 4
    elseif skip == 4 and cost < .040 then skip = 3
    elseif skip == 3 and cost < .022 then skip = 2 end
  end
  awake_t = awake_t + dt
  if awake_t > 30 then awake_t = 0 if params:get("r4_awake") == 2 and screen.ping then screen.ping() end end
end

function redraw()
  if not ready then return end
  if booting then U.draw_boot(boot_t)
  else
    X.pages[U.page].draw(X.dt or .066)
    U.alert_band()
    if U.shift then U.keycard() end
    U.osd()
    if U.flip and S.t - U.flip < .12 then G.static(0, 0, 128, 64, 0, 9, 14) end
  end
  G.flush()
end

-- hands --------------------------------------------------------------------
local acc = { 0, 0, 0 }
function enc(n, d)
  if not ready then return end
  idle = 0
  if booting then boot_t = U.BOOT return end
  if U.shift then
    U.shift_used = true
    if n == 1 then params:delta("r4_level", d) U.say("LEVEL " .. math.floor(params:get("r4_level") * 100 + .5))
    elseif n == 2 then acc[2] = acc[2] + d if math.abs(acc[2]) >= 3 then U.switch = clamp(U.switch + (d > 0 and 1 or -1), 1, 3) acc[2] = 0 T.set.switch = U.switch tour_t = 0 end end
    return
  end
  if n == 1 then
    acc[1] = acc[1] + d
    if math.abs(acc[1]) >= 2 then U.goto_page(U.page + (d > 0 and 1 or -1)) acc[1] = 0 end
    return
  end
  -- lists move in steps, dials turn freely
  local dial = (U.page == 2 and n == 3) or (U.page == 6 and n == 3) or (U.page == 5)
  if dial then X.pages[U.page].enc(n, d)
  else
    acc[n] = acc[n] + d
    if math.abs(acc[n]) >= 2 then local s = acc[n] > 0 and 1 or -1 acc[n] = 0 X.pages[U.page].enc(n, s) T.set.room = U.room end
  end
end
function key(n, z)
  if not ready then return end
  idle = 0
  if n == 1 then U.shift = z == 1 return end
  if booting then if z == 1 then boot_t = U.BOOT U.swallow = n end return end
  if U.swallow == n then if z == 0 then U.swallow = nil return end end
  if U.shift then
    if z == 1 then
      U.swallow = n
      if n == 2 then T.add{ room = U.room, class = "OPERATOR", label = "BOOKMARK", conf = 100, flag = "" } U.say("BOOKMARK")
      else
        local a = U.last_alert or S.alerts[1]
        if a then U.shift = false if U.page ~= 2 then U.goto_page(2) end U.connect(a.room) else U.say("NO ALERTS") end
      end
    end
    return
  end
  if U.page == 5 and n == 3 and z == 1 then X.pages[5].key(n, z) return end
  X.pages[U.page].key(n, z)
end

function init()
  math.randomseed(os.time())
  local p = code()
  if p:sub(-1) ~= "/" then p = p .. "/" end
  local data = norns.state.data
  if data:sub(-1) ~= "/" then data = data .. "/" end
  G.init(p .. "data/images/")
  E.rnd, E.irnd = E.rnd, E.irnd
  A.init(B, S, O)
  add_params()
  S.init(B, E, A, O)
  T.init(B, S, A, data, _path.audio .. "room404/")
  T.load()
  U.init(X)
  for i = 1, 8 do X.pages[i].init(X) end
  if T.set.room then U.room = clamp(T.set.room, 1, 16) end
  if T.set.quad and #T.set.quad == 4 then U.quad = T.set.quad end
  if T.set.switch then U.switch = clamp(T.set.switch, 1, 3) end
  if T.set.page then U.page = clamp(T.set.page, 1, 8) end
  if U.page >= 5 then U.page = 2 end
  -- sounds
  local ok, files = pcall(util.scandir, p .. "data/sounds/")
  local l = {}
  if ok and files then for _, f in ipairs(files) do if f:match("%.wav$") and f:sub(1, 1) ~= "." then l[#l + 1] = f end end end
  table.sort(l)
  A.load(p .. "data/sounds/", l)
  pcall(function() params:read(data .. "room404.pset") end)
  params:bang()
  if params:get("r4_rev") == 2 then pcall(function() audio.rev_off() end) end
  A.polls()
  pcall(function() local q = poll.set("cpu_avg", function(v) X.pages[8].cpu = v if ready then A.breathe(v) end end) q.time = 2 q:start() X.cpupoll = q end)
  if params:get("r4_skipboot") == 2 then booting = false end
  U.route()
  lastt = util.time()
  ready = true
  ticker = metro.init(tick, 1 / 30, -1)
  ticker:start()
end

function cleanup()
  ready = false
  if ticker then ticker:stop() end
  pcall(A.stop_polls)
  if X.cpupoll then pcall(function() X.cpupoll:stop() end) end
  pcall(T.stop)
  pcall(function() params:write(norns.state.data .. "room404.pset") end)
  if params:get("r4_rev") == 2 and params:get("reverb") == 2 then pcall(function() audio.rev_on() end) end
end
