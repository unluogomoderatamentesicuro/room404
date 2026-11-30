# ROOM 404

*something may be happening in the room you are not listening to*

![ROOM 404](doc/img/cover.png)

**English** · [Italiano](#italiano)

**ROOM 404** is an acoustic surveillance system for [monome norns](https://monome.org/docs/norns/), found in an abandoned building. Nobody has switched it off since 14 November 1991.

Fifteen rooms have a microphone. Each has its own acoustics, its own background, its own habits and its own file. Doors open, pipes knock, a neon fails, somebody walks the corridor upstairs: what happens in one room is heard in the others through doors, walls, floors, ducts and pipes, or not at all. The system listens, logs, records on tape and points out what it cannot explain.

There is also an input number sixteen.

It is an installation to be listened to: not a game, nothing to win, no jump scares. It needs nothing but the norns: no grid, no MIDI, no samples of your own. It can be left running all night, and it behaves better when it is.

The illustrated manual: **[English](doc/manual_en.pdf)** · **[Italiano](doc/manuale_it.pdf)**

| | | |
|---|---|---|
| ![](doc/img/cam05.png) | ![](doc/img/map.png) | ![](doc/img/quad.png) |
| ![](doc/img/wall.png) | ![](doc/img/tape.png) | ![](doc/img/invest.png) |

## Install

From [maiden](http://norns.local), on the command line at the bottom:

```
;install https://github.com/unluogomoderatamentesicuro/room404
```

Then **SYSTEM > RESTART** (the script brings its own sound engine: do this after the first install and after every update) and choose **ROOM404** from **SELECT**. About 30 MB.

<details><summary><b>Installing by hand</b></summary>

Unzip `room404-norns.zip` and copy the folder `room404` into `dust/code`. From a Mac use Terminal, so that no hidden `._` files follow:

```
scp -r room404 we@norns.local:~/dust/code/
```

Then **SYSTEM > RESTART**.
</details>

Headphones are recommended. The script switches the norns reverb off (a parameter leaves it alone): every room has its own.

## Controls

**E1** chooses the screen. Hold **K1** and the operator's card shows what the other controls do there.

| screen | E2 | E3 | K2 | K3 |
|---|---|---|---|---|
| **BUILDING MAP** | room | building / upper / ground / basement | activity, sensors, paths | connect |
| **ROOM MONITOR** | room | pan camera and microphone | camera / scope / file | record on, off |
| **MULTI MONITOR** | channel | its room | four / sixteen | solo / connect |
| **EVENT LOG** | scroll | filter | printer / strip chart | play tape, or go to the room |
| **NIGHT MODE** | sensitivity | dwell time | night report | arm / disarm |
| **INVESTIGATION** | move to a room | tune the filter | next case | *hold:* identify |
| **PLAYBACK** | tape | speed, also backwards | keep · *hold:* erase | play / stop |
| **SYSTEM** | page | room, scroll | self test | test tone in the room |

| with **K1** held | |
|---|---|
| E1 | level |
| E2 | switcher: **HOLD** (stay), **TOUR** (change room regularly), **FOLLOW** (go where something happens) |
| K2 | bookmark this moment in the log |
| K3 | go to the room of the last alert |

More: [the screens](doc/screens.md) · [the sixteen rooms](doc/rooms.md) · [how it works](doc/engine.md) · [dependencies and licences](doc/dependencies.md)

## What happens

Nothing is sequenced. Every room has a mood that changes by itself (dormant, calm, restless, active) and chooses among what can happen there. The boiler, the ventilation, the mains and the weather have their own cycles. Some things move from room to room, and prefer the ones you are not in.

Forty-four kinds of event: hums, faulty neons, ventilation, pipes, doors, footsteps, knocks, creaks, interference, machines, distant synthetic voices, and sounds that resist classification. Eleven rare events wait for long, uninterrupted watches: the first after six minutes, the last after an hour and a quarter. One depends on the time of night.

The recorders start a second *before* a sound. The system has always been able to do that.

## What is kept

In `dust/data/room404`: the log, the settings, the state of the building, the files you have opened, the findings, the night reports. In `dust/audio/room404`: the tapes, as ordinary mono WAV files, ready for any other script.

## Parameters

activity · rare events · level · microphones (worn, standard, studio) · walls · rooms sounding at once · automatic recording · tapes kept · decks · tour dwell · arm night mode when idle · line in heard from 404 · norns reverb · keep screen awake · picture · power on sequence

## Requirements

monome norns, norns shield or compatible. Core SuperCollider only: **sc3-plugins are not needed**. Four monitors and two recorders are demanding: if the processor is short of breath the system itself lowers the number of rooms sounding at once.

Everything here, sounds, voices and pictures included, is synthesized from code in [`tools`](tools): no recordings, no sample libraries.

---

## Italiano

**ROOM 404** è un sistema di sorveglianza acustica per monome norns, trovato in un edificio abbandonato. Nessuno lo ha più spento dal 14 novembre 1991.

Quindici stanze hanno un microfono. Ognuna ha la sua acustica, il suo fondo, le sue abitudini e il suo fascicolo. Porte che si aprono, tubi che battono, un neon difettoso, qualcuno che cammina nel corridoio di sopra: quello che accade in una stanza si sente nelle altre attraverso porte, muri, solai, condotti e tubature, oppure non si sente affatto. Il sistema ascolta, annota, registra su nastro e segnala ciò che non sa spiegare.

Poi c'è un ingresso numero sedici.

È un'installazione da ascoltare: non è un gioco, non c'è niente da vincere, non ci sono spaventi improvvisi. Non serve altro che il norns. Si può lasciare acceso tutta la notte, e dà il meglio di sé proprio così.

**[Il manuale illustrato in italiano](doc/manuale_it.pdf)**

**Installazione.** Da maiden: `;install https://github.com/unluogomoderatamentesicuro/room404`, poi **SYSTEM > RESTART**, poi **SELECT > ROOM404**. Meglio in cuffia.

**Comandi.** **E1** sceglie la schermata. Tieni premuto **K1** e il tesserino dell'operatore mostra cosa fanno gli altri comandi in quel punto. Con **K1** premuto: E1 volume, E2 commutatore (HOLD resta, TOUR gira, FOLLOW segue gli eventi), K2 segnalibro nel registro, K3 va alla stanza dell'ultimo allarme.

| schermata | E2 | E3 | K2 | K3 |
|---|---|---|---|---|
| **BUILDING MAP** | stanza | edificio / piano alto / terra / interrato | attività, sensori, percorsi | collegati |
| **ROOM MONITOR** | stanza | muove telecamera e microfono | telecamera / oscilloscopio / fascicolo | registra |
| **MULTI MONITOR** | canale | la sua stanza | quattro / sedici | solo / collegati |
| **EVENT LOG** | scorri | filtro | stampante / diagramma | ascolta il nastro, o vai alla stanza |
| **NIGHT MODE** | sensibilità | permanenza | rapporto notturno | arma / disarma |
| **INVESTIGATION** | cambia stanza | accorda il filtro | caso successivo | *tieni:* identifica |
| **PLAYBACK** | nastro | velocità, anche all'indietro | conserva · *tieni:* cancella | ascolta / ferma |
| **SYSTEM** | pagina | stanza, scorri | autodiagnosi | tono di prova |

**Cosa resta.** In `dust/data/room404` registro, impostazioni, stato dell'edificio, fascicoli, conclusioni e rapporti; in `dust/audio/room404` i nastri, normali WAV mono.

MIT · un luogo moderatamente sicuro, 2026
