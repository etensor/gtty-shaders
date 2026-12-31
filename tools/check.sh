#!/usr/bin/env bash
# Compile every shader the way Ghostty would. Needs glslangValidator.
# Ghostty only reports a failed compile in its log, so run this before sharing one.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
command -v glslangValidator >/dev/null || { echo "glslangValidator not found (package: glslang)" >&2; exit 2; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
failed=0
for f in cursor/*.glsl backdrop/*.glsl; do
  cat tools/prelude.glsl "$f" > "$tmp/shader.frag"
  if out="$(glslangValidator "$tmp/shader.frag")"; then
    echo "ok    $f"
  else
    echo "FAIL  $f"; echo "$out"; failed=1
  fi
done
exit $failed
