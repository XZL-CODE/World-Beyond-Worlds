# How this game is made

Godot 4.8, Forward+, GDScript only. Land, models and sound are made offline by Python in `tools/bake/` and packed into Godot
resources. No downloaded models, textures or sounds: everything is generated here (fonts excepted). Read `DESIGN.md` first.

## Where things are

| | |
|---|---|
| `core/` | the engine of the game: `main` (journey), `world` (base of every world), `sky`, `terrain`, `sea`, `scatter`, `grass`, `prop`, `mats` |
| `core/player/` | traveller, camera, figure (all people) |
| `core/play/` | things to do: lamps, beacons, vistas, peaks, folk, glimmers, hush, shades, updrafts, rings, boats … |
| `core/ui/` | everything drawn over the world |
| `worlds/<id>/` | `world.gd` (the place), `story.gd` (the people and what happens there, extends the place), `land.res` (its ground) |
| `creatures/` | wardens and animals |
| `props/` | packed models, `PropData` |
| `shaders/` | `lib/` is shared; `solid/<kind>.gdshader` one per material; `<world>_ground.gdshader` the ground of each world, `ground.gdshader` where a world names none |
| `text/` | every visible word, `["中文", "English"]` |
| `sound/`, `art/` | baked sounds, music; textures, fonts |
| `tools/` | `dev.sh` and the scripts it runs; `tools/bake/` the Python makers |

Autoloads: `Save Text Keys Game Sound Ui`. Read the head of each file in `core/`: the comments there are the contract.
`python3 tools/api.py [file.gd …]` prints all public calls with what they are for.

`World.of(id)` opens `story.gd` when a world has one and it compiles, else `world.gd`; `WBW_LAND=1` leaves the story out. World 1 has both in
`world.gd`. A model that does not exist yet shows as a grey box (`Prop.stand_in`), a creature as a paper bird (`Warden.of`), so that stories
and models can be made side by side; `python3 tools/bake/promises.py [world]` says what is still missing.

## Everyday commands

To work on it, the game needs Godot and nothing else. The scripts that make its things need Python 3 with four packages; those for the sounds also `ffmpeg`,
the one for the typefaces `fonttools`, `brotli` and `npm`. They are written for a Mac as well as for Linux. The packages get a folder of their own:

```bash
python3 -m venv .venv && source .venv/bin/activate && pip install numpy scipy numba pillow
```

```bash
tools/dev.sh import                                 # after adding a class_name script, texture or sound
tools/dev.sh check                                  # every script and shader loads, and no shader does what a Mac cannot
tools/tests.sh                                      # all tests that need no screen, 107 runs; tools/tests.sh sandfall: those of one world
python3 tools/bake/rocks.py                         # models  -> build/mesh/<name>.mesh
tools/dev.sh view out.png lighthouse --marks        # a look at build/mesh in two seconds, without the engine and without a queue
tools/dev.sh pack lighthouse mirror                 #         -> props/<name>.res
python3 tools/bake/isles.py && tools/dev.sh land isles
tools/dev.sh show out.png morning lighthouse        # four views of props or creatures (see tools/show.gd)
tools/dev.sh play outdir isles "at:village" "yaw:40" "shot:a" "go:observatory" "shot:b"   # plays the game (see tools/play.gd)
RES=320x180 tools/dev.sh play outdir isles survey   # triangles and draw calls as seen from every lamp, beacon and vista
RES=640x360 tools/dev.sh play outdir isles "cam:49,14,290,1,20,104,44" "to:30,9,262,1,16,104,44,4" "film:sea,4,15"   # four seconds as an mp4
tools/dev.sh head --fixed-fps 60 res://tools/play.tscn -- outdir isles "at:village" "pace:village"   # milliseconds for all but the drawing
godot --path . --fixed-fps 60 res://tools/play.tscn -- outdir isles fit tour   # on the machine one plays on: the picture size the game chooses
                                                    # there, and for every lamp, beacon and vista a picture and how long drawing it takes
python3 tools/bake/isles_plants.py sow              # plants World 1 anew without shaping its ground again (then: land isles)
tools/needs.sh                                      # what the worlds are drawn with -> core/needs.gd, see "Light and materials"; half an hour
RES=2560x1280 tools/dev.sh run --fixed-fps 60 res://tools/bake/title.tscn -- isles      # the picture that hangs on the title page at first
```

