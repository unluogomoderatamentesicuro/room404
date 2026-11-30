# How it works

| file | |
|---|---|
| `room404.lua` | the script: parameters, time, hands |
| `lib/building.lua` | rooms, doors, walls, floors, ducts, pipes; how sound finds its way |
| `lib/sim.lua` | moods, presences, weather, machines, rare events, anomalies |
| `lib/events.lua` | the catalogue of everything that can be heard happening |
| `lib/dossier.lua` | the files of the rooms, the findings |
| `lib/audio.lua` | microphones, beds, recorders; asks the engine only for what can be heard |
| `lib/store.lua` | log, tapes, everything that survives switching off |
| `lib/gfx.lua` | a software frame buffer, two typefaces, three-layer pictures |
| `lib/ui.lua`, `lib/pages/` | the screens |
| `lib/Engine_Room404.sc` | the sound engine |
| `data/sounds`, `data/images` | 139 sounds, 102 pictures |
| `tools/` | the programs that made them |

## Propagation

Rooms are nodes; doors, walls, slabs, ducts and pipes are edges with a loss in dB and a cutoff in Hz (walls and slabs are derived from the plan). When a microphone opens, Dijkstra finds the least lossy path to every other room: gain, low-pass and pan of sixteen inputs follow. Doors and the position of Room 404 change the graph while it sounds.

| | loss | cutoff |
|---|---|---|
| open door | 8 dB | 6000 Hz |
| closed door | 21 dB | 700 Hz |
| duct | 17 dB | 1500 Hz |
| pipe | 19 dB | 750 Hz |
| wall | 27 dB | 420 Hz |
| slab | 29 dB | 230 Hz |
| Room 404 | 14 dB | 1700 Hz |

## Engine

Sixteen stereo room buses. Sources play only into their room. Up to four monitors and two recorders each run the sixteen-way matrix, early reflections, a four-line feedback delay network with the room's size, reverberation and damping, two modes, the microphone's own band and noise, and a slow automatic gain. One tape player, one narrow-band probe, one limiter. Polls carry five four-bit levels per value. Core UGens only.

Only the rooms that some open microphone can hear are synthesized, loudest first, up to *rooms sounding at once*. Above 78% of processor load the limit lowers itself, and rises again below 58%.

## Data

`dust/data/room404/log.txt`: one tab-separated line per event: number, date, time, room, class, label, confidence, flag (`A` anomaly, `R` rare), tape, quarter-hour slot. `state.data`: everything else, written with `tab.save`. `dust/audio/room404/R4_nnnn_rr.wav`: tape *nnnn*, recorded in room *rr*.

## Adding to it

A new event is one line in `lib/events.lua`: a label, a class and a function that places sounds in time. Give it a weight in the `ev` table of the rooms where it may happen. A new sound is a WAV in `data/sounds`: files that differ only in their final number are variants of one another.
