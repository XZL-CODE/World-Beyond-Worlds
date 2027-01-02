# World Beyond Worlds · 界外有界

*Outward, there is always another world. Inward, there is always another world.*
*向外，界外有界；向内，界中有界。*

## The idea

You are a small traveller with a lantern. The first world is a sea of islands under a strange sky: ropes as thick as towers
hang in the clouds, and something like the posts of a jetty stands beyond the horizon. When you have relit that world, a whale
rises out of the bay and carries you up through the sky. The sky is glass. You break through it and look back: your whole world
was a glass fishing float, moored to a jetty by a lake, in a valley far larger than anything you knew.

And that valley has a sky too. In every world somebody of the next one passes by outside, as large as a mountain, and in the last it is oneself.

**Each world's sky is the next world's scenery.** Every world you leave becomes an object you can hold, look into and step back
into. Six worlds nest in a chain, and the chain is a ring: the last world turns out to be inside the little lantern you picked up
in the first minute of the game.

```
W1 Drifting Isles  ⊂ glass float ⊂  W2 Celadon Valley  ⊂ penjing tray ⊂  W3 The Sandfall  ⊂ hourglass ⊂
W4 Clockmoon Ridge ⊂ snow globe  ⊂  W5 Inkcloud Heights ⊂ painted scroll ⊂ W6 Candlestar Sea ⊂ your own lantern ⊂ W1 …
```

The old story under it: the whale of the first world is Kun 鲲, and in the last it comes back as the great bird Peng 鹏.

Inward goes on for ever too: bottles, shells and teacups hold **mote worlds 芥子界**, small worlds made up on the spot, which
hold bottles of their own.

## What you do

Explore → gather **glimmers 微光**, kindle **lamps 灯**, stand at **vistas 景**, climb **peaks 峰**, help **folk 人**, clear the **Hush 寂** → every
one of these gives **Light 光** → levels, each a choice of one boon in three → kindle the world's three **beacons 烽** →
its **warden 灵** wakes → ride it through the sky → a new world, a new ability.

| Gives Light | |
|---|---|
| glimmer | 5 |
| shade cleared | 10 |
| lamp kindled | 15 |
| vista | 30 |
| peak | 30 |
| folk helped | 60 |
| mote world | 80 × depth |
| beacon | 100 |

**Peaks 峰** (`core/play/peak.gd`): four or five in every world, away from the roads, one of them hard: a heap of stones, a pole with a pennant that
can be made out from far below, and one small thing somebody left up there. Whoever stands beside it gets a ring of light, the name of the place
with one dry sentence, and the pennant takes the traveller's own vermilion, threads of gold and all. No story ever needs one. Each can be climbed from
the ground beneath it with the grip of level 1, and `tests/climb` proves it.

That is World 1. The higher the world, the brighter: everywhere else each of these is multiplied by `1 + 0.9 k + 0.12 k²`, where `k` counts
the worlds below this one through all rounds (1 in Celadon, 6 when the Isles come round again).
Next level costs `40 + 25 · level^1.35`: with that, a world is good for four or five levels to those who only follow the story and for
twice as many to those who explore, in the first round as in the tenth. Nothing is locked behind a level; levels make you freer and stronger.

**Boons** (each can be taken again and again): 步 Stride (speed) · 翼 Wing (glide longer, sink slower; once you fly, fly faster) · 跃 Leap (jump higher) ·
焰 Flame (one more flame) · 心 Heart (stronger, wider pulse) · 引 Draw (glimmers come to you from further).

**Abilities**, one per world: 伞 umbrella (glide) · 跃 third leap · 疾 dash · 融 melting pulse · 风 call an updraft · 星步 fly.
Each is woven into the end of the scarf as a golden thread, and so is each time round: what one has become can be seen from behind.