`tools/tests.sh` runs everything below that needs no screen, three at a time; on four cores all 107 runs take an hour and a half to two hours.
`tools/tests.sh list` tells what they are. The two that need a screen, `start` and `gaps`, are run by hand.

One by one, without a screen unless it says otherwise: `godot --headless --path . --fixed-fps 60 <scene> -- <arguments>`, exit code 0 when all is well:

| scene | what it does |
|---|---|
| `res://tests/story.tscn -- isles 14 [again] [round2] [clumsy] [keyboard]` | a bot that knows only what a newcomer sees plays a world to its end, in at most so many minutes of play; `round2` is the second time round the ring; `again` closes and reopens the game on the way. Riddles are solved in `tests/plays/<world>.gd`. An error of the engine or of a script on the way counts as a failure |
| … `-- isles 40 clumsy` | the same with a person's hands instead of a machine's: 0.2 s late, a mouse with a pace of its own that never rests quite on the mark, keys that are only down or up; with `keyboard`, no mouse at all. **Run this whenever something has to be hit, caught, ridden or landed on**: what only a perfect player can do passes every other test |
| … `-- isles 14 seed7 "do:…" "after:8:…"` | another roll of the dice: without it every run has nearly the same luck. **After a change to ways, goals or riddles play the world with ten of them**: what holds up one traveller in thirty shows in no other way. An expression before the first step (`world`, `player`, `game` …), or when the bot has played for eight seconds: puts it into a corner to see it get out |
| `res://tests/climb.tscn -- isles 24 2` | on the real land, to 24 steep places 6 to 40 m high (the last number throws the dice): walks up, pushes and has to reach the top or a good rest, never in the rock and never through the ground |
| `… -- isles peaks` | every peak of a world, by hand from the ground beneath it and from up to twelve sides, with a grip of level 1 and what one can do when that world opens: rests where one can stand, and has to be greeted at the top. With places (`peaks 249,-347`) it tries those instead, for finding new ones |
| `… -- hands` | what the hands can do, in an empty yard: air leaps, taking hold, leaps along the wall and off it, letting go, tired hands, overhangs, corners, edges, out of the water, and what must not be climbed (people, trunks, moving things) |
| `res://tests/ways.tscn -- isles` | the wisp's way: from the arrival to every beacon, lamp, person, thing and rising air, back, and from each to the next. It has to come near, take no step that nobody can take, and go through no wall. Then from 250 places at random, hollows and ledges too, back to the arrival and to a beacon, and never up a wall; and from the edges of bridges and the ground below them, beginning underfoot |
| `res://tests/passage.tscn -- isles` | the warden and the ride out of the world, until the next one is entered |
| `res://tests/back.tscn -- celadon` | somebody just carried into the next world turns round at once and goes back by the map: the way on must still be there |
| `res://tests/updates.tscn` | a newer version is found, fetched over a line that breaks, proved and put in the place of the old one; nothing that is not signed is believed; the page fits in both languages |
| `res://tests/map.tscn -- isles` | the map: every sign can be picked and leads there, marks are walked in their order, the small map keeps clear of the words in all four corners, and nobody leaves while somebody still waits |
| `res://tests/homecoming.tscn` | the ending: the oil goes back to Deng, and the next round begins |
| `res://tests/ring.tscn -- [first world]` | all six worlds, the ending and the start of the second round without closing the game, with the memory in use at every border; about half an hour |
| `res://tests/words.tscn` | every text key exists in both languages, every letter exists in the fonts, a journey survives saving |
| `res://tests/careless.tscn -- isles 4 7` | four minutes of a careless player, number seven: random keys, walking off in the middle of a talk, menus in mid-air, other worlds, back to the title. Asks all the time whether everything is in order; prints `ERROR` and `WRONG` lines |
| `res://tests/hands.tscn -- controls keys` | real key presses, mouse, trackpad and gamepad events, put in where the engine puts them; every other test sets the actions directly and would not notice a key that no longer reaches the game. `controls keys\|pad` tries the table of README.md line by line, another window in between included; `pages keys\|pad\|mouse` goes from the title through every page, every setting and back with one device alone |
| `res://tests/mote.tscn -- play 8` | eight mote worlds in a row, one inside the other; `keeps 3 as=isles` goes into every keepsake of that world, three deep: the very motes a player finds there; `lands 200` only makes that many lands and looks them over, `way isles` goes into a keepsake and out again; `clumsy=1` as above |
| `res://tests/size.tscn` | how large the world is drawn over an hour of play, on machines that are only numbers: slow, fast, warm, busy, saving power, disturbed by other programs. A Mac never says how long its graphics chip works, so those hours count most. `core/quality.gd` has to do well on computers nobody can try it on, so do not change it without this; a minute and a half |
| `XDG_DATA_HOME=$(mktemp -d) tools/dev.sh run res://tests/start.tscn -- isles` | with a screen: a first start, when the graphics chip has none of its programs yet. The page has to say how far it is, and nothing may be missing any more when the picture appears. Three minutes. **Run it for a world that got new things to see**, after `tools/needs.sh <world>`. `-- celadon new`: a new journey is chosen while Celadon is still being prepared; that world must not cost its programs after all, and the page "How to play", which opens by itself that first time, must wait until somebody presses a key. `-- isles new`: the same on the very first start. `-- isles settings`: somebody looks at the settings meanwhile, and longer than it takes; the paper has to wait |
| `RES=640x360 tools/dev.sh run --fixed-fps 60 res://tests/gaps.tscn -- inkcloud` | with a screen: does the sky show through a cliff? The land is drawn in squares, each as finely as it is near, and on steep ground their rims do not fit to a hair. Stands before forty walls on the borders between them, draws nothing but the ground in front of magenta and looks for magenta inside it. Two minutes a world. **Run it after a change to `core/terrain.gd` or to `vertex()` of a ground shader** |
| `timeout 400 godot --headless --path . res://tests/kiln.tscn -- new programs celadon` | the same without a screen, for every odd moment: jobs that only take their time stand in for the programs. New is chosen while another world is being got ready (`translating`, `programs`, `building`, `faster`) or while the size of its picture is being found (`size`), `travel`: from one world into the next, `ahead`: a small world is entered while others are being made ahead of time, `long`: one program takes twenty seconds. The window may never wait for one, and the line that fills may neither go back nor jump. Without `--fixed-fps`; a minute each, and only while the machine has little else to do: it counts real seconds. **Run all of them after a change to `core/kiln.gd` or `Main.open()`** |
| `timeout 60 godot … res://tests/leave.tscn -- menu` | closes the game while a lot is still being made in the background: it must be gone within seconds. Leave the game only with `Main.leave()`: a bare `quit()` can hang for ever in Godot 4.8 |

