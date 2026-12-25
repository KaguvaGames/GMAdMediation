#!/bin/bash
# Compiles the demo for Linux on the Windows PC (Git Bash there; no Linux device needed) and runs the self-test in the Ubuntu
# machine's desktop (lxrun).   bash tools/linux/run_linux.sh [output folder]
# Needs linux_runner.zip pre-placed in $WORK\adm on the PC (WORK: GM_WIN_WORK, C:\gmwork by default): "linux/runner.zip" of GameMaker's runtime.
WORK="${GM_WIN_WORK:-C:\\gmwork}"; WORK_FWD="${WORK//\\//}"   # work folder on the Windows PC (C:\gmwork unless GM_WIN_WORK is set)
cd "$(dirname "$0")/../.." || exit 1
OUT="${1:-_work/linux}"; rm -rf "$OUT"; mkdir -p "$OUT"; W="$WORK\\adm\\lin"
ssh windowspc "(if exist $W rmdir /s /q $W) & mkdir $W\\src" >/dev/null 2>&1
tar cf - -C source --exclude=out --exclude=third_party --exclude='*.zip' GMAdMediation_gml -C ../tools/linux compile_on_pc.sh | ssh windowspc "cd /d $W\\src && tar xmf -" 2>/dev/null
ssh windowspc "\"C:\\Program Files\\Git\\bin\\bash.exe\" $WORK_FWD/adm/lin/src/compile_on_pc.sh $WORK_FWD/adm/lin" 2>/dev/null
ssh windowspc "type $W\\lx.tar" 2>/dev/null | ssh ubuntuvm 'rm -rf ~/run/gmadmediation; mkdir -p ~/run/gmadmediation && tar xf - -C ~/run/gmadmediation && chmod +x ~/run/gmadmediation/GMAdMediation && echo GMAdMediation > ~/run/gmadmediation/.program' 2>/dev/null
ssh ubuntuvm 'LXRUN_TIMEOUT=240 lxrun gmadmediation GMADM_AUTOTEST=1 </dev/null' > "$OUT/linux.txt" 2>/dev/null
grep -vE "PASS \[" "$OUT/linux.txt" | tail -25 | cut -c1-300
ssh ubuntuvm 'cd ~/.config/GMAdMediation && tar cf - gmadmediation_autotest_*' 2>/dev/null | tar xf - -C "$OUT"
ssh ubuntuvm 'rm -rf ~/run/gmadmediation ~/.config/GMAdMediation' 2>/dev/null; ssh windowspc "rmdir /s /q $W" >/dev/null 2>&1