**Legs and hands.** Everyone can leap once more in the air from the first minute; the crane feather adds the third (`Game.leaps()`). Whoever pushes
against something too steep to stand on takes hold of it (`Player.Mode.CLIMB`, `core/player/player_wall.gd`): at once in the air, after 0.2 s
on foot, from the water too. Land, rocks and walls hold, also hanging over by 20°; people, animals, trunks, moving things and what carries the
meta `smooth` do not. 1.7 m/s up, a little faster aside and down, half as fast again with the run key. Jump leaps 2 m along the wall, with the
stick pulled down it pushes off backwards; E lets go. The hands last for `Game.grip()` metres, 22 and 1.5 more per level, and rest wherever one can
stand, in 1.5 s; a pale ring beside the traveller shows it. Tired hands slip, softly, and hold again three metres lower. So a cliff is a question of
finding the next ledge, and no story may take for granted that a place cannot be reached.

**The Hush 寂** is not evil, only silence: places that have lost their colour, where ink-blot **shades 影** drift. They see you
at 14 m, come at 3.5 m/s and lunge from 3 m; a touch costs one of your five flames. Your pulse (F or click) reaches 6 m,
held for 0.8 s it reaches 10 m and hits three times as hard. Clearing a place brings its colour back in a ring. If your flame
goes out you wake at the last lamp you lit. Nothing is ever lost.

**Kindling a beacon** turns the sky to the world's next hour and sends a ring of returning colour over the land.

**Rule of colour:** vermilion belongs to the traveller and to things that matter. Nothing else may be vermilion. Flowers are
white, pale yellow, violet or blue.

## A newcomer is never lost

- The first jetty has one way to go. Step cards teach one thing at a time and wait until it is done: look, walk, take the
  lantern, gather, jump, kindle, pulse, glide.
- One goal line is always on screen, with a count, a marker in the world and its distance. Where there is a choice it points to the
  nearest, and stays with that one until it is done or another is much nearer: a mark that jumps to and fro leads nobody anywhere.
- The map says what is needed to leave (beacons, people) apart from what is up to the player (lamps, homes, vistas, summits). People who wait
  are red, those who have been helped are pale. Vistas and summits appear only once they have been found. Any sign can be picked: the way
  there is drawn, and the goal line follows it until one has arrived or lets it go (`core/play/road.gd`). A click on the land puts down a
  numbered mark, up to twelve, walked in order. The small map (`core/ui/small_map.gd`) shows the same way; corner, size and turning are settings.
- **Q** sends a guide wisp along the way to the goal. Prompts show the key to press. **H** shows every control.
- Hands may be clumsy. Whoever just keeps the umbrella open in rising air is held in its middle and carried to the top, and
  leaves it by pushing forward. With wings, holding on alone is to stand in the air and climb slowly; push forward and one
  flies where one looks. What one missed or fell from is close by, never at the bottom again; nothing needs a perfect leap.
  A bot with a person's hands plays every world to prove it.
- Everything can be skipped. Nothing punishes.
- Controls: WASD move · mouse or trackpad (or arrow keys) look · Space jump, again in the air, hold to glide (to fly later) · walk into a cliff to climb, E lets go · Shift run (dash later) ·
  E use · F or click pulse · R call an updraft (once learned) · Q guide · B boon · M or Tab map · P picture · H controls · Esc menu.
  Gamepads work.

## Voice

Spare, warm, a little dry. People talk about their own small concerns, and the strange size of things slips in sideways. No
lectures, no prophecy, no exclamation marks. Two or three short lines a turn. Chinese and English are both originals: say the
same thing, each the way that language would.

> 天上那几根绳子，我爷爷的爷爷就在了。没人知道它们系在哪儿。
> Those ropes were up there in my grandfather's grandfather's day. No one knows what they're tied to.

## The look

The spirit of the reference scene, not its content: shin-hanga prints (Hasui, Yoshida). Deep zenith, warm horizon, paper-white
clouds, mist between layers; craggy ledged rock with moss; cloud-pad pines; whitewashed walls, dark timber, verdigris domes,
rope; long soft light; big quiet shapes with fine detail only up close. Never glossy, never neon, never cluttered.

---

## The worlds

Land is 1536 m square, the playable part inside a circle of 560 m round the middle (nobody gets past 600). +x is east,
+z is south, y up, sea level 0. A traveller is 1.5 m tall, walks 4.2 m/s, runs 7.5 m/s, jumps 1.4 m (gap about 5 m), glides about 5:1.

### W1 `isles` 浮屿海 The Drifting Isles, in a glass float

