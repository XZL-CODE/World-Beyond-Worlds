"""What docs/STORY.md promises of the models: every prop of worlds 2 to 6 and the marks the stories ask it for.

    python3 tools/bake/promises.py celadon         says what is still missing in build/mesh
"""
import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
MESH = os.path.join(HERE, "..", "..", "build", "mesh")
many = lambda name, n: [f"{name}_{i}" for i in range(1, n + 1)]

PROMISED = {
    "celadon": {
        "float_post": ["hook"], "landing": ["end", "lamp", "boat"], "ferry": ["seat", "stand", "lantern", "pin"], "ferry_oar": ["hold", "hold2"], "bamboo_house_a": ["door", "porch"],
        "bamboo_house_b": ["door", "porch"], "mill": ["axle", "door", "beacon"], "mill_wheel": [], "sluice": ["gate", "wheel"], "sluice_gate": [],
        "sluice_wheel": [], "flume": [], "temple": many("bell", 5) + ["beacon", "loft", "seat"], "bronze_bell": [], "moon_gate": [],
        "tea_pavilion": ["table", "seat"], "mender_house": ["bench", "shelf", "door"], "buffalo": ["neck", "tail"], "buffalo_up": ["neck", "tail"], "buffalo_up_tail": [],
        "buffalo_head": ["eyes"], "buffalo_tail": [], "lotus": [], "glaze_shard": [], "cloud_pad": [], "cloud_terrace": ["beacon", "seat"],
        "scarecrow": [], "fish_trap": []},
    "sandfall": {
        "tray": ["land"], "stone_table": [], "ruin_court": ["table"], "ruin_column": [], "ruin_column_broken": [], "ruin_column_fallen": [], "ruin_arch": [],
        "ruin_hall": ["beacon", "altar"], "stone_head": [], "tent_a": ["door", "seat"], "tent_b": ["door", "seat"], "camel": ["neck", "tail", "bell"], "camel_young": ["neck", "tail", "bell"],
        "camel_lying": ["neck", "tail"], "camel_head": ["eyes"], "camel_tail": [], "camel_bell": [],
        "sundial_floor": ["gnomon", "plinth", "beacon"] + many("sign", 12), "sundial_gnomon": [], "sundial_ring": [], "shelter": ["brazier", "lee"],
        "coal": [], "canyon_slab": [], "glass_kiln": ["door", "shelf"], "glass_rack": [], "well_dig": ["inside", "rope"], "bucket_old": [], "map_stone": [],
        "hand_drum": ["inside"], "carpet": [], "oasis_house": ["door", "roof"], "brass_pillar": [], "globe_window": [],
        "rabbit_hand": ["flame"], "rabbit_stick": ["end"], "hourglass_post": []},
    "clockmoon": {
        "hourglass": ["land", "neck", "sand"], "clock_terrace": ["stand", "lamp"], "clock_house": ["door", "bench"], "snow_house_a": ["door", "ridge_a", "ridge_b"],
        "snow_house_b": ["door", "ridge_a", "ridge_b"], "snow_house_c": ["door", "ridge_a", "ridge_b"], "bell_tower": ["bell", "rope", "top"], "chime": [],
        "chime_ice": [], "gear_big": [], "gear_mid": [], "gear_wall": [], "gear_axle": [], "works_top": ["beacon", "lever"], "sledge": ["seat"],
        "dog": ["neck", "tail"], "dog_run": ["neck", "tail"], "dog_head": ["eyes"], "dog_tail": [], "rabbit_lantern": [], "macaque": ["neck"],
        "macaque_head": ["eyes"], "fox": ["neck", "tail"], "fox_head": ["eyes"], "fox_tail": [], "fox_shop": ["door", "sign"], "persimmon": [],
        "spring_bath": ["seat"], "cocoon": [], "letter_ice": [], "snowman": [], "stone_lantern_snow": [], "rope_line": [], "snow_shaker": ["inside"],
        "desk_giant": [], "desk_long": [], "scroll_giant": [],
        "tortoise_walking": ["neck", "tail"], "tortoise_walking_neck": [], "tortoise_walking_skull": [], "tortoise_walking_arm": [], "tortoise_walking_shin": [],
        "tortoise_walking_foot": [], "tortoise_walking_rod": ["end"]},
    "inkcloud": {
        "snow_globe": ["land"], "scholar_rock": ["top"], "studio": ["desk", "door", "seat"], "brush_giant": [], "brush_rest": [], "ink_stone": [],
        "ink_gate": ["middle"], "ink_pavilion": ["middle", "seat"], "poem_rock": many("gap", 3), "blot": ["neck"], "blot_head": ["eyes"],
        "tortoise": ["pool", "neck", "tail"], "tortoise_head": ["eyes"], "tortoise_tail": [], "ink_boat": [], "fishing_rod": [], "ink_house": ["door"],
        "cinnabar": [], "ink_box": ["inside"], "seal_stone": [], "paper_lantern_ink": [], "rock_step": [], "small_cloud": []},
    "candlestar": {
        "scroll_stand": ["land"], "salt_house_a": ["door", "step"], "salt_house_b": ["door", "step"], "star_node": [], "keeper_lamp": ["flame", "seat"],
        "wick_rail": [], "salt_bridge": [], "float_lantern": [], "moon_boat": ["seat"], "chair_small": []},
    "mote": {
        "vessel_bottle": [], "vessel_shell": [], "vessel_teacup": [], "vessel_music_box": [], "vessel_hand_drum": [], "vessel_snow_shaker": [],
        "vessel_ink_box": []},
}


def head(name):
    raw = open(os.path.join(MESH, name + ".mesh"), "rb").read()
    n = int(np.frombuffer(raw[:4], "<u4")[0])
    return json.loads(raw[4:4 + n])


for world in sys.argv[1:] or PROMISED:
    kept = 0
    for name, marks in PROMISED[world].items():
        if not os.path.exists(os.path.join(MESH, name + ".mesh")):
            print(f"{world}: {name} is missing")
            continue
        lacking = [m for m in marks if m not in head(name)["marks"]]
        if lacking:
            print(f"{world}: {name} lacks the marks {', '.join(lacking)}")
        else:
            kept += 1
    print(f"{world}: {kept} of {len(PROMISED[world])} kept")
