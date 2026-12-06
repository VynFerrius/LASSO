#!/usr/bin/env bash
# Builds LASSO's modules and executables with plain `swiftc`.
# Works with just the Xcode Command Line Tools (no SwiftPM / Xcode needed).
#
#   scripts/build.sh            # debug build (testable modules)
#   CONFIG=release scripts/build.sh
#
# Output: build/<config>/{modules,lib,bin}
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${CONFIG:-debug}"
OUT="$ROOT/build/$CONFIG"
MOD="$OUT/modules"
LIB="$OUT/lib"
BIN="$OUT/bin"
mkdir -p "$MOD" "$LIB" "$BIN"

# Library modules in dependency order.
MODULES=(LassoHotkey LassoSettings LassoCapture LassoLLM LassoHistory LassoOverlay LassoUI)

ARCH="$(uname -m)"
FLAGS=(-target "$ARCH-apple-macosx14.0" -swift-version 5)

# Workaround for some Command Line Tools installs that ship both
# `module.modulemap` and `bridging.modulemap` (both define SwiftBridging),
# which breaks every `import Foundation`. We hide the duplicate through a
# virtual file-system overlay inside build/ — nothing on the system changes.
SWIFT_INCLUDE="$(cd "$(dirname "$(xcrun -f swiftc)")/../include/swift" 2>/dev/null && pwd || true)"
if [[ -f "$SWIFT_INCLUDE/module.modulemap" && -f "$SWIFT_INCLUDE/bridging.modulemap" ]]; then
  TC="$ROOT/build/toolchain"; mkdir -p "$TC"; : > "$TC/empty.modulemap"
  cat > "$TC/overlay.yaml" <<EOF
{ "version": 0, "case-sensitive": "false", "roots": [ { "type": "file",
  "name": "$SWIFT_INCLUDE/bridging.modulemap",
  "external-contents": "$TC/empty.modulemap" } ] }
EOF
  FLAGS+=(-vfsoverlay "$TC/overlay.yaml" -Xcc -ivfsoverlay -Xcc "$TC/overlay.yaml")
fi
if [[ "$CONFIG" == "release" ]]; then
  FLAGS+=(-O -whole-module-optimization)
else
  FLAGS+=(-Onone -g -enable-testing -DDEBUG)
fi

sources() { # prints NUL-separated .swift files under $1
  find "$1" -name '*.swift' -print0 | sort -z
}

BUILT=()
for m in "${MODULES[@]}"; do
  dir="$ROOT/Sources/$m"
  [[ -d "$dir" ]] || continue
  files=(); while IFS= read -r -d '' f; do files+=("$f"); done < <(sources "$dir")
  echo "• $m (${#files[@]} files)"
  swiftc "${FLAGS[@]}" -parse-as-library -module-name "$m" \
    -emit-module -emit-module-path "$MOD/$m.swiftmodule" \
    -emit-library -static -o "$LIB/lib$m.a" \
    -I "$MOD" "${files[@]}"
  BUILT+=("$m")
done

LINK=(-I "$MOD" -L "$LIB")
for m in "${BUILT[@]}"; do LINK+=("-l$m"); done

build_exe() { # name, source dir, extra flags...
  local name="$1" dir="$2"; shift 2
  local files=(); while IFS= read -r -d '' f; do files+=("$f"); done < <(sources "$dir")
  echo "• $name (executable)"
  swiftc "${FLAGS[@]}" "$@" -module-name "${name//-/_}" "${LINK[@]}" "${files[@]}" -o "$BIN/$name"
}

build_exe LASSO "$ROOT/Sources/LASSO" -parse-as-library
build_exe lasso-icon "$ROOT/Tools/lasso-icon"
build_exe lasso-snapshots "$ROOT/Tools/lasso-snapshots"
echo "✓ Built into $OUT"