Once in a few hundred runs a test dies with `signal 11` in the sound thread, `/root: The caller thread can't call …` just before it, or
stands still for ever without using the processor: the engine keeps what that thread reads for two more frames, and in fast forward two
frames are over in a few thousandths of a second. Run it again. (While somebody plays it cannot happen: `Quality.FASTEST`.)

Godot does only so many jobs of low priority at once (`WorkerThreadPool`): left to itself a third of the number of cores, here seven
tenths of it (`project.godot`), two on a machine with four and seven on an M1 Pro, because the graphics chip's programs are such jobs. If
two of them got in each other's way, a small machine might never show it. To test for that, put a file `override.cfg` with the two lines
`[threading]` and `worker_pool/max_threads=10` into a copy of the project and run the tests in the copy.

Tests and tools keep what they save in memory (`core/save.gd`): running them never touches anybody's journey or settings.

There is no graphics card here: pictures are drawn in software. `dev.sh` lets two run at a time and the rest wait their turn.
Default size is 960×540 (`RES=640x360` is faster). The first picture of a run takes about a minute, each further one a few seconds:
ask for several at once. Work out shapes, proportions and colours with `view`, which has no queue, and come to `show` and `play` to
finish. Always look at your pictures with the Read tool and judge them like an art director. Write pictures and scratch files to
`$OUT`, never into the repository.

