#!/usr/bin/env bash
# Runs the Swift Testing suites in Tests/ without SwiftPM.
# Each Tests/<Module>Tests folder is compiled against the debug build of
# <Module> and run as a standalone executable.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$ROOT/scripts/build.sh" >/dev/null

OUT="$ROOT/build/debug"
DEV="$(xcode-select -p)"
FW="$DEV/Library/Developer/Frameworks"            # Command Line Tools
[[ -d "$FW" ]] || FW="$DEV/Platforms/MacOSX.platform/Developer/Library/Frameworks"  # Xcode
LIBS=(); for a in "$OUT"/lib/lib*.a; do n="$(basename "$a" .a)"; LIBS+=("-l${n#lib}"); done

OVERLAY=()
if [[ -f "$ROOT/build/toolchain/overlay.yaml" ]]; then
  OVERLAY=(-vfsoverlay "$ROOT/build/toolchain/overlay.yaml" -Xcc -ivfsoverlay -Xcc "$ROOT/build/toolchain/overlay.yaml")
fi

ENTRY="$OUT/test-entry.swift"
cat > "$ENTRY" <<'EOF'
import Foundation
import Testing
@main struct Runner {
    static func main() async {
        exit(await Testing.__swiftPMEntryPoint())
    }
}
EOF

status=0
for dir in "$ROOT"/Tests/*Tests; do
  name="$(basename "$dir")"
  files=(); while IFS= read -r -d '' f; do files+=("$f"); done < <(find "$dir" -name '*.swift' -print0)
  swiftc -target "$(uname -m)-apple-macosx14.0" -swift-version 5 -Onone -g -parse-as-library \
    "${OVERLAY[@]}" -F "$FW" -Xlinker -rpath -Xlinker "$FW" \
    -I "$OUT/modules" -L "$OUT/lib" "${LIBS[@]}" \
    -module-name "$name" "${files[@]}" "$ENTRY" -o "$OUT/bin/$name"
  echo "── $name"
  "$OUT/bin/$name" || status=1
done
exit $status
