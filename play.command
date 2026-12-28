#!/bin/bash
# Double-click to play on a Mac.  在 Mac 上双击就能玩。
cd "$(dirname "$0")" || exit 1
for g in "$(command -v godot)" /Applications/Godot.app/Contents/MacOS/Godot "$HOME/Applications/Godot.app/Contents/MacOS/Godot"; do
	[ -x "$g" ] || continue
	v=$("$g" --version 2>/dev/null | tail -1)
	case $v in
		4.[0-7].* | 3.*) old=$v ;;
		*) godot=$g; break ;;
	esac
done
if [ -z "${godot:-}" ]; then
	echo "这个游戏需要 Godot 4.8 或更新的版本${old:+（现在装的是 $old）}。装好后再双击一次。"
	echo "This game needs Godot 4.8 or newer${old:+ (you have $old)}. Install it, then double-click again."
	echo
	echo "    brew install --cask godot        https://godotengine.org/download/macos"
	read -r -n 1 -p "" _
	exit 1
fi
if [ ! -d .godot/imported ]; then
	echo "第一次打开，先备好贴图和声音，约一分钟……  First time: getting pictures and sounds ready, about a minute ..."
	"$godot" --headless --path . --import > /dev/null 2>&1
fi
exec "$godot" --path . "$@"