## Releases and updates

A release is one merge into `main`:

1. `python3 tools/release/release.py set 1.4.1` writes the version into `project.godot` and `export_presets.cfg`.
2. Say what is new in `tools/release/notes.md`, in Chinese and in English, for players, seven lines at most: the game shows this text.
3. `python3 tools/release/release.py check`, commit, merge.

Because `notes.md` has changed, `.github/workflows/release.yml` starts on GitHub: it exports both packages (`tools/release/build.sh`, which also works by
hand), runs `tests/updates.tscn`, signs, asks the game itself whether it would believe the result (`tools/release/believe.tscn`), uploads everything to a
draft and only then publishes it. If a step fails, the release stays a draft nobody else sees; mend it and start the workflow again under Actions → Release →
Run workflow. **What has been published is never changed**: the workflow leaves it alone, and a fault in it is mended by the next version, since the game
only ever goes to a higher one.

The signature needs two secrets in the settings of the repository, `TAURI_SIGNING_PRIVATE_KEY` and `TAURI_SIGNING_PRIVATE_KEY_PASSWORD`. It is the author's
minisign key, shared with other programs of theirs; the public half is `KEY` in `core/updates.gd`. With a new key the games out there believe nothing any
more and have to be replaced by hand.

How the game finds it (`core/updates.gd`, the page is `core/ui/pages/update.gd`): `releases/latest/download/latest.json` always leads to the newest published
release. In it lie the manifest as text, with version, notes, and address, size and SHA-256 of each package, and the signature over exactly that text
(`core/minisign.gd`; the engine knows neither Ed25519 nor BLAKE2b). So only the small manifest is checked with the slow signature in GDScript, and the packages
with the engine's own SHA-256. The package comes in pieces and goes on where it stopped. It is laid beside the game, and the two change names as the very last
thing in `Main.leave()`, because the engine reads from its package as long as it runs. On a Mac a small shell line waits until the game is gone and opens it
again; on Windows, where a running program can be renamed but not deleted, the next start takes the old file away. A game run from the source never
replaces anything.

## Working side by side

Several people build at once in the same folder.

- Change only the files you own. If you need something from a shared file, work around it and say so in your report.
- Keep your files loading at all times: write a whole working version, then improve it. If a run fails in a file that is not
  yours, wait a minute and try again.
- Do not touch git. Do not kill processes you did not start. Do not start watchers or servers.
- New scripts with `class_name` need `tools/dev.sh import` once.

## Conventions

- Metres, seconds, radians. +x east, +y up, +z south. Things face -z. A prop's origin is on the ground, in the middle, or where its
  comment says.
- Physics layers: 1 land, 2 props, 3 traveller, 4 shades.
- Code reads like the files that are there: short names, typed GDScript, `##` one-line doc comments saying what a thing is for,
  no dead code, no debug prints, no TODOs. Signals up, calls down.
- Every visible word goes through `Text.t("table.key")`. Never write Chinese or English into code or scenes.
- Ids used with `Game.note(kind, id)` never change: saves depend on them.
- Level-ups, menus and pages pause the tree. Timers of the play are `create_timer(x, false)`, so that they stop with it, and a loop that moves something awaits `World.frame()` (`World.frame(true)` for the physics), which does not come back before the world goes on.
- The same at 30 and at 120 pictures a second: a share of the way left is `1.0 - exp(-delta * k)`, never a fixed number, and what follows
  something in motion goes the way `Cam._after` does. What is moved in `_process` or by a tween switches physics interpolation off for
  itself; what moves in physics steps keeps it, or it would jerk on a quick screen.
