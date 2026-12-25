#!/bin/bash
# From the laptop: copies the project to the Windows PC, compiles it there with Igor and runs the self-test in its desktop session.
#     bash tools/windows/on_windowspc.sh [folder for the log and pictures]
WORK="${GM_WIN_WORK:-C:\\gmwork}"; WORK_FWD="${WORK//\\//}"   # work folder on the Windows PC (C:\gmwork unless GM_WIN_WORK is set)
cd "$(dirname "$0")/../.." || exit 1
OUT="$(realpath -m "${1:-_work/windows}")"; mkdir -p "$OUT"; SRC="${2:-source}"   # SRC: another folder that holds GMAdMediation_gml
W="$WORK\\adm"
ssh windowspc "(if exist $W\\GMAdMediation rmdir /s /q $W\\GMAdMediation) & mkdir $W\\GMAdMediation" >/dev/null 2>&1
tar cf - --exclude=out --exclude=third_party --exclude="*.zip" --transform "s,^GMAdMediation_gml,source/GMAdMediation_gml," tools/windows -C "$SRC" GMAdMediation_gml | ssh windowspc "cd /d $W\\GMAdMediation && tar xmf -"
ssh windowspc "powershell -NoProfile -ExecutionPolicy Bypass -File $W\\GMAdMediation\\tools\\windows\\adm_task.ps1 -Root $W\\GMAdMediation -Work $W\\work" | tee "$OUT/windows.txt" | grep -vE "^PASS" | head -60
scp -q "windowspc:$WORK_FWD/adm/work/out/gmadmediation_autotest_*" "$OUT/" 2>/dev/null
ls "$OUT"
