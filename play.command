#!/bin/bash
# Double-click to play on a Mac.  在 Mac 上双击就能玩。
cd "$(dirname "$0")" || exit 1
godot='' old=''
for g in "$(command -v godot)" {,"$HOME"}/Applications/Godot*.app/Contents/MacOS/Godot "$HOME"/Downloads/Godot*.app/Contents/MacOS/Godot; do
	[ -x "$g" ] || continue
	v=$("$g" --version 2>/dev/null | tail -1)
	case $v in
		4.[0-7].* | 3.*) old=$v ;;
		[4-9].*) godot=$g; break ;;
	esac
done
if [ -z "$godot" ]; then
	echo "这个游戏需要 Godot 4.8 或更新的版本${old:+（现在装的是 ${old}）}。下载后把 Godot 拖进“应用程序”，再双击一次。"
	echo "This game needs Godot 4.8 or newer${old:+ (you have $old)}. Download it, drag Godot into Applications, then double-click again."
	echo
	echo "    https://godotengine.org/download/macos        brew install --cask godot"
	read -r -n 1 -p "" _
	exit 1
fi
# the mark is only made when everything was got ready, and is out of date as soon as any file of the game is newer
ready=.godot/ready
if [ ! -f $ready ] || [ -n "$(find . \( -name .godot -o -name .git -o -name export \) -prune -o -type f ! -name .DS_Store -newer $ready -print | head -n 1)" ]; then
	echo "先备好贴图和声音，第一次约一分钟……  Getting pictures and sounds ready, about a minute the first time ..."
	mkdir -p .godot
	if "$godot" --headless --path . --import > .godot/import.log 2>&1; then
		touch $ready
	else
		echo "没有备好，原因在 .godot/import.log 里。先看看磁盘还有没有空间，再双击一次。按回车照样打开游戏，按 Ctrl+C 停下。"
		echo "That did not work; .godot/import.log says why. See whether the disk is full, then double-click again."
		read -r -p "Return opens the game anyway, Ctrl+C stops. " _
	fi
fi
# Metal translates every variant of every program when it is loaded, most of which are never drawn with; so: only when it is needed
export GODOT_MTL_SHADER_LOAD_STRATEGY=lazy
exec "$godot" --path . "$@"
