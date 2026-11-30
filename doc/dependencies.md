# Dependencies and licences

| what | where it comes from | licence |
|---|---|---|
| code (Lua, SuperCollider, C, Python) | written for ROOM 404 | MIT, see [LICENSE](../LICENSE) |
| sounds, `data/sounds` | synthesized by [tools/sounds.py](../tools/sounds.py): no recordings, no sample libraries, no system voices | MIT |
| voices | a formant synthesizer written for this project (in `tools/sounds.py`) | MIT |
| pictures, `data/images` | rendered by [tools/render.c](../tools/render.c) from [tools/scenes.py](../tools/scenes.py) and [tools/bake.py](../tools/bake.py) | MIT |
| typefaces on the screen | a 3x5 face drawn for this project; a 5x7 face after the classic public domain terminal matrix | MIT / public domain |

**To run it**: a monome norns, norns shield or compatible, with a recent system (the script uses `screen.poke`, `poll`, `metro`, `util.scandir`). No grid, arc, MIDI, crow or network. SuperCollider: core UGens only, **sc3-plugins are not used**.

**To rebuild the resources** (nobody needs to): a C compiler, Python 3, numpy and scipy.

```
cd tools
python3 sounds.py ../data/sounds
cc -O3 -ffast-math -o render render.c -lm      # then render the scenes of scenes.py, 768x256, two states each
python3 bake.py <dir of .f32 files> ../data/images
```

The building, its staff, the manufacturer and every date are fictional.