- Keys are asked through `Keys.hit()` in play and `Keys.struck()` on pages: both leave a key that comes with Cmd to the system. One
  that comes with Ctrl counts, because many hold it to crouch.
- The two clocks of the shaders, `g_time` and `TIME`, begin anew after four hours (`Sky3D.ROUND`, `time_rollover_secs`). Later than that
  32 bits no longer tell one picture from the next.
- After an `await` the world, the traveller or the node itself may be gone: ask `is_instance_valid()` or `is_inside_tree()`.
- How the traveller stands is worked out anew in every step. A scene that wants them asleep or sitting sets `player.pose` and clears it.
- Help that is only needed once goes through `world.tip(id)` (text `story.tip.<id>`), a first lesson through `world.lesson(…)`.
- Randomness that shapes the world uses a fixed seed.
- Everything must survive leaving and re-entering a world: free what you make outside the tree (`RenderingServer`,
  `PhysicsServer3D` rids), disconnect from autoloads when leaving (nodes do that by themselves if you connect methods, not lambdas).

## Light and materials

`Sky3D` holds the hour (`Hours.make(name, changes)`) and gives it to all shaders as globals (`g_sun_dir`, `g_haze`, …). Built-in
ambient light and reflections are off: **a plain StandardMaterial3D looks black in shade**. Use `Mats.of(kind)`:

`wood stone rock plaster tile metal rope cloth paint paper bark leaf glow`

All include `shaders/lib/solid.gdshaderinc`: haze, hill shade, wet, snow, tide line, the Hush and the wave of colour come free.
Vertex colour rgb is the **square root** of the linear albedo, alpha is ambient occlusion; `CUSTOM0` = wear, glow, sway, phase. The
kit fills all of that in. Values per object (`instance uniform`) of all materials on one model lie in one row: `i_tint` 0, `i_lit` 1, `i_still` 2,
`i_low` 3; give your own a place of its own with `instance_index(n)`. For something new write your own shader and include `lib/air.gdshaderinc` + `lib/light.gdshaderinc` the
way `solid.gdshaderinc` does (`v_irr`, `v_rad`, `BASK`, FOG, `v_sun`, `v_trans`, `WBW_LIGHT`). Effects that glow by themselves can be
`unshaded` but should still fade with `haze_at`. White begins at about 4; no highlight may be brighter than 60 (`DAZZLE`): what enlarges the
picture on the chip cannot tell 4000 from endless.

Every shader costs time on a first start. The graphics chip's own compiler has to make its programs, half a second to a second for each
one that is lit, and the engine stands still for those it needs. The first version of the game did not open its first window for three and
a half minutes on a Mac for that reason. So:

- Kinds of material that are lit alike share one shader and tell it by a number what to be (`Mats.SHARED`, `u_kind`; animals: `Life.SMALL`).
  Before writing a new lit shader see whether one of them can take another kind. A shader that glows by itself (`unshaded`) is seven
  times smaller.
- Lit shaders have `ambient_light_disabled, specular_disabled` among their render modes and get the light of the sky from
  `shaders/lib/light.gdshaderinc`, which is the same formula as the engine's without the two thirds of it that this game never uses.
- `core/kiln.gd` has everything made before a world is shown, while the page says how far it is, and the small worlds and the next large
  one ahead of time, whenever the player rests. It knows what a world needs from `core/needs.gd`. After new things have been put into
  a world, `tools/needs.sh isles` plays it through and writes that list anew; what is missing there only means a jerk when it is
  first seen. `WBW_KILN=1 tools/dev.sh play out isles late` looks about from every lamp, beacon and vista and tells whether anything was.
  A view with `msaa_3d` of its own would need all programs once more: draw it larger instead.
