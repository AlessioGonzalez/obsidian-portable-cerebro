#!/bin/bash
# Obsidian portable. Monta el .dmg oficial; la configuración vive en ./datos del USB y se usa desde
# una copia temporal en este Mac (exFAT no admite los enlaces simbólicos que necesita Chromium).
D="$(cd "$(dirname "$0")" && pwd)"
MNT="$(hdiutil attach -nobrowse -readonly "$D/Obsidian-1.15.1.dmg" | awk -F'\t' '/\/Volumes\//{print $NF}' | tail -1)"
[ -n "$MNT" ] || { echo "No se pudo montar el .dmg"; exit 1; }
T="$(mktemp -d)"
mkdir -p "$D/datos"
rsync -rt --exclude=Singleton* --exclude=Cache --exclude=Code?Cache --exclude=GPUCache --exclude=Dawn*Cache --exclude=Crashpad --exclude=*.log "$D/datos/" "$T/"
"$MNT/Obsidian.app/Contents/MacOS/Obsidian" --user-data-dir="$T"
rsync -rt --delete --exclude=Singleton* --exclude=Cache --exclude=Code?Cache --exclude=GPUCache --exclude=Dawn*Cache --exclude=Crashpad --exclude=*.log "$T/" "$D/datos/"
rm -rf "$T"
hdiutil detach "$MNT" -quiet
