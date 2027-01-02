# What happens in worlds 2 to 6

World 1 (`worlds/isles/world.gd`, `text/isles.gd`, `tests/plays/isles.gd`) is the worked example. This page is the contract between the
people who make the models, the great creatures and the stories: the names and marks here are the names and marks in the files.

## How every world runs

1. **Arrival.** The picture opens close over the world one has just left, tiny inside its thing (`cradle()`), and draws back until the
   traveller stands beside it (`World.arrive()`, already made). The first lamp is within 30 m and in sight.
2. **One person near the first lamp** has the first small concern, and gives the **new ability** within three minutes. A lesson card
   teaches the key (`lesson(...)`), at a spot where it is needed at once.
3. **Three beacons in any order.** Each teaches its rule in a harmless first step, then asks for it properly, then lets one enjoy it.
   Nothing can be failed for good; trying again takes seconds. The goal line always says the very next thing to do.
4. **Folk** have small concerns of their own that lead to a corner one would have missed. Vistas, keepsakes and glimmers reward looking
   round. A few glimmers always hang where the new ability is needed.
5. **Somebody of the next world** passes by outside soon after the first lamp burns, and every few minutes from then on (`world.passer`,
   `<world>.toast.passer` the first time one has them before one's eyes). Two worlds wait a little: World 1 until one has the umbrella, World 2
   until one is over the lake (`_may_come()`). One or two people have something to say about it, `<world>.<id>.seen.1`: the first thing in
   their small talk as soon as the giant has gone by, and never before. Whoever it was tells of the small thing they walked past in their own world, among their ordinary lines (`idle`).
6. **The warden** wakes when all three beacons burn and everybody in the world has been helped (`World.may_leave()`; from the second round on the
   beacons are enough), waits at a place that is easy to reach, and carries the traveller out through the
   sky: `await break_out(curve, pane, shots, ["<world>.up.1", "<world>.up.2"], "<next>")`. The two lines `up.1`, `up.2` are read on the way;
   then `<next>.rise.1`, `<next>.rise.2` on blank paper while the next world loads. Before that the traveller is asked whether to go (`set_off()`).
7. **Who waits** is what the goal line turns to when the beacons burn: the world's `request(who)` says what there is to do next for that person.

## The one who went before

Chu, the keeper in world 6, carried a lantern out of world 1 when Deng was eight. The oil for the village lamp was borrowed from her, and Chu
said they would be right back. Days go faster the further in one is: Deng is old by now, while the ferrywoman of world 2 has waited thirty years for her fare. Nobody tells this at once:

- Deng says that the three fires were not enough then either: somebody on the island was still waiting. That is the rule of every world.
- One person in each world remembers somebody with a lantern (`weiniang.there.4`, `shasha.after.3`, `geng.thanks.4`, `diandian.thanks.4`,
  `diniang.after.3`), each in passing.
- When everybody in one of the worlds 1 to 5 has been helped, the traveller is handed a note of Chu's (`<world>.note.*`, kept as `note/chu`, read again in the
  nest). They grow shorter of certainty: first "right back", then "a day or two", then "more than two, anyway",
  then the comfort that the clock has stopped, and last that it had not.
- Chu fills the borrowed flask and gives it to the traveller (`item.oil`). At the homecoming it goes back to Deng before the round closes.

Lamps stand at `lamp_1` … `lamp_12` of the land. Each has a name on the map: `<world>.lamp.<id>`. Hush places: 4 or 5 a world, 3 to 7 shades each; strength 1, 1, 2, 2, 3 in worlds 2 to 6. At least one
lies across the way to every beacon, never on the way to the first person.

The story of a world is `worlds/<world>/story.gd`, which extends the place (`worlds/<world>/world.gd`). `text/<world>.gd` belongs to it and
also holds its two arrival lines `rise.1`, `rise.2`, which are read on blank paper while it loads.

The game can be closed at any moment. Whatever has been reached is kept with `Game.note("story", "<world>.<step>")` (or by the lamps, beacons,
hush places, pickups and folk themselves) and `lay()` puts everything where it then belongs: water that ran stays, slabs that fell are back.

