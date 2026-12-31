#!/usr/bin/env bash
# Take every shader down the path Ghostty uses on macOS (GLSL, SPIR-V, Metal) and draw it.
# Needs a Mac with Xcode's tools, glslang and spirv-cross.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
for f in cursor/*.glsl backdrop/*.glsl; do
  name="$(basename "$f" .glsl)"
  cat tools/prelude.glsl "$f" > "$tmp/shader.frag"
  glslangValidator -V --quiet "$tmp/shader.frag" -o "$tmp/shader.spv"
  spirv-cross "$tmp/shader.spv" --msl --msl-decoration-binding --output "$tmp/$name.metal"
done
swift tools/metal.swift "$tmp"/*.metal