An archipelago. One main island (peak, village meadow, observatory shelf, lighthouse headland, maple shoulder), a white house
over a red bridge, and five outer isles: the great arch, whalebones, two pine skerries, a tall stack, a wreck.
In the sky: the float's rope net, and through the haze the posts of a giant jetty. From the peak, and far more from the whale's
back, one sees over the rim of this sea into the lake the float swims in, where every ripple is a hill. Soon after one has the
umbrella, and every few minutes from then on, the ferrywoman of W2 rows by out there with her lantern, as large as a mountain.
Hours: dawn → morning → day → golden → sunset; night after.

- **Folk:** the lampkeeper Granny Deng 灯婆婆 (first lamp, gives the umbrella) · fisher 老舟 Old Zhou (his boat) · 小满 Xiaoman, a
  child whose kite is in a pine · the painter 砚青 Yanqing under the maple (wants to hear of three views) · the astronomer
  衡 Heng at the observatory (measures the ropes) · 瓶匠 the bottle-mender in the white house (mote worlds).
- **Beacons:** the lighthouse (the Hush lies at its foot; climb the outside stair) · the observatory (turn three mirrors to bring
  the sun to the brazier) · the arch (by boat; rings of light and rising air up to the crown).
- **Warden:** the whale Kun 鲲, from the deep bay at (-214, 78). It breaches through the glass.

### W2 `celadon` 青釉谷 Celadon Valley, in a penjing tray

Steep, round, tree-topped limestone pinnacles standing in mist (Guilin, Huangshan) around a long lake and a river with
waterfalls; rice terraces that mirror the sky; bamboo; tea hills. You arrive on a lakeside jetty where the first world hangs in
its net, glowing. The mountains at the edge are too smooth and faintly crackled: they are the glazed rim of the tray. Beyond it
stand hazy sandstone columns, palms and an arch, and far below them lies the desert that is to be the next world. One round hill out
there turns out, from high enough, to have a face. Once one is over the lake, and every few minutes from then on, the caravan of W3 crosses that
desert: Tuoling with a lantern on his staff and three camels on one rope, heads and humps above the rim, the whole of them from high up.
Hours: mist → rain → clear afternoon → dusk with fireflies → moonlight.

- **Folk:** the ferrywoman 苇娘 Weiniang · a tea-grower 茶伯 · 阿牛 Aniu and his water buffalo · the bell monk 一声 Yisheng · the
  porcelain-mender 素 Su, who says the hills ring when you tap them.
- **Beacons:** the water mill (open sluices so water steps down the terraces and turns the wheel) · the bamboo temple (bells:
  play back the phrase the wind plays) · the Cloud Terrace on the tallest pinnacle (a climb with leaps in the air over
  cloud-pads and rising mist; whoever falls is caught by mist and set down where they fell).
- **Warden:** the red-crowned crane 鹤. New ability: third leap.

### W3 `sandfall` 坠沙原 The Sandfall, in an hourglass

A desert under a thread of sand that falls from the middle of the sky onto one great dune. Layered red canyons, wind-cut arches,
a green oasis, half-buried colonnades and giant stone heads. You arrive in the ruined courtyard where the valley sits in its
tray on a stone table. Far off: the four turned posts of the hourglass, glass, and outside it is snowing. In the east, over the sundial, stands the house before which
the hourglass stands in World 4, at its true size: a clock as large as a range of mountains, and it says five to twelve. Three children of World 4 go home past
it now and then with paper rabbits that shine, as tall as the sky; the smallest stops, bends down to the glass and looks in at the traveller.
Hours: white noon → gold → red evening → deep starlight → dawn.

- **Folk:** the caravan leader 驼铃 Tuoling · 掘井人 the well-digger · the glass-blower 琉 Liu · 沙沙 Shasha, who draws maps that the
  wind rubs out · an old camel with opinions.
- **Beacons:** the sundial court (turn stone discs until shadows touch the right marks) · the ember road (carry a live coal
  across the dunes from shelter to shelter through gusts) · the red canyon (a dash run over falling stones; from there two
  dust devils carry whoever opens the umbrella in them over the sand to the ember road).
- **Warden:** the sand manta 沙鳐. It swims in dunes and climbs the falling sand. New ability: dash.

### W4 `clockmoon` 钟月岭 Clockmoon Ridge, in a snow globe

