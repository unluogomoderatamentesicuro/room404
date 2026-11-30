// ROOM 404 - sound engine
//
// sixteen rooms, each a stereo bus. what sounds in a room sounds only there:
//   r4_bed_NN   the room itself, while somebody can hear it
//   r4_smp      an object (a recorded sound)
//   r4_e_*      a continuous event (synthesized, never twice the same)
//   r4_echo     a tape played back inside a room
// a microphone hears its own room directly and all the others through the
// building: sixteen gains and sixteen filters, decided by walls and doors.
//   r4_mic x4   monitors: room acoustics + microphone + slow automatic gain
//   r4_deck x2  the same, into a recorder
//   r4_tape     playback of a recording
//   r4_out      narrow band probe, analysis, limiter
//
// only core UGens: no sc3-plugins needed.

Engine_Room404 : CroneEngine {

	classvar <rooms = 16, <slots = 4, <decks = 2, <deckSecs = 60, <bands = 15;

	var gSrc, gMic, gFx, busRoom, busMono, busMix, kWorld, kDuck, kBand, kLev, kDeck, kPos;
	var beds, mics, deck, deckBuf, deckFrames, smp, out, tape, tapeBuf, tapeTok, anom, line, cache;

	*new { arg context, doneCallback; ^super.new(context, doneCallback); }

	// --------------------------------------------------------------- the rooms
	// each function gets mains power, ventilation, boiler, wind, rain (0..1)
	*bedFuncs {
		var n2 = { PinkNoise.ar(1 ! 2) };
		var hum = { arg f, n = 4, tilt = 0.6; Mix.fill(n, { arg i; SinOsc.ar(f * (i + 1), Rand(0, 6), tilt ** i) }) / n };
		var slow = { arg r, lo, hi; LFNoise2.kr(r ! 2).range(lo, hi) };
		^[
			// 01 reception: a clock, a refrigerator, weather against the glass
			{ arg pw, vt, bo, wi, ra;
				var ck = Impulse.ar(1), tick = Ringz.ar(Decay2.ar(ck, 0.0004, 0.004), Select.kr(PulseDivider.ar(ck, 2).lag(0.5) > 0.2, [2350, 1980]), 0.03) * 0.016;
				var w = BPF.ar(BrownNoise.ar(1 ! 2), slow.(0.17, 180, 620), 0.5) * wi * slow.(0.3, 0.2, 1) * 0.5;
				var r = HPF.ar(n2.value, 1400) * ra * slow.(0.8, 0.6, 1) * 0.05;
				w + r + Pan2.ar(tick, 0.4) + Pan2.ar(hum.(100, 4, 0.7) * pw * 0.028 * LFPulse.kr(0.006, Rand(0, 1), 0.55).lag(0.6), 0.7)
			},
			// 02 security office: cathode ray tubes, fans, a transport that never stops
			{ arg pw, vt, bo, wi, ra;
				var crt = SinOsc.ar([9870, 9884], 0, 0.0035) * slow.(0.4, 0.6, 1);
				var fan = BPF.ar(n2.value, [240, 310], 0.5) * 0.10 + (SinOsc.ar([117, 118.3]) * 0.008);
				var reel = BPF.ar(Dust2.ar(34 ! 2), [1700, 2100], 0.4) * 0.05 * LFNoise1.kr(0.6).range(0.3, 1);
				(crt + fan + reel + Pan2.ar(hum.(50, 7, 0.75) * 0.06, -0.2)) * pw.max(0.25)
			},
			// 03 laboratory: a fume hood, a compressor, glass that answers
			{ arg pw, vt, bo, wi, ra;
				var hood = BPF.ar(n2.value, [420, 510], 0.35) * 0.09 * (vt * 0.7 + 0.3);
				var comp = Pan2.ar(LPF.ar(hum.(49.2, 6, 0.8), 400) * 0.09 * LFPulse.kr(0.009, Rand(0, 1), 0.5).lag(1.5), 0.6) * pw;
				var gl = Mix.fill(5, { var f = ExpRand(900, 3400); Pan2.ar(SinOsc.ar(f * LFNoise2.kr(0.2).range(0.999, 1.001)) * (LFNoise2.kr(0.13).max(0) ** 3) * 0.006, Rand(-0.8, 0.8)) });
				var bub = Pan2.ar(SinOsc.ar(Latch.kr(WhiteNoise.kr, Dust.kr(3)).range(380, 800)) * Decay2.kr(Dust.kr(2.2), 0.004, 0.05) * 0.010, -0.5);
				hood + comp + gl + bub
			},
			// 04 archive: almost nothing. paper, settling
			{ arg pw, vt, bo, wi, ra;
				var air = LPF.ar(BrownNoise.ar(1 ! 2), 220) * 0.05;
				var dry = Pan2.ar(LPF.ar(LFSaw.ar(47.6), 160) * 0.014 * pw, -0.6);
				var pap = Pan2.ar(BPF.ar(WhiteNoise.ar, 4200, 0.4) * Decay2.kr(Dust.kr(0.12), 0.01, 0.09) * 0.02, LFNoise0.kr(0.5));
				air + dry + pap
			},
			// 05 corridor a: neon
			{ arg pw, vt, bo, wi, ra;
				var f = LFNoise1.kr(7).range(0.85, 1) * pw;
				var neon = BPF.ar(LFPulse.ar([100, 100.06], 0, 0.14, 2, -1), [1480, 1620], 0.5) * 0.07 * f + (BPF.ar(LFPulse.ar([100.02, 99.97], 0, 0.2, 2, -1), [380, 420], 0.8) * 0.03 * f);
				neon + (BPF.ar(n2.value, [300, 260], 0.8) * 0.06 * vt.max(0.15)) + (LPF.ar(BrownNoise.ar(1 ! 2), 120) * 0.05)
			},
			// 06 corridor b: windows that do not close
			{ arg pw, vt, bo, wi, ra;
				var g = LFNoise2.kr(0.23).range(0.1, 1) * wi;
				var wh = Mix.fill(3, { arg i; Pan2.ar(Resonz.ar(PinkNoise.ar, (480 * (i + 1) * 0.73) * LFNoise2.kr(0.31).range(0.82, 1.2), 0.035) * g * [1.1, 0.8, 0.5][i], [-0.5, 0.2, 0.8][i]) }) * 0.5;
				wh + (BPF.ar(BrownNoise.ar(1 ! 2), slow.(0.2, 140, 420), 0.6) * wi * 0.35) + (HPF.ar(n2.value, 1800) * ra * 0.035) + (LPF.ar(BrownNoise.ar(1 ! 2), 90) * 0.04)
			},
			// 07 boiler room: fire in an iron box
			{ arg pw, vt, bo, wi, ra;
				var roar = LPF.ar(BrownNoise.ar(1 ! 2), LFNoise2.kr(0.7).range(120, 260)) * LFNoise1.kr(9 ! 2).range(0.6, 1) * 0.55 * bo.lag(4);
				var drum = Resonz.ar(BrownNoise.ar(1 ! 2), [48, 63.5], 0.03) * 1.6 * (bo.lag(4) * 0.8 + 0.2);
				var his = BPF.ar(WhiteNoise.ar(1 ! 2), 5200, 0.7) * LFNoise2.kr(0.4 ! 2).range(0, 1).squared * 0.016 * (bo * 0.8 + 0.2);
				var tk = Pan2.ar(Ringz.ar(Dust.ar(0.5 + (bo * 0.4)), TExpRand.kr(900, 2600, Dust.kr(1)), 0.12) * 0.012, LFNoise0.kr(1));
				roar + drum + his + tk
			},
			// 08 electrical room: the building's nervous system
			{ arg pw, vt, bo, wi, ra;
				var f = 50 * LFNoise2.kr(0.1).range(0.998, 1.002);
				var tr = Mix.fill(7, { arg i; Pan2.ar(SinOsc.ar(f * [2, 4, 6, 8, 12, 1, 3][i], Rand(0, 6)) * [1, 0.5, 0.42, 0.2, 0.12, 0.3, 0.1][i] * LFNoise2.kr(0.5).range(0.6, 1), Rand(-0.6, 0.6)) }) * 0.05;
				var br = BPF.ar(LFSaw.ar([100, 100.1]), [2100, 2600], 0.5) * 0.018;
				var arc = Pan2.ar(HPF.ar(WhiteNoise.ar, 2500) * Trig.ar(Dust.ar(0.16), 0.02) * LFPulse.ar(100, 0, 0.3) * 0.05, 0.4);
				(tr + br + arc) * pw.lag(0.08)
			},
			// 09 storage: a draught, a tarpaulin
			{ arg pw, vt, bo, wi, ra;
				var dr = BPF.ar(BrownNoise.ar(1 ! 2), slow.(0.11, 110, 300), 0.5) * (0.2 + (wi * 0.35));
				var fl = BPF.ar(WhiteNoise.ar(1 ! 2), [900, 1100], 0.8) * (LFNoise2.kr(0.35 ! 2).max(0) ** 2) * LFNoise1.kr(11 ! 2).range(0, 1) * 0.035 * (wi + 0.15);
				var rf = LPF.ar(HPF.ar(n2.value, 500), 2600) * ra * 0.09;
				dr + fl + rf + (LPF.ar(BrownNoise.ar(1 ! 2), 80) * 0.06)
			},
			// 10 conference room: a projector left running
			{ arg pw, vt, bo, wi, ra;
				var pr = BPF.ar(n2.value, [520, 560], 0.6) * 0.055 + (SinOsc.ar([174, 174.7]) * 0.006);
				var ac = LPF.ar(n2.value, 380) * 0.10 * vt;
				var bl = Pan2.ar(BPF.ar(WhiteNoise.ar, 3100, 0.5) * Decay2.kr(Dust.kr(0.22), 0.003, 0.05) * 0.012 * (wi + 0.1), 0.8);
				(pr * pw) + ac + bl + (LPF.ar(BrownNoise.ar(1 ! 2), 100) * 0.03)
			},
			// 11 medical room: a lamp, a tap, a monitor with nobody attached
			{ arg pw, vt, bo, wi, ra;
				var lamp = BPF.ar(LFPulse.ar([100, 100.03], 0, 0.1, 2, -1), [2900, 3100], 0.4) * 0.028 * pw;
				var bp = Pan2.ar(SinOsc.ar(988) * EnvGen.kr(Env([0, 1, 1, 0], [0.006, 0.07, 0.02]), Impulse.kr(0.11)) * 0.011 * pw, 0.5);
				var dt = Dust.kr(0.28), drip = Pan2.ar(SinOsc.ar(XLine.kr(1, 1, 1) * TRand.kr(900, 1300, dt) * (1 + (Decay.kr(dt, 0.04) * -0.3))) * Decay2.kr(dt, 0.002, 0.05) * 0.03, -0.6);
				lamp + bp + drip + (BPF.ar(n2.value, [700, 620], 0.6) * 0.04 * vt.max(0.2)) + (LPF.ar(BrownNoise.ar(1 ! 2), 120) * 0.02)
			},
			// 12 basement: water, and the space above it
			{ arg pw, vt, bo, wi, ra;
				var sub = Resonz.ar(BrownNoise.ar(1 ! 2), [31, 43.2], 0.02) * 2.2;
				var d = Mix.fill(3, { arg i; var t = Dust.kr([0.35, 0.2, 0.5][i]); Pan2.ar(SinOsc.ar(TExpRand.kr(620, 1700, t) * (1 + (EnvGen.kr(Env.perc(0.001, 0.05), t) * -0.35))) * Decay2.kr(t, 0.0015, 0.045) * [0.06, 0.04, 0.022][i], [-0.7, 0.5, 0.1][i]) });
				var seep = BPF.ar(n2.value, [1200, 1500], 0.4) * LFNoise2.kr(0.3 ! 2).range(0.1, 1) * (0.012 + (ra * 0.04));
				sub + d + seep + (LPF.ar(BrownNoise.ar(1 ! 2), 140) * 0.1)
			},
			// 13 stairwell: a column of air, four floors tall
			{ arg pw, vt, bo, wi, ra;
				var col = Mix.fill(4, { arg i; Pan2.ar(Resonz.ar(PinkNoise.ar, 27.5 * [1, 3, 5, 7][i] * 1.02, 0.02) * LFNoise2.kr(0.12).range(0.25, 1) * [1.6, 1, 0.7, 0.5][i], Rand(-0.5, 0.5)) }) * (0.4 + (wi * 0.8));
				col + (BPF.ar(BrownNoise.ar(1 ! 2), slow.(0.14, 160, 340), 0.5) * (0.12 + (wi * 0.2))) + Pan2.ar(BPF.ar(LFPulse.ar(100, 0, 0.12, 2, -1), 1900, 0.4) * 0.016 * pw, 0.6)
			},
			// 14 maintenance: a pump that keeps its own hours
			{ arg pw, vt, bo, wi, ra;
				var on = LFPulse.kr(0.011, Rand(0, 1), 0.6).lag2(1.2) * pw;
				var pump = LPF.ar(LFPulse.ar([24.2, 24.2], 0, 0.3, 2, -1), 300) * 0.06 * on + (BPF.ar(n2.value, [880, 760], 0.4) * 0.07 * on);
				var rat = Pan2.ar(Ringz.ar(Impulse.ar(24.2) * LFNoise0.kr(12).max(0) * 0.02, [1900, 2730], [0.04, 0.03]).sum * on, 0.6);
				var flow = BPF.ar(n2.value, slow.(0.4, 380, 720), 0.15) * 0.10 * (bo * 0.5 + 0.5);
				pump + rat + flow + (LPF.ar(BrownNoise.ar(1 ! 2), 110) * 0.04)
			},
			// 15 unknown room: too large
			{ arg pw, vt, bo, wi, ra;
				var f = LFNoise1.kr(0.02).range(34, 41);
				var sub = SinOsc.ar([f, f * 1.0135]) * LFNoise2.kr(0.09 ! 2).range(0.4, 1) * 0.13 + (SinOsc.ar([f * 1.498, f * 1.5035]) * (LFNoise2.kr(0.07 ! 2).max(0)) * 0.05);
				var br = SinOsc.kr(0.071).range(0, 1) ** 2, air = BPF.ar(PinkNoise.ar(1 ! 2), LinExp.kr(br, 0, 1, 190, 520), 0.35) * br * 0.22;
				var far = Mix.fill(4, { Pan2.ar(SinOsc.ar(ExpRand(210, 660) * LFNoise2.kr(0.05).range(0.985, 1.015)) * (LFNoise2.kr(0.06).max(0) ** 2) * 0.014, Rand(-1, 1)) });
				sub + air + far
			},
			// 16 room 404: the absence of a room. a carrier, and what it carries
			{ arg pw, vt, bo, wi, ra;
				var c = SinOsc.ar([404, 404.11]) * 0.0024 * LFNoise2.kr(0.11 ! 2).range(0.1, 1);
				var gate = (LFNoise2.kr(0.17).max(0) ** 2);
				c + (HPF.ar(WhiteNoise.ar(1 ! 2), 6000) * 0.0012) + (SinOsc.ar([57, 57.05]) * 0.02 * gate) + (Latch.ar(BPF.ar(PinkNoise.ar(1 ! 2), 900, 0.6), Impulse.ar(LFNoise0.kr(0.5).range(900, 4000))) * gate * 0.03)
			}
		];
	}

	// --------------------------------------------------------------- continuous events: dur, a, b in 0..1
	*eventFuncs {
		^(
			hum: { arg e, a, b; var f = a.linexp(0, 1, 45, 120); Mix.fill(8, { arg i; SinOsc.ar(f * (i + 1) * LFNoise2.kr(0.5).range(0.999, 1.001)) * (0.8 ** i) * LFNoise2.kr(1.5).range(0.3, 1) }) * 0.10 * e },
			neon: { arg e, a, b; var g = Lag.kr(LFNoise0.kr(LFNoise0.kr(1.3).range(3, 26)).range(b - 0.6, 1.0) > 0, 0.004); var s = BPF.ar(LFPulse.ar(100, 0, 0.12, 2, -1), a.linexp(0, 1, 900, 3600), 0.35); (s * 0.5 * g + (Ringz.ar(HPZ1.ar(K2A.ar(g)).abs, [2900, 4300], 0.02).sum * 0.06)) * e },
			vent: { arg e, a, b; var f = a.linexp(0, 1, 90, 420); (BPF.ar(BrownNoise.ar, f * LFNoise2.kr(0.6).range(0.8, 1.25), 0.4) * 2.2 + (Ringz.ar(Dust2.ar(b * 22), [f * 5.1, f * 7.7], 0.03).sum * 0.05)) * e * 0.5 },
			steam: { arg e, a, b; BPF.ar(WhiteNoise.ar, a.linexp(0, 1, 2200, 6800) * LFNoise2.kr(4).range(0.9, 1.1), 0.6) * LFNoise1.kr(13).range(0.5, 1) * e * 0.4 },
			radio: { arg e, a, b; var tune = LFNoise1.kr(0.5 + b).range(-1, 1), c = SinOsc.ar((tune.abs * 2600 + 60).lag(0.2)) * 0.10; var n = BPF.ar(WhiteNoise.ar, LFNoise1.kr(0.9).range(700, 2600), 0.3) * 0.6 * LFNoise1.kr(5).range(0.3, 1); (c + n + (Dust2.ar(8) * 0.4)) * e },
			data: { arg e, a, b; var r = a.linexp(0, 1, 6, 48), g = LFPulse.kr(LFNoise0.kr(0.7).range(0.4, 2.4)) > 0.3; SinOsc.ar(Lag.ar(LFPulse.ar(r).range(1070, 1270) * (1 + (b * 0.6)), 0.0015)) * g.lag(0.003) * e * 0.22 },
			motor: { arg e, a, b; var f = a.linexp(0, 1, 18, 90) * (EnvGen.kr(Env([0.3, 1], [1.6], \sin))) ; var s = LPF.ar(LFSaw.ar(f) + (LFPulse.ar(f * 2.01, 0, 0.3) * 0.5), 900) * 0.16 + (BPF.ar(PinkNoise.ar, f * 22, 0.3) * 0.25); s * e },
			fan: { arg e, a, b; var f = a.linexp(0, 1, 2, 11); BPF.ar(PinkNoise.ar, 520, 0.7) * SinOsc.kr(f).range(0.15, 1) * e * 0.5 + (Ringz.ar(Impulse.ar(f), 1300 + (b * 900), 0.03) * 0.03 * e) },
			bowed: { arg e, a, b; var f = a.linexp(0, 1, 58, 340); Mix.fill(5, { arg i; Resonz.ar(LFSaw.ar(LFNoise1.kr(4).range(17, 61)) * 0.3 + (PinkNoise.ar * 0.7), f * [1, 2.76, 5.4, 8.93, 1.502][i] * LFNoise2.kr(0.2).range(0.99, 1.01), 0.004) * [9, 6, 4, 2.5, 5][i] * LFNoise2.kr(0.4).range(0.1, 1) }) * e * 0.5 },
			throb: { arg e, a, b; var f = a.linexp(0, 1, 27, 62); SinOsc.ar(f) * (SinOsc.kr(b.linexp(0, 1, 0.4, 5)).range(0, 1) ** 2) * e * 0.8 },
			swell: { arg e, a, b; var k = EnvGen.kr(Env([0, 1], [1], 4), timeScale: Rand(5, 9)); BPF.ar(PinkNoise.ar, LinExp.kr(k.max(0.001), 0.001, 1, 160, a.linexp(0, 1, 500, 2600)), 0.08) * k * e * 5 },
			choir: { arg e, a, b; var f = a.linexp(0, 1, 98, 260); var s = Mix.fill(4, { arg i; LFSaw.ar(f * [1, 1.004, 1.498, 0.501][i] * LFNoise2.kr(1.2).range(0.994, 1.006)) }) * 0.12; Mix.fill(3, { arg i; Resonz.ar(s, LFNoise2.kr(0.35).range([320, 820, 2300][i], [720, 1700, 2900][i]), 0.09) * [3, 2, 1][i] }) * LFNoise2.kr(0.7).range(0.2, 1) * e * 1.4 },
			shimmer: { arg e, a, b; var f = a.linexp(0, 1, 900, 3200); Mix.fill(6, { SinOsc.ar(f * ExpRand(0.7, 1.6)) * (LFNoise2.kr(0.8).max(0) ** 2) }) * e * 0.05 },
			grains: { arg e, a, b; var t = Dust.ar(b.linexp(0, 1, 2, 30)); Mix.fill(3, { arg i; Resonz.ar(t, TExpRand.ar(200, 200 + a.linexp(0, 1, 400, 5000), t) * [1, 1.6, 2.7][i], 0.02) }) * e * 2.5 },
			gust: { arg e, a, b; BPF.ar(BrownNoise.ar, LFNoise2.kr(0.5).range(140, 300 + (a * 600)), 0.35) * LFNoise2.kr(0.9).range(0.3, 1) * e * 2 },
			tone: { arg e, a, b; SinOsc.ar(a.linexp(0, 1, 100, 10000)) * e * 0.12 },
			breath: { arg e, a, b; var k = SinOsc.kr(a.linexp(0, 1, 0.16, 0.34), Rand(0, 6)).range(0, 1) ** 1.6; (BPF.ar(PinkNoise.ar, LinExp.kr(k, 0, 1, 420, 1150), 0.5) + (BPF.ar(PinkNoise.ar, 2400, 0.4) * 0.3)) * k * e * 0.55 }
		);
	}

	*defs {
		var defs = List.new;
		this.bedFuncs.do({ arg f, i;
			defs.add(SynthDef(("r4_bed_" ++ (i + 1).asString.padLeft(2, "0")).asSymbol, { arg out = 0, amp = 0, gate = 1, kw = 0, kd = 0;
				var w = In.kr(kw, 5), e = EnvGen.kr(Env.asr(0.8, 1, 1.4), gate, doneAction: 2);
				var s = SynthDef.wrap(f, nil, [w[0], w[1], w[2], w[3], w[4]]);
				Out.ar(out, LeakDC.ar(s) * e * Lag.kr(amp, 0.5) * In.kr(kd + i).lag(2.5));
			}));
		});
		this.eventFuncs.keysValuesDo({ arg k, f;
			defs.add(SynthDef(("r4_e_" ++ k).asSymbol, { arg out = 0, amp = 0.3, pan = 0, pan2 = 0, dur = 4, atk = 0.2, a = 0.5, b = 0.5, gate = 1;
				var e = EnvGen.kr(Env([0, 1, 1, 0], [atk, 1 - (2 * atk).min(0.9), atk] .max(0.02), \sin), timeScale: dur, doneAction: 2) * EnvGen.kr(Env.asr(0, 1, 0.5), gate, doneAction: 2);
				Out.ar(out, Pan2.ar(LeakDC.ar(SynthDef.wrap(f, nil, [e, a, b])).clip2(1.5), Line.kr(pan, pan2, dur), amp));
			}));
		});
		defs.add(SynthDef(\r4_mono, { arg in = 0, out = 0; var a = In.ar(in, 32); Out.ar(out, 16.collect({ arg i; (a[i * 2] + a[i * 2 + 1]) * 0.5 })) }));
		defs.add(SynthDef(\r4_smp, { arg out = 0, buf = 0, amp = 0.3, pan = 0, rate = 1, lpf = 18000;
			Out.ar(out, Pan2.ar(LPF.ar(PlayBuf.ar(1, buf, BufRateScale.kr(buf) * rate, doneAction: 2), lpf), pan, amp));
		}));
		defs.add(SynthDef(\r4_echo, { arg out = 0, buf = 0, amp = 0.3, rate = 0.5, dur = 12, start = 0;
			var fr = BufFrames.kr(buf), e = EnvGen.kr(Env([0, 1, 1, 0], [0.2, 0.5, 0.3], \sin), timeScale: dur, doneAction: 2);
			var s = PlayBuf.ar(1, buf, BufRateScale.kr(buf) * rate * LFNoise2.kr(0.8).range(0.985, 1.015), 1, start * fr, 1);
			s = BPF.ar(s, LFNoise2.kr(0.2).range(380, 1300), 1.4);
			Out.ar(out, [s, DelayN.ar(s, 0.05, 0.031)] * e * amp);
		}));
		defs.add(SynthDef(\r4_line, { arg out = 0, amp = 0; var s = LPF.ar(HPF.ar(SoundIn.ar([0, 1]).sum, 150), 2600); s = DelayN.ar(s, 4.04, 4.04); Out.ar(out, (s ! 2) * Lag.kr(amp, 2)) }));
		defs.add(SynthDef(\r4_anom, { arg out = 0, amp = 0, freq = 600, kind = 0, gate = 1;
			var e = EnvGen.kr(Env.asr(3, 1, 3), gate, doneAction: 2), n = PinkNoise.ar;
			var s = Select.ar(kind, [
				Resonz.ar(n, freq * LFNoise2.kr(2).range(0.97, 1.03), 0.03) * 7 * (LFNoise2.kr(2.5).max(0) ** 2),          // something speaking, one formant wide
				SinOsc.ar(freq) * Decay2.kr(Impulse.kr(0.9) * (LFNoise0.kr(0.9) > -0.3), 0.01, 0.12) * 0.7,                 // signalling
				SinOsc.ar(freq + (SinOsc.kr(0.13) * freq * 0.02)) * LFNoise2.kr(0.7).range(0.1, 1) * 0.4,                   // a held note
				Resonz.ar(Dust2.ar(9) * 3, freq, 0.02) * 5,                                                              // small, many, patient
				Resonz.ar(n, freq, 0.012) * 9 * (SinOsc.kr(0.27).max(0) ** 1.5)                                            // breathing
			]);
			Out.ar(out, Pan2.ar(s, LFNoise2.kr(0.1), e * Lag.kr(amp, 0.8)));
		}));
		[\r4_mic, \r4_deck].do({ arg name;
			var isDeck = (name == \r4_deck);
			defs.add(SynthDef(name, { arg out = 0, rm = 0, mono = 0, own = 0, gate = 1, lev = 1, bal = 0, aim = 0, size = 1, rt = 1, damp = 0.4, wet = 0.3, dry = 0.8, pre = 0.01, m1 = 80, m2 = 240, mamt = 0.1, slap = 0.02, samt = 0, lo = 60, hi = 9000, hiss = 0.002, agc = 1, kw = 0, kl = 0, buf = 0, dur = 10;
				var gl = NamedControl.kr(\gl, 0 ! 16, 0.6), gr = NamedControl.kr(\gr, 0 ! 16, 0.6), fc = NamedControl.kr(\fc, 0.8 ! 16, 0.6);
				var all = In.ar(mono, 16), o = In.ar(rm + (own * 2), 2), thru, l, r, in2, dt, g, fb, x, y, rev, mo, sig, e, gain;
				thru = 16.collect({ arg i; OnePole.ar(all[i], fc[i]) });
				l = Mix(thru * gl); r = Mix(thru * gr);
				o = Rotate2.ar(o[0], o[1], Lag.kr(aim, 0.3) * 0.25);
				in2 = DelayN.ar([o[0] + (l * 1.6), o[1] + (r * 1.6)], 0.06, pre);
				in2 = in2 + (CombN.ar(in2.sum * 0.5, 0.09, slap, 0.5) * samt);
				in2 = AllpassN.ar(AllpassN.ar(in2, 0.02, [0.0113, 0.0127], 0.07), 0.01, [0.0049, 0.0057], 0.05);
				dt = ([0.0297, 0.0371, 0.0411, 0.0437] * size).clip(0.004, 0.28);
				g = (0.001 ** (dt / rt.max(0.05))).clip(0, 0.985);
				fb = LocalIn.ar(4); x = [in2[0] + fb[0], in2[1] + fb[1], fb[2] - (in2[0] * 0.6), fb[3] - (in2[1] * 0.6)]; y = x - (x.sum * 0.5);
				rev = OnePole.ar(DelayN.ar(y, 0.3, dt - ControlDur.ir), damp) * g;
				LocalOut.ar(rev);
				rev = [rev[0] + rev[2], rev[1] + rev[3]] * wet;
				mo = (in2[0] + in2[1]) * 0.5;
				rev = rev + (Resonz.ar(mo, [m1, m2], 0.012) * mamt * [1, 0.6]).sum;
				sig = (o * dry) + ([l, r] * 0.75) + rev;
				sig = LPF.ar(BHiShelf.ar(HPF.ar(sig, lo), 900, 1, 6), hi);
				gain = (0.06 / (Amplitude.kr(sig.sum * 0.5, 0.4, 5) + 0.006)).pow(0.4).clip(0.75, 3.2);
				sig = sig * (1 + ((gain - 1) * agc)).lag(0.6);
				sig = sig + (HPF.ar(PinkNoise.ar(1 ! 2), 700) * hiss) + (SinOsc.ar(50) * hiss * 0.6 * In.kr(kw));
				sig = (sig * 1.1).softclip;
				if(isDeck) {
					e = EnvGen.kr(Env.linen(0.25, (dur - 0.75).max(0.1), 0.5), doneAction: 2);
					sig = sig.sum * 0.7 * e;
					RecordBuf.ar(sig, buf, loop: 0);
					Out.kr(kl, Amplitude.kr(sig, 0.01, 0.12));
				} {
					e = EnvGen.kr(Env.asr(0.25, 1, 0.3, \sin), gate, doneAction: 2);
					sig = Balance2.ar(sig[0], sig[1], bal, Lag.kr(lev, 0.2) * e);
					Out.ar(out, sig);
					Out.kr(kl, Amplitude.kr(sig.sum * 0.5, 0.01, 0.18));
				};
			}));
		});
		defs.add(SynthDef(\r4_tape, { arg out = 0, buf = 0, rate = 1, amp = 1, gate = 1, t_seek = 0, pos = 0, kp = 0;
			var fr = BufFrames.kr(buf), wow = LFNoise2.kr(1.1).range(0.996, 1.004), s, p;
			p = Phasor.ar(T2A.ar(t_seek), BufRateScale.kr(buf) * Lag.kr(rate, 0.25) * wow, 0, fr, pos * fr);
			s = BufRd.ar(1, buf, p, 1, 2);
			s = LPF.ar(HPF.ar(s * 1.4, 90), 6200).softclip + (HPF.ar(PinkNoise.ar, 1500) * 0.0035);
			Out.kr(kp, A2K.kr(p) / fr.max(1));
			Out.ar(out, Pan2.ar(s, 0, Lag.kr(amp, 0.1) * 1.2 * EnvGen.kr(Env.asr(0.05, 1, 0.15), gate, doneAction: 2)));
		}));
		defs.add(SynthDef(\r4_out, { arg out = 0, in = 0, kb = 0, level = 1, live = 1, probe = 0, pf = 600, pq = 0.12, burst = 0, kl = 0, t_click = 0;
			var s = In.ar(in, 2) , m, b, fs = Array.geom(15, 45, 1.46), pr;
			pr = Lag.kr(probe, 0.4); b = Resonz.ar(s, Lag.kr(pf, 0.15), pq, 5) ; b = b + (Resonz.ar(b, Lag.kr(pf, 0.15), pq, 1) * 2);
			s = XFade2.ar(s, (b * 0.7).softclip, pr * 2 - 1);
			s = s + (BPF.ar(WhiteNoise.ar(1 ! 2), [1500, 1700], 1.2) * Decay2.kr(t_click, 0.002, 0.10) * 0.10) + (Ringz.ar(T2A.ar(t_click), [140, 152], 0.06) * 0.02);
			s = HPF.ar(s, 22); m = s.sum * 0.5;
			Out.kr(kb, Amplitude.kr(BPF.ar(m, fs, 0.28), 0.01, 0.14)); Out.kr(kl, Amplitude.kr(m, 0.01, 0.2));
			Out.ar(out, Limiter.ar(s * Lag.kr(level, 0.2) * 1.5, 0.89, 0.008));
		}));
		^defs;
	}

	alloc {
		var srv = context.server;
		Engine_Room404.defs.do({ arg d; d.send(srv) });
		busRoom = Bus.audio(srv, 32); busMono = Bus.audio(srv, 16); busMix = Bus.audio(srv, 2);
		kWorld = Bus.control(srv, 5); kDuck = Bus.control(srv, 16); kBand = Bus.control(srv, 15); kLev = Bus.control(srv, 5); kDeck = Bus.control(srv, 2); kPos = Bus.control(srv, 1);
		kWorld.setn([1, 0.5, 0, 0.4, 0]); kDuck.setn(1 ! 16);
		gSrc = Group.new(context.xg, \addToTail); gMic = Group.after(gSrc); gFx = Group.after(gMic);
		deckBuf = decks.collect({ Buffer.alloc(srv, (srv.sampleRate ? 48000 * deckSecs).asInteger, 1) });
		deckFrames = 0 ! decks; beds = nil ! rooms; mics = nil ! slots; deck = nil ! decks; smp = IdentityDictionary.new; cache = IdentityDictionary.new; tapeTok = 0;
		srv.sync;
		Synth.new(\r4_mono, [\in, busRoom, \out, busMono], gMic);
		out = Synth.new(\r4_out, [\out, context.out_b, \in, busMix, \kb, kBand, \kl, kLev.index + 4], gFx);
		this.addCommands; this.addPolls;
		srv.sync;
	}

	addCommands {
		var srv = context.server, rb = { arg r; busRoom.index + (r.asInteger.clip(1, 16) - 1 * 2) };
		var nums = { arg s; s.asString.split($ ).collect(_.asFloat) };
		var ac = [\size, \rt, \damp, \wet, \dry, \pre, \m1, \m2, \mamt, \slap, \samt, \lo, \hi, \hiss, \agc];
		var micArgs = { arg room, acs, mat; var a = nums.(acs), m = nums.(mat); [\rm, busRoom, \mono, busMono, \own, room.asInteger.clip(1, 16) - 1, \kw, kWorld] ++ [ac, a.keep(ac.size)].flop.flat ++ [\gl, m[0..15], \gr, m[16..31], \fc, this.coefs(m[32..47])] };
		// resources
		this.addCommand("sample", "is", { arg m; var i = m[1].asInteger; Buffer.read(srv, m[2].asString, action: { arg b; smp[i] = b }) });
		// the world
		this.addCommand("world", "fffff", { arg m; kWorld.setn(m[1..5].collect(_.asFloat)) });
		this.addCommand("duck", "if", { arg m; srv.sendMsg(\c_set, kDuck.index + (m[1].asInteger.clip(1, 16) - 1), m[2]) });
		this.addCommand("bed", "if", { arg m; var r = m[1].asInteger.clip(1, 16), i = r - 1, a = m[2].asFloat;
			if(a > 0) { if(beds[i].isNil) { beds[i] = Synth.new(("r4_bed_" ++ r.asString.padLeft(2, "0")).asSymbol, [\out, rb.(r), \amp, a, \kw, kWorld, \kd, kDuck], gSrc) } { beds[i].set(\amp, a) } }
			{ beds[i] !? { this.drop(beds[i]); beds[i] = nil } } });
		// what happens in it
		this.addCommand("smp", "iiffff", { arg m; smp[m[1].asInteger] !? { arg b; Synth.new(\r4_smp, [\out, rb.(m[2]), \buf, b, \amp, m[3], \pan, m[4], \rate, m[5], \lpf, m[6]], gSrc) } });
		this.addCommand("ev", "sifffffff", { arg m; Synth.new(("r4_e_" ++ m[1]).asSymbol, [\out, rb.(m[2]), \amp, m[3], \pan, m[4], \pan2, m[5], \dur, m[6], \atk, m[7].clip(0.01, 0.48), \a, m[8], \b, m[9]], gSrc) });
		this.addCommand("echo", "siffff", { arg m; Buffer.read(srv, m[1].asString, action: { arg b; Synth.new(\r4_echo, [\out, rb.(m[2]), \buf, b, \amp, m[3], \rate, m[4], \dur, m[5], \start, m[6]], gSrc).onFree({ b.free }) }) });
		this.addCommand("line", "f", { arg m; if(m[1] > 0) { if(line.isNil) { line = Synth.new(\r4_line, [\out, rb.(16), \amp, m[1]], gSrc) } { line.set(\amp, m[1]) } } { line !? { line.free; line = nil } } });
		this.addCommand("anom", "iiff", { arg m; anom !? { this.drop(anom); anom = nil }; if(m[4] > 0) { anom = Synth.new(\r4_anom, [\out, rb.(m[1]), \kind, m[2], \freq, m[3], \amp, m[4]], gSrc) } });
		// microphones
		this.addCommand("mic", "iiffss", { arg m; var i = m[1].asInteger.clip(1, slots) - 1;
			mics[i] !? { this.drop(mics[i]); mics[i] = nil };
			if(m[2] > 0) { mics[i] = Synth.new(\r4_mic, [\out, busMix, \lev, m[3], \bal, m[4], \kl, kLev.index + i] ++ micArgs.(m[2], m[5], m[6]), gMic, \addToTail) } { srv.sendMsg(\c_set, kLev.index + i, 0) } });
		this.addCommand("mic_lev", "ifff", { arg m; mics[m[1].asInteger.clip(1, slots) - 1] !? { arg s; s.set(\lev, m[2], \bal, m[3], \aim, m[4]) } });
		this.addCommand("matrix", "is", { arg m; var a = nums.(m[2]), s = mics[m[1].asInteger.clip(1, slots) - 1]; if(s.notNil and: { a.size >= 48 }) { s.set(\gl, a[0..15], \gr, a[16..31], \fc, this.coefs(a[32..47])) } });
		this.addCommand("mic_tone", "ffff", { arg m; mics.do({ arg s; s !? { s.set(\lo, m[1], \hi, m[2], \hiss, m[3], \agc, m[4]) } }) });
		// recorders
		this.addCommand("rec", "iifss", { arg m; var d = m[1].asInteger.clip(1, decks) - 1, sec = m[3].asFloat.clip(1, deckSecs);
			deck[d] !? { deck[d].free }; deckFrames[d] = (sec * srv.sampleRate).asInteger; deckBuf[d].zero;
			deck[d] = Synth.new(\r4_deck, [\buf, deckBuf[d], \dur, sec, \kl, kDeck.index + d] ++ micArgs.(m[2], m[4], m[5]), gMic, \addToTail); deck[d].onFree({ arg n; if(deck[d] === n) { deck[d] = nil; srv.sendMsg(\c_set, kDeck.index + d, 0) } }) });
		this.addCommand("rec_save", "ifs", { arg m; var d = m[1].asInteger.clip(1, decks) - 1; deck[d] !? { deck[d].free; deck[d] = nil };
			deckBuf[d].write(m[3].asString, "WAV", "int16", (m[2] * srv.sampleRate).asInteger.clip(64, deckBuf[d].numFrames), 0) });
		// playback
		this.addCommand("play", "sfff", { arg m; var tok = (tapeTok = tapeTok + 1); this.dropTape;
			Buffer.read(srv, m[1].asString, action: { arg b; if(tok == tapeTok) { tapeBuf = b; tape = Synth.new(\r4_tape, [\out, busMix, \buf, b, \rate, m[2], \amp, m[3], \pos, m[4], \t_seek, 1, \kp, kPos], gMic, \addToTail) } { b.free } }) });
		this.addCommand("play_set", "ff", { arg m; tape !? { tape.set(\rate, m[1], \amp, m[2]) } });
		this.addCommand("play_seek", "f", { arg m; tape !? { tape.set(\pos, m[1], \t_seek, 1) } });
		this.addCommand("play_stop", "i", { arg m; tapeTok = tapeTok + 1; this.dropTape });
		// output
		this.addCommand("level", "f", { arg m; out.set(\level, m[1]) });
		this.addCommand("probe", "fff", { arg m; out.set(\probe, m[1], \pf, m[2], \pq, m[3]) });
		this.addCommand("click", "i", { arg m; out.set(\t_click, 1) });
	}

	// a gate closed before the first control block would never be noticed
	drop { arg n; SystemClock.sched(0.03, { n.set(\gate, 0); nil }) }

	dropTape { var b = tapeBuf; tape !? { this.drop(tape); tape = nil }; tapeBuf = nil; b !? { SystemClock.sched(1, { b.free; nil }) } }

	coefs { arg a; ^a.collect({ arg f; exp(-2pi * f.clip(40, 12000) / 48000) }) }

	// several small numbers travel inside one poll value: five of them, four bits each
	addPolls {
		var srv = context.server, read, pack, db4;
		read = { arg key, bus, n; if(srv.hasShmInterface) { bus.getnSynchronous(n) } { bus.getn(n, { arg v; cache[key] = v }); cache[key] ? (0 ! n) } };
		db4 = { arg x, lo, st; ((max(x, 0.00001).ampdb - lo) / st).clip(0, 15).asInteger };
		pack = { arg a; var v = 0; a.reverseDo({ arg q; v = v * 16 + q }); v.asFloat };
		3.do({ arg k; this.addPoll(("r4_spec" ++ (k + 1)).asSymbol, { pack.(read.(\b, kBand, 15)[(k * 5)..(k * 5 + 4)].collect({ arg x; db4.(x, -78, 4) })) }) });
		this.addPoll(\r4_lev, { pack.(read.(\l, kLev, 5).collect({ arg x; db4.(x, -60, 3.6) })) });
		this.addPoll(\r4_deck, { pack.(read.(\d, kDeck, 2).collect({ arg x; db4.(x, -54, 3.4) })) });
		this.addPoll(\r4_pos, { read.(\p, kPos, 1)[0] });
	}

	free {
		[gSrc, gMic, gFx].do({ arg g; g.free });
		deckBuf.do(_.free); smp.do(_.free); tapeBuf !? { tapeBuf.free };
		[busRoom, busMono, busMix, kWorld, kDuck, kBand, kLev, kDeck, kPos].do(_.free);
	}
}
