-- events.lua: everything that can be heard happening.
-- each event receives o: the room it happens in, and hands to make sound with.
--   o.smp(t, name, amp, pan, rate, lpf)          an object, t seconds from now
--   o.ev(t, kind, amp, pan, pan2, dur, a, b, atk)  something continuous
-- and returns how long it lasts.
local E = {}
local function rnd(a, b) return a + math.random() * (b - a) end
local function irnd(a, b) return math.random(a, b) end
local function pan() return rnd(-.8, .8) end
E.rnd, E.irnd = rnd, irnd

-- quiet: not worth a line in the log.  odd: the analyser may call it an anomaly (probability)
E.kinds = {
  hum = { "HUM", "ELECTRICAL", quiet = true, f = function(o) local d = rnd(5, 14) o.ev(0, "hum", rnd(.2, .5), pan(), pan(), d, rnd(.1, .6), 0, .4) return d end },
  neon = { "FAULTY NEON", "ELECTRICAL", f = function(o) local d = rnd(3, 11) o.flicker(0, d) o.ev(0, "neon", rnd(.25, .55), rnd(-.4, .4), rnd(-.4, .4), d, rnd(.2, .9), rnd(.2, .8), .02) if o.chance(.3) then o.smp(d, "relay", .3, 0, 1.2) end return d end },
  vent = { "VENTILATION", "AIR", quiet = true, f = function(o) local d = rnd(6, 16) o.ev(0, "vent", rnd(.3, .6), pan(), pan(), d, rnd(.1, .7), rnd(0, .7), .4) return d end },
  fan = { "FAN", "AIR", quiet = true, f = function(o) local d = rnd(6, 15) o.ev(0, "fan", rnd(.2, .45), pan(), pan(), d, rnd(0, .5), rnd(0, 1), .3) return d end },
  gust = { "DRAUGHT", "AIR", quiet = true, f = function(o) local d = rnd(5, 13) o.ev(0, "gust", rnd(.3, .6), -.6, .6, d, rnd(0, .8), 0, .45) if o.chance(.35) then o.smp(d * .5, "creak_wood", rnd(.1, .25), pan(), rnd(.7, 1)) end return d end },
  steam = { "STEAM", "PIPES", quiet = true, f = function(o) local d = rnd(1.5, 7) o.ev(0, "steam", rnd(.15, .4), pan(), pan(), d, rnd(.2, .9), 0, .2) return d end },
  pipe = { "PIPE KNOCKING", "PIPES", f = function(o) local n, t, p, r = irnd(1, 6), 0, pan(), rnd(.7, 1.15) for _ = 1, n do o.smp(t, "knock_pipe", rnd(.15, .5), p, r * rnd(.98, 1.02)) t = t + rnd(.2, 1.6) end return t + 1 end },
  hammer = { "WATER HAMMER", "PIPES", f = function(o) o.smp(0, "pipe_hammer", rnd(.35, .6), pan(), rnd(.7, 1.1)) return 2.4 end },
  water = { "WATER IN PIPE", "PIPES", quiet = true, f = function(o) local p, r = pan(), rnd(.7, 1.1) o.smp(0, "pipe_water", rnd(.2, .45), p, r) if o.chance(.5) then o.smp(2.2 / r, "pipe_water", rnd(.15, .35), p, r * .97) end return 5.5 end },
  drip = { "DRIPPING", "WATER", quiet = true, f = function(o) local n, t, p, g = irnd(4, 14), 0, pan(), rnd(.5, 2.2) for _ = 1, n do o.smp(t, "drip", rnd(.1, .3), p + rnd(-.1, .1), rnd(.85, 1.1)) t = t + g * rnd(.75, 1.25) end return t end },
  relay = { "RELAY", "ELECTRICAL", quiet = true, f = function(o) local n, t, p = irnd(1, 4), 0, pan() for _ = 1, n do o.smp(t, "relay", rnd(.25, .5), p, rnd(.8, 1.1)) t = t + rnd(.06, 1.8) end return t end },
  motor = { "MOTOR", "MACHINE", f = function(o) local d = rnd(5, 16) local p = pan() o.smp(0, "relay", .4, p, .9) o.ev(.1, "motor", rnd(.25, .5), p, p, d, rnd(0, .8), 0, .25) o.smp(d, "relay", .3, p, .85) return d end },
  metal = { "METAL OBJECT", "IMPACT", f = function(o) o.smp(0, "metal_drop", rnd(.25, .5), pan(), rnd(.7, 1.1)) return 1.8 end },
  glass = { "GLASS", "IMPACT", f = function(o) local n, t, p = irnd(1, 3), 0, pan() for _ = 1, n do o.smp(t, "glass", rnd(.2, .45), p + rnd(-.1, .1), rnd(.8, 1.15)) t = t + rnd(.2, 2) end return t + 1 end },
  paper = { "PAPER", "MOVEMENT", quiet = true, f = function(o) local n, t, p = irnd(1, 4), 0, pan() for _ = 1, n do o.smp(t, "paper", rnd(.2, .45), p, rnd(.85, 1.1)) t = t + rnd(.5, 2.6) end return t end },
  chair = { "CHAIR", "MOVEMENT", alt = .3, f = function(o) local p = pan() o.smp(0, "chair", rnd(.25, .5), p, rnd(.85, 1.1)) if o.chance(.3) then o.smp(rnd(2, 6), "chair", .25, p, .9) end return 3 end },
  drag = { "OBJECT DRAGGED", "MOVEMENT", alt = .6, f = function(o) local n, t, p = irnd(1, 3), 0, pan() for _ = 1, n do o.smp(t, "drag", rnd(.25, .5), p, rnd(.75, 1)) t = t + rnd(1.8, 5) p = p * .8 + rnd(-.2, .2) end return t end },
  trolley = { "WHEELS", "MOVEMENT", alt = .5, f = function(o) local n, p, d = irnd(2, 4), rnd(-.9, .9), rnd(-.5, .5) for i = 0, n - 1 do o.smp(i * 2.3, "trolley", rnd(.2, .4), math.max(-1, math.min(1, p + d * i)), rnd(.95, 1.02)) end return n * 2.3 end },
  curtain = { "CURTAIN RAIL", "MOVEMENT", alt = .4, f = function(o) o.smp(0, "curtain", rnd(.25, .4), pan(), rnd(.85, 1.1)) return 1.6 end },
  keys = { "KEYS", "MOVEMENT", odd = .15, f = function(o) local p = pan() o.smp(0, "keys", rnd(.2, .4), p, rnd(.9, 1.05)) if o.chance(.5) then o.smp(rnd(1, 2), "keys", .2, p, .95) end return 2.4 end },
  scrabble = { "SMALL MOVEMENT", "MOVEMENT", f = function(o) local n, t, p = irnd(1, 4), 0, pan() for _ = 1, n do o.smp(t, "scrabble", rnd(.15, .35), p, rnd(.8, 1.2)) t = t + rnd(1.2, 4) p = math.max(-1, math.min(1, p + rnd(-.4, .4))) end return t end },
  creak = { "CREAKING", "STRUCTURE", f = function(o) o.smp(0, "creak_wood", rnd(.15, .4), pan(), rnd(.55, 1.1)) if o.chance(.3) then o.smp(rnd(2, 5), "creak_wood", rnd(.1, .25), pan(), rnd(.55, .9)) end return 5 end },
  creakm = { "METAL STRESS", "STRUCTURE", f = function(o) o.smp(0, "creak_metal", rnd(.15, .4), pan(), rnd(.4, .9)) return 5 end },
  knock = { "KNOCKING", "IMPACT", odd = .12, f = function(o) local n, t, p, g = irnd(1, 4), 0, pan(), rnd(.28, .7) for _ = 1, n do o.smp(t, "knock_wood", rnd(.2, .45), p, rnd(.85, .95)) t = t + g * rnd(.94, 1.06) end return t + .5 end },
  knocklow = { "DULL IMPACT", "IMPACT", odd = .15, f = function(o) local n, t = irnd(1, 3), 0 for _ = 1, n do o.smp(t, "knock_low", rnd(.4, .75), rnd(-.3, .3), rnd(.7, 1)) t = t + rnd(1.2, 4) end return t end },
  door = { "DOOR", "DOOR", f = function(o) return o.door(false) end },
  doorheavy = { "FIRE DOOR", "DOOR", f = function(o) return o.door(true) end },
  steps = { "FOOTSTEPS", "FOOTSTEPS", odd = .2, f = function(o) return o.steps(irnd(3, 9), rnd(.5, .85), rnd(.2, .45)) end },
  radio = { "INTERFERENCE", "INTERFERENCE", glitch = true, f = function(o) local d = rnd(3, 12) o.ev(0, "radio", rnd(.15, .4), pan(), pan(), d, 0, rnd(0, 1), .1) if o.chance(.3) then o.smp(d * .4, "murmur", rnd(.06, .14), pan(), rnd(.95, 1.05), 2200) end return d end },
  data = { "CARRIER BURST", "INTERFERENCE", glitch = true, f = function(o) local d = rnd(1.5, 7) o.ev(0, "data", rnd(.12, .3), pan(), pan(), d, rnd(0, 1), rnd(0, 1), .02) return d end },
  teletype = { "TELEPRINTER", "MACHINE", f = function(o) o.smp(0, "teleprinter", rnd(.25, .45), -.3, rnd(.9, 1)) if o.chance(.4) then o.smp(3.2, "teleprinter", .3, -.3, .95) end return 5 end },
  phone = { "TELEPHONE", "SIGNAL", f = function(o) local n = irnd(1, 5) for i = 0, n - 1 do o.smp(i * 4, "phone_ring", .4, .2, 1) end return n * 4 end },
  murmur = { "VOICE, DISTANT", "VOICE", odd = .5, f = function(o) o.smp(0, "murmur", rnd(.10, .24), rnd(-.5, .5), rnd(.8, 1), rnd(700, 1800)) if o.chance(.4) then o.smp(rnd(4, 8), "murmur", rnd(.08, .2), rnd(-.5, .5), rnd(.8, 1), rnd(700, 1500)) end return 11 end },
  whisper = { "VOICE, WHISPERED", "VOICE", odd = .7, f = function(o) o.smp(0, "whisper", rnd(.10, .22), rnd(-.6, .6), rnd(.85, 1), 4200) return 7 end },
  pa = { "ANNOUNCEMENT", "VOICE", odd = .25, f = function(o) local s = ({ { "say_attention", "say_doors" }, { "say_attention", "say_closed" }, { "say_shift" }, { "say_camera", "num_16", "say_notfound" }, { "say_room", "num_04", "num_zero", "num_04", "say_notfound" }, { "say_anyone" }, { "say_nothing" } })[irnd(1, 7)] return o.say(.4, s, rnd(.2, .34)) end },
  breath = { "AIR, PERIODIC", "UNIDENTIFIED", odd = .6, f = function(o) local d = rnd(12, 24) o.ev(0, "breath", rnd(.12, .3), rnd(-.4, .4), rnd(-.4, .4), d, rnd(0, .8), 0, .4) return d end },
  shimmer = { "RESONANCE", "UNIDENTIFIED", odd = .25, f = function(o) local d = rnd(6, 16) o.ev(0, "shimmer", rnd(.2, .5), pan(), pan(), d, rnd(0, 1), 0, .45) return d end },
  bowed = { "BOWED METAL", "UNIDENTIFIED", odd = .4, f = function(o) local d = rnd(8, 22) o.ev(0, "bowed", rnd(.10, .26), pan(), pan(), d, rnd(0, 1), 0, .45) return d end },
  throb = { "PULSATION", "UNIDENTIFIED", odd = .2, f = function(o) local d = rnd(8, 24) o.ev(0, "throb", rnd(.2, .45), rnd(-.2, .2), rnd(-.2, .2), d, rnd(0, 1), rnd(0, 1), .4) return d end },
  choir = { "VOICES OR WIND", "UNIDENTIFIED", odd = .6, f = function(o) local d = rnd(10, 22) o.ev(0, "choir", rnd(.08, .2), pan(), pan(), d, rnd(0, 1), 0, .45) return d end },
  grains = { "GRANULAR", "UNIDENTIFIED", odd = .3, f = function(o) local d = rnd(4, 12) o.ev(0, "grains", rnd(.12, .3), pan(), pan(), d, rnd(0, 1), rnd(0, 1), .3) return d end },
  swell = { "APPROACH", "UNIDENTIFIED", odd = .5, f = function(o) local d = rnd(7, 11) o.ev(0, "swell", rnd(.12, .28), pan(), rnd(-.2, .2), d, rnd(0, 1), 0, .05) return d end },
  echo = { "PLAYBACK", "SIGNAL 16", odd = .5, glitch = true, f = function(o) return o.echo() end },
}
local U = { "breath", "bowed", "throb", "choir", "grains", "swell", "shimmer" }
E.kinds.unknown = { "UNIDENTIFIED", "UNIDENTIFIED", odd = .5, f = function(o)
  local k, n = E.kinds[U[irnd(1, #U)]], irnd(1, 2)
  local d = 0
  for _ = 1, n do d = math.max(d, k.f(o)) end
  return d
end }

-- things that need patience. min: minutes of uninterrupted watch before they can happen. wait: minutes before they can happen again
E.rare = {
  { id = "storm", label = "STORM", min = 6, wait = 70, w = 1 },
  { id = "echo", label = "ROOM 404 REPLAYS", min = 8, wait = 25, w = 1.5 },
  { id = "call", label = "TELEPHONE ANSWERED", min = 12, wait = 60, w = 1.2 },
  { id = "reply", label = "KNOCKS ANSWERED", min = 10, wait = 45, w = 1.2 },
  { id = "blackout", label = "MAINS FAILURE", min = 15, wait = 50, w = 1.1 },
  { id = "rollcall", label = "ROLL CALL", min = 20, wait = 60, w = 1 },
  { id = "waltz", label = "MUSIC", min = 25, wait = 80, w = 1 },
  { id = "doors", label = "EVERY DOOR CLOSES", min = 30, wait = 80, w = .9 },
  { id = "procession", label = "MANY FOOTSTEPS", min = 40, wait = 100, w = .7 },
  { id = "hush", label = "BUILDING SILENT", min = 50, wait = 90, w = .8 },
  { id = "transmit", label = "INPUT 16 TRANSMITS", min = 75, wait = 150, w = .6 },
}
return E
