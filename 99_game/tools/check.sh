#!/usr/bin/env bash
# 自检。先让编辑器导入一次，新建或改名的脚本才会进类缓存；再跑自检。
# 有失败项，或者 Godot 打印了错误行，退出码都非零。
# Godot 遇到脚本错只打印，不改变退出码，所以输出也要看。
# 脚本分析器的警告在运行时不打印，要它拦住的得在 project.godot 里升级成错误。
# 用法（仓库根下）：bash 99_game/tools/check.sh
# 带上 --window 就开着真窗口跑。瞄准读的是真实指针，期间会挪动鼠标几秒。
# --fixed-fps 60 让自检不等真实时间，能跑多快跑多快，十秒内跑完。每帧仍是固定的一步物理。
# 开着窗口时垂直同步会把帧率锁回六十，所以一并关掉。
set -u
G="${GODOT_BIN:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MODE=(--fixed-fps 60 --disable-vsync)
if [ "${1:-}" != "--window" ]; then
	MODE+=(--headless)
fi

"$G" --headless --path "$ROOT" --import > /dev/null 2>&1
LOG="$(mktemp)"
timeout 120 "$G" "${MODE[@]}" --path "$ROOT" -- --selftest > "$LOG" 2>&1
STATUS=$?
grep -v '^$' "$LOG"
BAD=1
if [ "$STATUS" -eq 0 ] && ! grep -qE '^(SCRIPT ERROR|ERROR):' "$LOG"; then
	BAD=0
fi
rm -f "$LOG"
exit "$BAD"