Night, snow, blue mountains, firs and red plum. A frozen lake, a village of lit paper windows on terraces, hot springs steaming,
great brass gears half-buried in the slopes. The moon is a clock face, stopped at five to twelve. You arrive on the clock-maker's
terrace where the hourglass stands. Snow falls upward now and then: outside, along the edge of the desk, the inkstone tortoise of the
next world goes for his walk with a lantern, as large as a mountain range, and walks into the globe; then he stops and looks in.
Hours: snow night → clear moonlight → northern lights → the last hour before dawn → sunrise on snow.

- **Folk:** the clock-maker 更 Geng · three snow children with rabbit lanterns · 泉猴 the hot-spring macaque · the post-carrier 雪橇
  and her dog · a fox who trades.
- **Beacons:** the frozen lake (melt five chimes free in the right order) · the gear slope (ride and jump turning gears up the
  works) · the lantern festival (chase a runaway light over the roofs). Each one moves the moon's hands; at twelve, dawn.
- **Warden:** the moon moth 月蛾. New ability: a pulse that melts.

### W5 `inkcloud` 墨云天 Inkcloud Heights, in a painted scroll

A brush-and-ink world: black pinnacles and floating rocks over a white sea of cloud, paper sky, a sun that is a vermilion seal.
Whoever falls is lifted softly back to where they slipped. At the edges, a border of brocade. Colour exists only where you have brought it.
After the first lamp, and every few minutes from then on, a golden light comes through the paper of the sky and with it the shadow of 荻娘 Diniang
of W6, who walks past the scroll with her lantern, stops, and bends over the painting; for as long as she looks, the hills have a gilded side.
Hours: first wash → rain in ink → gold leaf → night wash → colour.

- **Folk:** the apprentice 点点 Diandian (a blot with ambitions) · the poem-collector 拾句 · the inkstone tortoise 砚龟 · an old man
  fishing in the blank part of the paper 留白翁.
- **Beacons:** three great strokes left unfinished: Mountain 山 (run the stroke before the ink dries, and it becomes a bridge) ·
  Water 水 (find the one missing word of a poem among drifting words) · Cloud 云 (climb by calling your own updrafts; the small clouds come to meet whoever is about to land).
- **Warden:** the ink dragon 墨龙, painted without eyes. Bring the vermilion and dot them. New ability: call an updraft.

### W6 `candlestar` 烛星海 Candlestar Sea, in a lantern

A shallow mirror sea at the end of everything, full of stars. White salt isles, crystal trees, star reeds. The things you came
out of hang overhead as constellations: float, tray, hourglass, globe, scroll. The sky is warm paper on colossal ribs and the sun
is a flame on a wick. Now and then the shadow of whoever carries the lantern stands on the paper, taller than any horn of salt, with hat, scarf and
umbrella: it walks, jumps and flies when the traveller does, and nobody says why (`worlds/candlestar/bearer.gd`).
Hours: ember dusk → deep night → star river → the river grows warm → the flame leans close.

- **Folk:** everyone you helped has a light here; a few are home (the ferrywoman's sister, the first keeper of the first lamp).
- **Beacons:** three constellations to join by flying star to star: the Whale, the Crane, the Dragon.
- **Warden:** Kun leaps and becomes Peng 鹏. New ability: you fly beside it, past the flame and out of the lantern's mouth onto
  the first jetty, on the first morning. Someone small is walking there with a lantern: you, an hour ago.
  Then the next round begins 第二轮回: same worlds, new hours (only the last of each world stays the last), stronger Hush, your level kept.

### Mote worlds 芥子界

In worlds 1 to 5 a few keepsakes (a bottle, a shell, a teacup, a music box …) can be entered; in the sixth
the keepsake is your own lantern. Inside is a small round world, radius 64 to 77 m, made from a seed out of the biomes you have seen,
with one task: gather lights before the candle ends, reach the top, clear the shades, run or fly a course of rings, kindle lamps in
order, follow a songbird, bring the colour back. A mistake costs little: most lights, rings and lamps one has stay,
and whoever falls off the stair is taken back up by a light. Each holds another keepsake, one deeper. Depth raises shades and
rewards without end; the deepest you have been is kept.
