#!/usr/bin/env bash
# Obsidian portable. exFAT no admite enlaces simbólicos (Chromium los necesita en su carpeta de datos),
# así que la configuración vive en ./datos del USB y se usa desde una copia temporal en este ordenador.
D="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"
mkdir -p "$D/datos"
rsync -rt --exclude=Singleton* --exclude=Cache --exclude=Code?Cache --exclude=GPUCache --exclude=Dawn*Cache --exclude=Crashpad --exclude=*.log "$D/datos/" "$T/"
"$D/Obsidian-1.15.1.AppImage" --user-data-dir="$T" "$@"
rsync -rt --delete --exclude=Singleton* --exclude=Cache --exclude=Code?Cache --exclude=GPUCache --exclude=Dawn*Cache --exclude=Crashpad --exclude=*.log "$T/" "$D/datos/"
rm -rf "$T"