**Animals who talk or matter** are folk with a `beast` in their look (`core/player/beast.gd`): a puppet of up to three props. The body
`<name>` has a mark `neck` and, if it wags, a mark `tail`; `<name>_head` has its origin in the neck joint and looks to -z, with a mark
`eyes` between the eyes; `<name>_tail` has its origin at the root and points to +z. Another pose is another body (`buffalo_up`) that uses
the same head (`buffalo_head`). It breathes, looks at whoever comes, nods as it talks. All animals below are made this way.

The words: spare, warm, a little dry; two or three short lines a turn; no lectures, no prophecy, no exclamation marks. Chinese and
English are both originals. The strange size of things slips in sideways. A few lines are given below to set each voice; write the rest.

---

## W2 `celadon` 青釉谷 Celadon Valley, a landscape in a tray

*What they know: the hills ring when tapped. The rain tastes of clay. Nobody has ever walked over the rim.*

**Cradle:** `glass_float` (radius 1 with its net) hung from `float_post` at the end of the landing, size 0.75, the isles inside.

| who | where | look and concern |
|---|---|---|
| 苇娘 Weiniang, ferrywoman | `ferry_a`; her boat `ferry` | reed hat, green robe, a long oar. Has rowed since before the lake had a name. Gives the **crane feather** (ability `leap2`): "鹤落下来的。她走的那天，钟也不响了。 / The crane dropped it. The day she left, the bells went quiet too." Rows you across to `ferry_b` whenever asked. Her elder sister went on ahead "to where the lights go" (world 6). |
| 茶伯 Chabo, tea-grower | `tea` | straw hat, blue apron, 60s. The tea has lost its smell. Clear the hush on his hill, then he pours a cup: a glimmering **teacup** keepsake stands in his pavilion. |
| 阿牛 Aniu and the buffalo | near `sluice_3` | a boy of ten. The buffalo 大福 Dafu lies on the sluice path and will not move; it wants three lotus (`lotus` pickups), which open in the third terrace as soon as it has water. It then gets up, and gives you a look. |
| 一声 Yisheng, bell monk | `temple` | bald, grey robe, 40s. Speaks in single sentences. "钟不是我敲的。我只是数。 / I don't ring them. I only count." |
| 素 Su, porcelain-mender | `mender` | grey hair in a bun, fine brushes behind the ear. Mends the sky: five **shards of glaze** (`glaze_shard`) have fallen at the far edges (rim, `falls`, tops of hills). When all are back she taps a mountain with a knuckle, and it rings. "你听，是空的。 / Hear that? Hollow." |

**Beacons**
- `mill` **The water mill.** The terraces are dry. Four sluices (`sluice_1` highest … `sluice_4`): turn the wheel of each, from the top down;
  opening one lets the water run one terrace further, visibly (`fill_terraces(k)`), and lights the marker of the next. A lower one opened
  too early only gives a gurgle and a line. The last runs down the flume and turns the great wheel; the beacon opens. Hush at `terrace_3`.
- `temple` **The five bells.** The wind plays a phrase on five hanging bronze bells (they swing and glow); play it back by standing at a
  bell and using it, or by a pulse beside it. Three rounds: 3, 4, 5 notes. A wrong note: the wind sighs and plays the phrase again. It can
  be heard and seen, so nobody needs a musical ear. Hush in the bamboo below the temple.
- `cloud` **The Cloud Terrace.** From `cloud_foot` to `cloud_top` up the tallest pinnacle: ledges, cloud-pads (`cloud_pad`, bounces) and
  rising mist, laid out for leap upon leap in the air. (Whoever climbs the rock itself with their hands gets there, too.) Falling only costs the last part: glide back to the ledge, or take the mist up again.

