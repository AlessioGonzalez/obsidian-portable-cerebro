#!/bin/bash
# Genera el vídeo explicativo (MP4 H.264 + AAC) sin recursos externos:
# imagen, música y efectos se crean por código en video/cerebrovideo.swift.
# Necesita un Mac con las herramientas de línea de comandos de Xcode.
set -euo pipefail
cd "$(dirname "$0")/.."
out=build/video
mkdir -p "$out"
xcrun swiftc -swift-version 5 -O -module-cache-path "$PWD/build/Modules" video/cerebrovideo.swift -o "$out/cerebrovideo"
"$out/cerebrovideo" "$out" docs/Cerebro-video.mp4 video/poster.jpg
python3 scripts/portada.py
echo "Vídeo listo en docs/Cerebro-video.mp4 y portada actualizada en docs/index.html"
