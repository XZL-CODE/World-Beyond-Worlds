#!/bin/bash
# Every test that needs no screen, several at a time, the long ones first. What each of them does stands in docs/MAKING.md.
#   tools/tests.sh                    all of them: an hour and a half to two hours on four cores
#   tools/tests.sh list [pattern]     only their names and what is run
#   tools/tests.sh sandfall           those with this in their name (a pattern as grep -E takes it)
#   OUT=folder N=3                    where the reports go: summary.txt and one file for each run; so many at a time.
#                                     What has ended well in that folder already is not run again: name it once more to go on after a break.
# Ends with 0 when all is well.
set -u
cd "$(dirname "$0")/.." || exit 1
WORLDS="isles celadon sandfall clockmoon inkcloud candlestar"

# name, the most seconds it may take, scene, arguments
all() {
	local w s a
	echo "ring 3600 ring"
	for w in $WORLDS; do echo "$w.clumsy 2400 story $w 70 clumsy"; done
	for w in $WORLDS; do echo "$w.keyboard 2400 story $w 70 keyboard"; done
	for w in $WORLDS; do echo "$w.again 2600 story $w 70 again clumsy"; done
	for w in $WORLDS; do echo "$w.round2 1500 story $w 40 clumsy round2 again seed4"; done
	for w in $WORLDS; do echo "$w.machine 1800 story $w 50"; done
	echo "mote.more 1500 mote play 36 24 clumsy=1"
	for w in isles celadon sandfall clockmoon inkcloud; do echo "$w.keeps 1500 mote keeps 3 as=$w clumsy=1"; done
	echo "mote.play 900 mote play 24"
	echo "mote.clumsy 900 mote play 24 as=isles clumsy=1"
	for w in $WORLDS; do for s in 21 22; do echo "$w.careless$s 500 careless $w 3 $s"; done; done
	for w in isles celadon sandfall clockmoon inkcloud; do echo "$w.passage 500 passage $w"; done
	for w in isles celadon sandfall clockmoon inkcloud; do echo "$w.back 400 back $w"; done
	for w in $WORLDS; do echo "$w.map 300 map $w"; done
	echo "homecoming 500 homecoming"
	echo "mote.way 500 mote way isles"
	echo "mote.lands 400 mote lands 120"
	for a in translating programs building faster size; do echo "kiln.$a 400 kiln new $a celadon"; done
	for a in travel ahead long; do echo "kiln.$a 400 kiln $a"; done
	for w in $WORLDS; do echo "$w.ways 300 ways $w"; done
	for w in $WORLDS; do echo "$w.rooms 400 rooms $w"; done
	for w in $WORLDS; do echo "$w.climb 400 climb $w 24"; done
	for w in $WORLDS; do echo "$w.peaks 600 climb $w peaks"; done
	echo "climb.hands 200 climb hands"
	for a in keys pad; do echo "controls.$a 400 hands controls $a"; done
	for a in keys pad mouse; do echo "pages.$a 400 hands pages $a"; done
	echo "size 400 size"
	echo "words 200 words"
	echo "updates 200 updates"
	echo "leave.menu 200 leave menu"
	echo "leave.early 200 leave early"
}

# a Mac has no `timeout`
limit() { if command -v timeout > /dev/null; then timeout "$@"; else perl -e 'alarm shift; exec @ARGV or exit 127' "$@"; fi; }

one() {
	local name=$1 secs=$2 scene=$3 fast="--fixed-fps 60" c=0; shift 3
	grep -q "^exit 0" "$OUT/$name.txt" 2>/dev/null && return
	[ "$scene" = kiln ] || [ "$scene" = leave ] && fast=""          # these two measure real time
	for _ in 1 2 3; do
		mkdir -p "$OUT/home.$name"
		XDG_DATA_HOME="$OUT/home.$name" limit "$secs" "$GODOT" --headless --path . $fast "res://tests/$scene.tscn" -- "$@" < /dev/null > "$OUT/$name.txt" 2>&1; c=$?
		[ $c = 134 ] || [ $c = 139 ] || grep -q "signal 11" "$OUT/$name.txt" || break       # the engine's sound thread, in fast forward only
	done
	echo "exit $c" >> "$OUT/$name.txt"
	echo "$(date +%H:%M)  exit $c  $name  $(grep -E "of play|inished|FINISHED|STUCK|HEARD|HANGS|WRONG|in order|has begun|reached" "$OUT/$name.txt" | tail -1 | cut -c1-150)" | tee -a "$OUT/summary.txt"
}

case "${1:-}" in
	list) all | grep -E -e "${2:-.}"; exit;;
	--one) shift; one "$@"; exit 0;;
	-*) sed -n '2,8s/^# \{0,1\}//p' tools/tests.sh; exit;;
esac
export GODOT=${GODOT:-godot} OUT=${OUT:-$(mktemp -d)}
mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
all | grep -E -e "${1:-.}" > "$OUT/list" || { echo "no test has that in its name; tools/tests.sh list shows them all"; exit 2; }
echo "$(wc -l < "$OUT/list" | tr -d ' ') runs, reports in $OUT"
xargs -P "${N:-3}" -L 1 tools/tests.sh --one < "$OUT/list"
bad=0
while read -r name _; do grep -q "^exit 0" "$OUT/$name.txt" 2>/dev/null || { echo "NOT WELL: $name"; bad=1; }; done < "$OUT/list"
[ $bad = 0 ] && echo "all is well"
exit $bad