**Vistas** `vista_a` tea hill to the lake; `vista_b` terraces; `vista_c` behind the falls. **Keepsakes** teacup (tea), shell (north shore),
bottle (mender's shelf), music_box (temple loft).
**Peaks** islet, hump, tooth (the lake's tooth), pillar, east (the hard one, 105 m).

**Warden** `Crane` 鹤, red-crowned, wings 26 m across. When the third beacon burns, all bells ring at once and she comes down out of the
mist onto the lake shore at `ferry_b`, walks two steps, folds. Up along the lake, through the pinnacles, round the Cloud Terrace, then over
the glazed rim: no glass here, only a wall of green glaze sinking away beneath, and beyond it warm wind and sand. White.

**Models** (`tools/bake/celadon_props.py`): `float_post` (a leaning post with an iron hook; mark `hook`), `landing` (stone and plank landing
12 m, marks `end`, `lamp`, `boat`), `ferry` (long flat boat with a reed roof; marks `seat`, `stand`, `lantern`, `pin`), `ferry_oar` (turns on that pin; marks `hold`, `hold2`), `bamboo_house_a`,
`bamboo_house_b` (raised on posts, thatch, lit paper windows; marks `door`, `porch`), `mill` (house over the stream with a wheel 7 m
across as its own prop `mill_wheel`, axis x, mark `axle` on the mill; marks `door`, `beacon`), `sluice` (stone cheeks, wooden gate as
own prop `sluice_gate`, hand wheel `sluice_wheel`; marks `gate`, `wheel`), `flume` (wooden water channel, 6 m pieces), `temple` (bell hall
of dark bamboo on a stone base, open sides, sweeping roof; marks `bell_1` … `bell_5`, `beacon`, `loft`, `seat`), `bronze_bell` (1.2 m, hangs
from its origin), `moon_gate`, `tea_pavilion` (marks `table`, `seat`), `mender_house` (open workshop, shelves of blue and white; marks
`bench`, `shelf`, `door`), `buffalo` (lying; and `buffalo_up` standing; `buffalo_head`, `buffalo_tail`), `lotus` (one flower to carry), `glaze_shard` (a palm-sized
sherd of crackled glaze), `cloud_pad` (a round pad of cloud and pine, 3 m), `cloud_terrace` (a stone platform with a rail and a
one-legged table; marks `beacon`, `seat`), `scarecrow`, `fish_trap`.
Beyond the rim, on the desert 200 m below the lake, stand the land's own `celadon_colonnade` and the `ruin_arch` and palms of W3. One
sees that sand from the heights, and at the end from the crane's back, when it flies out over the rim. In the south-west lies one of
W3's stone faces: from the valley floor a round hill like any other, from the Cloud Terrace somebody asleep.
Behind all of these Tuoling's caravan of W3 goes by (`passer.gd`, 480 times its size, 350 when one is high up): `camel` with `camel_head`, `camel_tail`, `camel_bell`, last in the
row `camel_young` (the same without its load, marks `neck`, `tail`, `bell`), and `hand_lantern`. `giant_walker.gdshader` bends hip, knee and neck
of the standing models, and `outer_sand()` lays their shadows on the sand. The young one turns its head to the valley as it passes.

---

## W3 `sandfall` 坠沙原 The Sandfall, in an hourglass

*What they know: the sand has always fallen. The dune was lower in grandmother's day. One day, they say, it turns over.*

**Cradle:** `tray` (a celadon penjing tray on a carved stone table, land mark `land`), size so the tray is 2.2 m long; the valley inside.

| who | where | look and concern |
|---|---|---|
| 沙沙 Shasha, map-drawer, eight | by the first lamp | big scarf, two buns, a stick. Draws maps in the sand that the wind rubs out. "画得快就行。 / You only have to be quick." Gives the **ankle thread** (ability `dash`). Wants her map to stay: three flat stones (`map_stone`) from three far places. |
| 驼铃 Tuoling, caravan leader | `oasis` | grey beard, layered robes. The lead camel will not go without its bell; the bell lies where the arch's shadow ends (`arch`). |
| 老驼 the old camel | beside Tuoling | has opinions, and talks when nobody else is near. "人总说沙在落。没人说沙在等。 / People say the sand is falling. No one says it is waiting." |
| 掘井人 Old Jing, well-digger | `well` | bald, dusty, cheerful, only half of him out of the ground. Has dug for forty years; at the bottom one hears frogs (world 2). Wants his bucket back from the stone heads (`heads`). |
| 琉 Liu, glass-blower | `glassblower` | leather apron, goggles pushed up, 30s. Knows what the sky is, because she makes small ones. A **bottle** keepsake cools on her shelf. |

**Beacons**
- `sundial` **The sundial court.** Turning the great bronze ring **moves the sun**: the whole world's light swings round and the shadow of
  the tall gnomon runs over twelve carved signs. The plinth says which three to touch, in a short rhyme; each lights when the shadow rests
  on it. The first is where the shadow already nearly lies. Hush at the court's gate.
- `ember` **The ember road.** From `ember_start` take a live coal and carry it by five shelters (`ember_1` … `ember_5`) to `ember_end`.
  Every nine seconds a gust comes, seen as a wall of sand and heard before it is felt: in the open it eats at the coal, behind a shelter
  not. At each shelter a brazier makes the coal whole and is where one starts again. Dash is the friend. Then the coal lights the beacon.
- `canyon` **The red canyon.** From `canyon_in` by `canyon_1` … `canyon_6` to `canyon_end`: slabs of stone that sink one second after they
  are stepped on, gaps to dash across, fallen columns to run along. Every stretch ends on firm rock; falling puts one back there.

**Vistas** a (oasis), b (canyon rim), c (north slope), d (before the sundial: it and the clock in the sky side by side). **Keepsakes** bottle (Liu), hand_drum (dune top), shell (basin), teacup (hall).
**The top of the dune** is not needed for anything: it has the best view, a bell and a keepsake, because everyone will climb it.
**Peaks** dune, needle, table, horn, roof.

**Warden** `Manta` 沙鳐, 24 m across, swims in sand as in water. It rises in `manta_basin` in a fountain of sand and lies there with its wing
tips breathing. Twice round the great dune through the crests, a leap over the arch, then up along the falling thread of sand, spiralling,
into the neck of the glass: narrower, brighter, and through (`Pane`, glass, breaking at the music's 40th second).

**Models** (`sandfall_props.py`): `tray` (marks `land`), `stone_table`, `ruin_court` (the walled courtyard of the arrival; mark `table`),
`ruin_column` (plus `ruin_column_broken`, `ruin_column_fallen` 12 m long), `ruin_arch`, `ruin_hall` (marks `beacon`, `altar`), `stone_head`
(7 m, half buried, calm face), `tent_a`, `tent_b` (dark cloth, carpets; marks `door`, `seat`), `camel` (standing), `camel_lying`, `camel_head`, `camel_tail`,
`camel_bell`, `sundial_floor` (court 18 m across with twelve signs; marks `gnomon`, `sign_1` … `sign_12`, `plinth`, `beacon`),
`sundial_gnomon` (9 m needle), `sundial_ring` (bronze ring with grips), `shelter` (a leaning wall and a brazier; marks `brazier`, `lee`),
`coal` (glowing, in a clay cup), `canyon_slab` (3.2 × 2.4 m, flat top at y 0), `glass_kiln` (domed kiln with a glow; marks `door`, `shelf`),
`glass_rack`, `well_dig` (shaft with a tripod and spoil heap; marks `inside`, `rope`), `bucket_old`, `map_stone`, `hand_drum`, `carpet`,
`oasis_house` (marks `door`, `roof`). Beyond the glass (`sandfall_passers.py`, `worlds/sandfall/passer.gd`): `hourglass_post` (the posts of World 4's
`hourglass`, in its measure, 1500 times as large), `rabbit_hand` (the rabbit lantern without its wheels, to carry; mark `flame`), `rabbit_stick` (mark `end`).
`clock_house` of World 4 stands there too, at its true size (`worlds/sandfall/clock.gd`, which also holds the places of house and hourglass for World 4).
`brass_pillar` and `globe_window` (a great dark window frame with snow behind) are made and stand nowhere.

---

## W4 `clockmoon` 钟月岭 Clockmoon Ridge, in a snow globe

*What they know: it has been five to twelve for as long as anyone remembers. Now and then the snow falls upward: somebody has picked us up, they say.*

**Cradle:** `hourglass` (1.7 m tall, brass and dark wood, marks `land` in the lower bulb, `neck`) on the clock-maker's terrace, with a thread of
sand that really falls; the desert inside.

| who | where | look and concern |
|---|---|---|
| 更 Geng, clock-maker | `clock_house` | thin, white brows, magnifier on the forehead, waistcoat full of tools. Can mend anything but the moon. Sets a **burning-lens** into your lantern (ability `melt`: a charged pulse melts ice and lights what is frozen). "月亮不是坏了，是没人催它。 / The moon isn't broken. Nobody has hurried it, that's all." |
| 小寒 Xiaohan, 大寒 Dahan, 立春 Lichun | `square` | three snow children with rabbit lanterns, named after the last days of winter. Lichun is always late. Their game is the lantern chase. |
| 泉猴 the macaque | `springs` | in the hot water, a folded towel on its head. Says nothing; draws in the snow. Wants a persimmon (one still hangs by the fox's door). Lets you sit in the spring: flames full, and a view. |
| 阿橇 Aqiao, post-carrier, and 踏雪 Taxue the dog | `sledge_top` | fur hat, big bag. Letters for people in other worlds. A sledge ride from `sledge_top` to `sledge_end` along the line `sledge`, with rings. Give her a letter found in the ice. |
| 狐 the fox | `fox` | a small shop in a hollow tree. Trades: tells you one true thing for ten glimmers' worth of light you will gather anyway. |

**Beacons** (each one lit moves the moon's hands: `turn_hands`; at the third, twelve strikes and dawn comes)
- `lake` **Five chimes under ice.** They stand frozen on the lake (`chime_1` … `chime_5`). A charged pulse melts one free and it sounds. Free
  them from the lowest note to the highest; the bell tower plays the five notes when asked. One out of turn freezes over again, gently.
- `gears` **The gear slope.** Great brass wheels half in the snow (`gears_1` … `gears_6`, `gears_top`): the works stand still until their ice is
  melted; then they turn, and one rides and jumps them up to the top. Standing on a wheel carries you round with it.
- `lantern` **The runaway light.** On `square` the children let a rabbit lantern go: it bounds over the roofs (`roof_run_a`, `roof_run_b`,
  walls, washing lines). Touch it three times; each time it runs further, and waits when you fall behind.

**Vistas** a (ridge), b (icefall), c (east). **Keepsakes** snow_shaker (Geng), music_box (bell tower), teacup (spring), bottle (icefall).
**Peaks** tor, west, comb, wall, last (the hard one).

**Warden** `Moth` 月蛾, wings 20 m, pale as the moon with ink eyes on the wings. All the while a cocoon has hung in the red plum at
`moth_tree`; at the stroke of twelve it opens, slowly. Over the lit village, over the lake with its reflection beneath, up towards the
clock face until the hands are as large as bridges, past it, and the glass of the globe. Snow flies upward. Break at 40 s.

**Models** (`clockmoon_props.py`): `hourglass` (marks `land`, `neck`, `sand`), `clock_terrace` (stone terrace with rail; marks `stand`, `lamp`),
`clock_house` (round tower house with a great clock and gears showing; marks `door`, `bench`), `snow_house_a`, `snow_house_b`,
`snow_house_c` (steep roofs one can run along, deep snow, lit paper windows; marks `door`, `ridge_a`, `ridge_b`), `bell_tower`
(marks `bell`, `rope`, `top`), `chime` (bronze bar chime on a frame, 1.6 m), `chime_ice` (the ice round it), `gear_big` (9 m across, axis y,
teeth, flat enough to stand on), `gear_mid` (6 m), `gear_wall` (standing, axis z), `gear_axle`, `works_top` (platform with a lever; marks
`beacon`, `lever`), `sledge` (marks `seat`), `dog` (sitting; and `dog_run`; `dog_head`, `dog_tail`), `snow_child_base` is not needed (children are Figures),
`rabbit_lantern`, `macaque` (in the pose of sitting in water; `macaque_head` with the towel), `fox` (sitting upright, scarf; `fox_head`, `fox_tail`), `fox_shop` (hollow tree with a door, marks `door`,
`sign`), `persimmon`, `spring_bath` (stone rim, bamboo spout; mark `seat`), `cocoon` (3 m, hangs from its origin), `letter_ice`, `snowman`,
`stone_lantern_snow`, `rope_line` (paper lanterns on a line, 12 m), `snow_shaker` (a tiny globe). Beyond the glass: `desk_giant` (edge of a
desk with a brush rest and an ink stone), `desk_long` (its long side, in the east), `scroll_giant` (a hanging scroll with ink hills, lit by a
lamp at night: the world to come). On the long side walks 砚龟 Yangui of World 5 (`passer.gd`, 400 times his size): `tortoise_walking` (marks
`neck`, `tail`), `tortoise_walking_neck`, `_skull`, `_arm`, `_shin`, `_foot`, `_rod` (mark `end`, where his lantern hangs), all made by
`tortoise_walking.py` from the very shapes of `inkcloud_props.py`. When he bumps into the globe (`bumped`), the snow falls upward.

---

## W5 `inkcloud` 墨云天 Inkcloud Heights, in a painted scroll

*What they know: they are painted. They are rather proud of it. They wish he had finished.*

**Cradle:** `snow_globe` (1.5 m, on a lacquer foot; mark `land`) on a scholar's rock at the arrival; the ridge inside, snowing.

| who | where | look and concern |
|---|---|---|
| 点点 Diandian, apprentice | near the first lamp | a blot with legs and ambitions (a small round black Figure or its own model `blot`). "我以后要当一座山。 / I'm going to be a mountain." Shows how one **breath of the brush** makes rising air (ability `gale`: call an updraft where you stand). |
| 拾句 Shiju, poem-collector | `poem` | long sleeves, a basket of loose words. Has lost one word of a good line. |
| 砚龟 the inkstone tortoise | `tortoise` | as large as a cart, a pool of ink on its back. Very old, very slow talk. Knows who the painter was: "画到龙，就停了笔。 / He came to the dragon, and put down the brush." |
| 留白翁 Old Blank, fisherman | `blank` | an outline with a hat, sits where nothing is painted, fishes in the white. Gives the **vermilion** (`cinnabar`) for the dragon's eyes when asked at the right time. "这儿不是没画。是画好了。 / This part isn't unfinished. It's finished." |

**Beacons** (each beacon brings its own colour into the picture: `colour(where, radius)`)
- `mountain` **山 the stroke.** At `mountain_a` step onto the wet end of a brush stroke: it paints itself on through the air to
  `mountain_b`, and one runs on it while it is wet; behind, it dries to flakes and falls. Twice short to learn, then the long one.
- `water` **水 the missing word.** On `water_isle` a poem stands on a rock with a gap; words drift round the pool like fish. Take the one that
  fits and set it in. Three gaps, each a little finer. Wrong words swim off, offended. Works in both languages, with its own poem in each.
- `cloud` **云 the climb.** From `cloud_foot` to `cloud_top` with no stair at all: only your own rising air, and small clouds to rest on.

**Vistas** a, b, c. **Keepsakes** ink_box (studio), bottle (poem), shell (blank), music_box (cloud top).
**Peaks** knob, brow, pines, stairless, nib (the hard one).

**Warden** `Dragon` 墨龙, 70 m long, all brush: painted flat on the cliff at `dragon_face` without eyes. When the three beacons burn, bring the
vermilion and dot them: once, twice. The painting takes a breath, peels off the rock and is a dragon. Through the gate, round the pillars
leaving wet ink in the air, up to the seal that is the sun, and through the paper (`Pane` with paper).

**Models** (`inkcloud_props.py`): `snow_globe` (marks `land`), `scholar_rock` (mark `top`), `studio` (open pavilion with a desk, brushes as tall as
people; marks `desk`, `door`, `seat`), `brush_giant`, `brush_rest`, `ink_stone`, `ink_gate` (marks `middle`), `ink_pavilion` (marks `middle`, `seat`),
`poem_rock` (a flat face 6 × 3 m; marks `gap_1`, `gap_2`, `gap_3`), `blot` (Diandian: round, two legs; `blot_head`), `tortoise` (mark `pool`; `tortoise_head`, `tortoise_tail`), `ink_boat`, `fishing_rod`,
`ink_house` (marks `door`), `cinnabar` (a small lacquer box, vermilion), `ink_box`, `seal_stone` (2 m, carved), `paper_lantern_ink`,
`rock_step` (a floating flat stone 2.4 m), `small_cloud` (a cloud one can stand on, 3 m). Behind the paper: the light and the shadow of 荻娘 Diniang of
World 6 (`passer.gd`), no model of its own: her Figure is drawn as a small flat picture, and `inkcloud_shadow.gdshader` lays it on the sky.

---

## W6 `candlestar` 烛星海 Candlestar Sea, in a lantern

*What they know: this is where the lights go. It is warm. Somebody carries us; you can feel the steps.*

**Cradle:** `scroll_stand` (a low stand with the painting unrolled on it, its hills standing a little out of the paper; mark `land`).

| who | where | look and concern |
|---|---|---|
| 荻娘 Diniang, Weiniang's elder sister | near the first lamp | like her sister, older, unhurried. Teaches the **star step** (ability `fly`): "别用力。这儿没有“下”。 / Don't try so hard. There is no “down” in this place." |
| 初 Chu, the first keeper | `first_keeper` | a child's height and very old eyes, holds a lantern with no flame. Lit the first lamp of the first world. Wants to hear whether it still burns. |
| 归人 the lights at home | `home` | a street of small houses on the salt. **Everyone you helped has a light here**: one floating lantern for each `Game.has("folk", …)` of every world, with that person's look in a quiet copy and one line for you. The less you helped, the darker the street, and nobody says so. |

**Beacons** three constellations, joined by flying from star to star along `sky_whale`, `sky_crane`, `sky_dragon` (rings and threads of light; a
star rings a note, the figure draws itself behind you, and at the last star it moves once: the whale beats its tail). Then its beacon on
the horn below burns: `whale` (`whale_foot` → `whale_star`), `crane`, `dragon`. Hush over each foot.

**Vistas** a, b, c. **Keepsakes** one, and it is the lantern in your hand: looking into it at `wick_top` shows the first world.
**Peaks** five spires of salt in the shallows: drop, candle, ladder, mast, long (41 m).

**Warden** 鲲 → 鹏. The `Whale` of the first world rises in `kun_deep`: it knows you. It runs the length of the sea, leaps, and in the air its fins
open into wings: `Peng` 鹏, 60 m across. Round the flame, close enough to feel it, and up out of the lantern's mouth, onto the first jetty on
the first morning. `Main.it.ascend("isles", …)` begins the ending, which World 1 has.

**The ending** (`homecoming()` in `worlds/isles/world.gd`) Somebody sleeps on the first jetty, in your clothes of the first day. The lamp in your hand still
holds the Candlestar Sea. You set it on the bench where you once found it; the sleeper wakes, takes it, and does what you did in your own first minute
(`core/trace.gd` has kept it). Then they go on inland while the picture draws back, faster and faster, until their whole world lies
there as one small round sea in a lake, with the last words and the name of the game. Blank paper, thanks, and the next round begins
with the hour changed.

**Models** (`candlestar_props.py`): `scroll_stand` (marks `land`), `salt_house_a`, `salt_house_b` (small, white, one lit window; marks `door`, `step`),
`star_node` (a star one can touch, 1.2 m, glass and light), `keeper_lamp` (the first lamp, tall, unlit until the end; marks `flame`, `seat`),
`wick_rail` (railing for the wick's top), `horn_brazier` is not needed (`beacon` stands on the horns), `salt_bridge`, `float_lantern`
(paper boat lantern), `moon_boat` (marks `seat`), `chair_small`. The shadow on the paper (`bearer.gd`) needs no model: it is the traveller's own figure
with its own bones, drawn as an outline and laid on the paper by the sky. In the sky, drawn as constellations by the land: float, tray, hourglass, globe, scroll.

---

## The great creatures

All extend `Warden` (`core/warden.gd`); `creatures/whale.gd` is the worked example. The stories call only these:

```gdscript
var c := Crane.new();  c.world = self;  add_child(c)
await c.come(at, yaw)             # its own way of appearing; ends lying or standing ready, solid or with a clear seat
await c.wait_for_rider()          # E "climb on"; returns when the traveller sits
await c.carry(curve, seconds, ease_in, ease_out)     # Warden.path([...]); its own way of moving along it
await c.go()                      # leaves, if it is not needed any more
```

`Warden.of("crane")` makes one by the name of its file: `crane` `manta` `moth_moon` `dragon` `peng` `whale`. The moth hatches from the cocoon in `come()`. `Dragon.new()` begins as a painting:
`c.lie_on(transform)` puts it flat on the cliff, `c.dot(0)`, `c.dot(1)` give it its eyes, then `come()`. `Peng` has
`static func from_whale(w: Whale) -> Peng` for the change in the air.