- What Kiln draws is one corner with nothing but zeros in it, away from where the thing will be. A shader that looks something up in a list
  by what its vertices say (`u_trail[int(VERTEX.z)]`) has to keep that number inside the list with `clamp`: outside it reads whatever lies
  there, and the game may crash.
- Never call `RenderingServer.directional_soft_shadow_filter_set_quality()` while the game runs, nor its sisters for lamps and decals: even
  with the value that is set already the engine throws away every program there is and stands still until those in view are made again.
- On a Mac the app and `play.command` start the engine with `GODOT_MTL_SHADER_LOAD_STRATEGY=lazy`: otherwise it has 28 variants of every
  shader made, of which about five are ever used.
- `core/diary.gd` writes down every start in `user://start.txt`: each step, how long it took, the longest pause between two pictures, the
  programs asked for. If a start is slow on somebody's machine, that file is the first thing to look at.

What stands outside a world, `beyond.stand(prop, at, yaw, size)` puts there: large, hazy (`i_air`, how much of the haze lies before it),
without shadows. The water a world floats in, or the sand it stands on, is painted by the sky (`sky.outer`, `sky.sands`: how many metres
it lies under this world's own sea; `shaders/lib/outer.gdshaderinc`). What stands in that water gets its height as `i_water` and fades
below it; about what stands in the sand the wind drives dust (`giant_sand.gdshader`). Who passes by out there is a `Passer` (`core/play/passer.gd`):
the way, the haze at both ends, the first time and the pauses are the same for all; `worlds/<id>/passer.gd` says who it is. In World 1 it is
the ferry of World 2, the same model and the same rowing (`core/play/sculler.gd`), 230 times as large. To see it at once:
`"do:world.passer.come_by(4.8, 1.0, 300.0)"` (direction in radians from north, which way round, metres still to go). The tortoise of World 4 only
passes in the east: `come_near(1.0, 300.0)`, metres to where he stops. World 6 has the traveller's own shadow instead, `worlds/candlestar/bearer.gd`,
no `Passer` but with the same names: `come_at(0.7)`, the place on the paper in radians from north.

What is seen of a plant or rock and what throws its shadow are two meshes: shadows are drawn up to four times, so `Scatter` takes the
next simpler level for them. A view should stay below about 4 million triangles with its shadows (`cost:` tells). The dearest is the
bamboo wood round Celadon's temple with 6.3 million.

Plants set out with `Scatter.add(…)` and nothing to bump into (`solid` -1) part round the traveller's legs and bow when they stand
between the camera and the traveller. Trees do not: their leaves are cut open there, and close to the lens, by the material that the
finest level wears (`leaf_near` and the like, see `shaders/lib/open.gdshaderinc` and `Mats.near()`).

What is written over the picture is light with a dark edge. Where a world is blank paper it turns to ink: set `World.paper` (0 to 1;
above a half the interface changes over).

The game runs on Metal, which is stricter than the software renderer here: `pow()` of anything below zero is not a number there and shows
as black or white specks. Write `pow(max(x, 0.0), k)`, and `x * x` for squares; `dev.sh check` finds the rest.
`texture()`, `dFdx` and `fwidth` ask the neighbouring pixels: inside a condition that one pixel meets and the next does not, use `textureLod()`,
or see to it that the result counts for nothing where the condition ends.

Albedos are linear and stay between 0.02 and 0.8. Soft, slightly grey colours. Vermilion (0xC8321E) only for the traveller and
for things that matter.

## Models: `tools/bake/kit.py`

Numpy parts, joined into a `Model`. See `trees.py`, `rocks.py` for whole examples.

```python
from kit import *
m = Model("well")
m.add(cylinder(0.9, 0.7), "stone", C.stone, wear=1.0, solid=True)     # material, colour; wear means joints for stone and plaster
m.add(box(0.12, 2.2, 0.12).at(1, 1.1, 0), "wood", C.timber)
m.lamp("lamp", (0, 2.0, 0), ...)       # a light that comes on in the evening; "window" for one behind glass, "always" for a forge
m.mark("bucket", (0, 0.8, 0.9), 0)     # a named place other code can ask for
m.save()                               # build/mesh/well.mesh
```

Read kit.py for all shapes and their arguments. Silhouette first, then two or three sizes of detail; bevel big edges, vary
repeated parts a little, let things sag, lean and wear. Budgets: small prop 300–3 000 triangles, house 8–20 k, landmark up to
60 k (levels of detail are made for you). `solid=True` or `solid_box/cylinder/hull/mesh` for what can be bumped into or walked on;
stairs get a ramp.

## Budgets (MacBook Pro M1 Pro, 60 fps at about 1800 × 1169 upscaled)

About 2.5 M triangles and 1 500 draw calls in view, under 40 lights near the camera (none with shadows but the sun; what they cost is
how often they cover the picture, so keep `reach` short), under 4 000 particles, under 3 ms of script a frame. No per-frame allocation
in loops over many things; use MultiMesh or RenderingServer for crowds. No more than 4 textures of your own in one shader. The renderer
is Metal: no `#extension`, no arrays of samplers.

## Two faults that took long to be seen

- With `world_vertex_coords`, `VERTEX` in `vertex()` is already a place in the world. What the shape of a mesh is to tell the shader
  (round where, how far along) belongs in UV, UV2 or COLOR: read from `VERTEX` it is right at the origin and hundreds of metres wide
  elsewhere.
- The sky is a ball of `Sky3D.DOME` metres round the eye. What stands farther off than that, seen from any place one can reach, is
  cut to pieces by it.

## Worlds inside things, and the ways between them

| class | what it does |
|---|---|
| `World.cradle()` | returns `{world, prop, at, yaw, size, inside, radius, ball, reach}`: which finished world hangs or stands here, in which thing. The world base puts both down, opens with a slow pull-back from it (`arrive()`) and lets one step back into it |
| `World.landmarks()` | the few props that make this world known when it is seen from outside, `[[prop, place, yaw, size], …]`; a y of `INF` is on the ground. `few(list, plants, every, size)` adds some of what grows there |
| `World.small()`, `seen_from_above()` | how it is drawn when it can be held: its skin and what that needs, how tall, how fine; its colour at a place. Inkcloud Heights stays a painting (`shaders/tiny_painted.gdshader`) |
| `Tiny` | a whole world made small: its land, landmarks, and a spark for every lamp and beacon that burns |
| `Pane` | the skin of a world (glass or paper): cracks and gives way with `await shatter()` |
| `Puffs` | clouds to fly through, along a curve |
| `World.chase()` | a camera travelling with a warden; `World.own_eyes(warden, seconds)` gives the lens to the traveller for a while of the ride; `World.view(eye, target)` makes a camera's place |
| `player.cam` | `shot(from, to, seconds, lens)` is a moving picture, `release()` gives the camera back. A flight that starts where the lens is, or goes back to it, cuts by itself when a wall or a pillar lies on the way. `face(at)` only turns the traveller's own camera to something and leaves it in their hands |
| `Trace` | records the traveller's first minute, and plays it back at the very end |
| `world.way` | where one can walk: the wisp's way and the bot's. It knows the ground, the paths and what stands about; tell it what one walks on above the land with `way.bridge(from, to, half_width, cliff)`. Where its map knows no way out of a cleft, it searches the land itself, a metre at a time |
| `Beast` | an animal as a person: `folk("laotuo", {beast = "camel_lying", size = 1.4}, at, yaw)`, a puppet of `<name>`, `<name>_head`, `<name>_tail` |

## Houses one can enter

A house is several models: `<name>` from outside (hollow, with a real opening), `<name>_door`, `_door_b`, `_door_2` … its leaves, and `<name>_in`,
the room. `tools/bake/home.py` makes them together, `furniture.py` and `trifles.py` hold what stands about in them. `World.put` makes a `Room`
(`core/play/room.gd`) by itself where a `<name>_in` exists. The room is drawn only while a door is open or somebody is inside, so it costs nothing
from afar.

| mark in the room | does |
|---|---|
| `look_1`, `look_2` … | says `home.<name>.1` … from `text/home.gd` |
| `seat_1`, `bed_1` | sit, sleep |
| `play_1_bell` | plays that sound |

A world adds more with `rooms.<id>.does("look_5", callable)`. Doors are marked `smooth`: nobody climbs what is marked so, and nobody climbs anything
indoors. Keep a room below 60 000 triangles, and try it with `tests/rooms.tscn`, which walks to every mark, through every door and along every wall.

## Models and marks others rely on

| prop | marks | notes |
|---|---|---|
| `stone_lamp` | `flame` | 1.5 m stone lantern, one per rest place |
| `beacon` | `flame` | great iron and stone brazier, 2.2 m |
| `skiff` | `seat`, `lantern` | 4.6 m boat, floats with its waterline at y 0 |
| `jetty` | `end` | 20 m from the origin (shore) to +z, deck 1.15 m above the water |
| `bottle`, `shell`, `teacup`, `music_box` | `inside` | keepsakes, 0.7 m tall, on a small stone |
| `glass_float` | | radius 1, in its rope net |

## Sounds

`Sound.play(name, at)`; `Sound.note(name, degree, at)` plays a tuned one on the world's scale; `Sound.loop`, `Sound.ambience`,
`Sound.music`. `x4` means four variants, `_1` to `_4`.

- steps x4: `step_grass step_path step_sand step_rock step_wood step_snow step_water`
- traveller: `jump x2`, `land x2`, `leap`, `dash`, `umbrella_open`, `umbrella_close`, `glide` (loop), `swim x3`, `splash`, `pulse`,
  `pulse_big`, `charge`, `hurt`, `faint`, `wake`, `gale`, `fly`
- things: `lamp_kindle`, `beacon_open`, `beacon_kindle`, `vista`, `pickup`, `keepsake_in`, `keepsake_out`, `bounce`, `updraft` (loop),
  `boat_creak x3`, `boat_water` (loop), `stone_turn`, `lever`, `sluice`, `gears` (loop), `door`, `ice_crack`, `ring_all`
- silence: `hush` (loop), `shade_notice x2`, `shade_lunge`, `shade_hit`, `shade_gone x2`, `hush_clear`
- rewards: `level`, `boon`, `ability`, `favour`
- screen: `ui_move`, `ui_pick`, `ui_back`, `ui_open`, `ui_page`, `talk x6`
- tuned: `n_glimmer`, `n_bell`, `n_chime`, `n_pluck`, `n_glass`, `n_drum`
- ambience loops: `waves wind wind_high leaves rain river waterfall crickets cicadas night_birds fire snowfall sandfall clockwork stars cave`
- creatures: `gull x3`, `whale x2`, `crane x2`, `manta x2`, `moth x2`, `dragon x2`, `peng`, `buffalo`, `camel`, `fox`, `monkey`, `songbird x4`, `giant_oar x3`, `giant_step x3`, `giant_knock`, `giant_tread x3`, `giant_paper`, `giant_bell x2`, `giant_snow x4`, `giant_giggle`
- passages: `glass_ring`, `glass_break`, `paper`, `ascent_rise`, `thunder x2`
- music: `title isles celadon sandfall clockmoon inkcloud candlestar mote ascent warden`

`Sound.dip(db, seconds)` lets the music step back, `Sound.still()` stops every loop when a world is left. Made by `tools/bake/sound.py`,
`sound_air.py`, `music.py`; `sound_look.py` draws and measures them. The great moments are timed: `ascent` opens its bright chord at 40.0 s,
`glass_break` gives way at 0.46 s.
