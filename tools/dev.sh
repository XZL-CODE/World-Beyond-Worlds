#!/bin/bash
# Everyday commands, safe to run from several terminals at once: imports take turns, at most two pictures are drawn at a time.
#   tools/dev.sh import                              after adding scripts with class_name, textures or sounds
#   tools/dev.sh check                               does every script load?
#   tools/dev.sh pack name...                        build/mesh/<name>.mesh  -> props/<name>.res   (or: all)
#   tools/dev.sh land id...                          build/land/<id>/        -> worlds/<id>/land.res
#   tools/dev.sh show out.png hour thing...          pictures of props or creatures, see tools/show.gd
#   tools/dev.sh look world outdir "name;hour;ex,ey,ez;tx,ty,tz;fov"...    pictures of a world, see tools/look.gd
#   tools/dev.sh play outdir world "order"...         plays the real game from a script and takes pictures, see tools/play.gd
#   tools/dev.sh run args...                         run any script or scene with a (software) screen
#   tools/dev.sh head args...                        run without a screen
#   RES=640x360 tools/dev.sh look ...                picture size
set -u
cd "$(dirname "$0")/.."
LOCK=${TMPDIR:-/tmp}/wbw-locks; mkdir -p "$LOCK"
GODOT=${GODOT:-godot}
NOTICE='NEWS (28 Dec, 10:45): the tools draw nothing between two pictures now, so a run takes a third of the time it did. If your
own script switches drawing off (render_loop_enabled = false), call  preload("res://tools/snap.gd").blind(get_tree())  instead: the
engine went on drawing whole frames behind your back. Pictures through snap.gd show what the player sees; do not brighten anything.
NEW: tools/dev.sh view out.png house_a [name ...] shows baked models (build/mesh) in two seconds without waiting in this line.'
quiet() { grep -vE '^$|^Godot Engine|^Vulkan|ALSA|godot-cpu-note|audio driver|^\s+at: init_' ; }
export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}
export LP_NUM_THREADS=${LP_NUM_THREADS:-3}
screen() {   # two at a time, first come first served; FIRST=1 goes to the head of the line. A run that hangs gives its place back after LIMIT seconds
	echo "$NOTICE"
	local mine t ahead asked=$SECONDS
	if [ -n "${FIRST:-}" ]; then mine="$LOCK/t0$(date +%s%N)"; else mine="$LOCK/t1$(date +%s%N)"; fi
	exec 7>"$mine"; flock -n 7
	while true; do
		ahead=0
		for t in "$LOCK"/t*; do
			[ "$t" = "$mine" ] && break
			if [ -e "$t" ] && flock -n "$t" true; then rm -f "$t"; else ahead=$((ahead + 1)); fi
		done
		if [ $ahead -lt 2 ]; then
			for i in 1 2; do
				exec 9>"$LOCK/draw$i"
				if flock -n 9; then
					rm -f "$mine"
					echo "waited $((SECONDS - asked)) s for a free screen"
					xvfb-run -a -s "-screen 0 2560x1600x24" timeout "${LIMIT:-900}" "$GODOT" --path . --audio-driver Dummy --resolution "${RES:-960x540}" "$@" 2>&1 7>&- 9>&- | quiet
					return ${PIPESTATUS[0]}
				fi
			done
		fi
		sleep 0.5
	done
}
cmd=${1:-help}; shift || true
case $cmd in
	import) (flock 8; "$GODOT" --headless --path . --import 2>&1 8>&- | grep -E 'ERROR|WARN|rror:|at:' ; true) 8>"$LOCK/import" ;;
	check)  WBW_STAY=1 "$GODOT" --headless --path . res://tools/check.tscn 2>&1 | quiet ;;
	pack)   "$GODOT" --headless --path . -s tools/pack_mesh.gd -- "$@" 2>&1 | quiet ;;
	land)   "$GODOT" --headless --path . -s tools/pack_land.gd -- "$@" 2>&1 | quiet ;;
	view)   python3 tools/bake/view.py "$@" ;;
	show)   LIMIT=${LIMIT:-150} screen res://tools/show.tscn -- "$@" ;;
	scene)  shift_scene="$1"; shift; screen "res://$shift_scene" -- "$@" ;;
	look)   LIMIT=${LIMIT:-400} screen res://tools/look.tscn -- "$@" ;;
	play)   WBW_STAY=1 screen --fixed-fps 60 res://tools/play.tscn -- "$@" ;;
	run)    screen "$@" ;;
	head)   "$GODOT" --headless --path . "$@" 2>&1 | quiet ;;
	*)      sed -n 2,15p "$0" ;;
esac
