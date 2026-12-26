#!/bin/bash
# Fails if any executable in an app bundle contains anything other than arm64 code.
# macOS 28 won't open Intel code, and one bundled Intel helper is enough to trigger its warning.
set -euo pipefail

app="${1:?Usage: check_architectures.sh path/to/Vela.app}"
[ -d "$app" ] || { echo "No such app: $app" >&2; exit 1; }

checked=0
failed=0
while IFS= read -r -d '' file; do
    archs=$(lipo -archs "$file" 2>/dev/null) || continue
    checked=$((checked + 1))
    if [ "$archs" != "arm64" ]; then
        echo "Not arm64 only ($archs): ${file#"$app"/}" >&2
        failed=1
    fi
done < <(find "$app" -type f -print0)

[ "$checked" -gt 0 ] || { echo "Found no executables in $app" >&2; exit 1; }
[ "$failed" -eq 0 ] || exit 1
echo "All $checked executables are arm64 only."
