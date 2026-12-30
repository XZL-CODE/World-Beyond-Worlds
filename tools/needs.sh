#!/bin/bash
# Plays every world from its beginning to the next one and writes core/needs.gd: all that the worlds are drawn with, see core/kiln.gd.
#   tools/needs.sh             everything, JOBS at a time (2); about half an hour. Then: git diff core/needs.gd
#   tools/needs.sh isles       only what plays in this world, added to what an earlier run has seen
# What was seen is kept in build/needs/.
cd "$(dirname "$0")/.."
OUT=build/needs; mkdir -p $OUT
see() {   # name scene args...
	local name=$1 play=$2; shift 2
	WBW_NEEDS=$OUT/$name.part WBW_PLAY=res://tests/$play.tscn XDG_DATA_HOME=${XDG_DATA_HOME:-$(mktemp -d)} timeout 1500 "${GODOT:-godot}" --headless --path . --fixed-fps 60 res://tools/needs.tscn -- "$@" > $OUT/$name.log 2>&1
	echo "$name: exit $?, $(wc -l < $OUT/$name.part) pairs, $(tail -n 1 $OUT/$name.log | cut -c1-140)"
	mv $OUT/$name.part $OUT/$name.txt
}
runs() {
	for w in isles celadon sandfall clockmoon inkcloud candlestar; do
		echo "story_$w story $w 40"
		echo "passage_$w passage $w"
		echo "keeps_$w mote keeps 2 as=$w"
	done
	echo "homecoming homecoming"
	echo "motes mote play 17"                   # as many as there are moods
}
export -f see; export OUT GODOT
runs | grep -E "${1:-.}" | xargs -P "${JOBS:-2}" -L 1 bash -c 'see "$@"' _
"${GODOT:-godot}" --headless --path . res://tools/needs.tscn -- write $OUT/*.txt 2>&1 | grep -E "pairs|ERROR"
