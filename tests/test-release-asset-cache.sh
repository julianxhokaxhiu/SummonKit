#!/bin/bash

set -euo pipefail

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/summonkit-download-test.XXXXXX")
trap 'rm -rf "$tmp_dir"' EXIT

mkdir -p "$tmp_dir/bin"
cat > "$tmp_dir/bin/curl" <<'EOF'
#!/bin/bash
set -e
while [ "$#" -gt 0 ]; do
  if [ "$1" = "-o" ]; then
    output="$2"
    shift 2
  else
    shift
  fi
done
echo download >> "$TEST_DOWNLOADS"
if [ "${TEST_FAIL:-0}" = 1 ]; then
  exit 1
fi
cp "$TEST_FIXTURE" "$output"
EOF
chmod +x "$tmp_dir/bin/curl"
export PATH="$tmp_dir/bin:/usr/bin:/bin"
export TEST_FIXTURE="$tmp_dir/fixture" TEST_DOWNLOADS="$tmp_dir/downloads"
DEPENDENCY_CACHE_DIR="$tmp_dir/cache"
source "$repo_dir/misc/cache-release-asset.sh"

metadata='{"assets":[{"id":1,"name":"wine-staging-11.23-macos-x64.tar.xz"},{"id":2,"name":"dxmt-v0.81.tar.gz"},{"id":3,"name":"MoltenVK-macos.tar"}]}'
[ "$(printf '%s\n' "$metadata" | select_release_asset wine | jq -r '.id')" = 1 ]
[ "$(printf '%s\n' "$metadata" | select_release_asset dxmt | jq -r '.id')" = 2 ]
[ "$(printf '%s\n' "$metadata" | select_release_asset moltenvk | jq -r '.id')" = 3 ]

printf 'release one\n' > "$TEST_FIXTURE"
digest="sha256:$(shasum -a 256 "$TEST_FIXTURE" | awk '{print $1}')"
archive=$(cache_release_asset dxmt v1.0 10 runtime.tar.gz https://example.test/asset "$digest")
cmp "$TEST_FIXTURE" "$archive"
cached=$(cache_release_asset dxmt v1.0 10 runtime.tar.gz https://example.test/asset "$digest")
[ "$archive" = "$cached" ]
[ "$(wc -l < "$TEST_DOWNLOADS" | tr -d ' ')" = 1 ]

other=$(cache_release_asset dxmt v1.0 11 runtime.tar.gz https://example.test/asset "$digest")
[ "$archive" != "$other" ]
other_version=$(cache_release_asset dxmt v2.0 11 runtime.tar.gz https://example.test/asset "$digest")
[ "$other" != "$other_version" ]
[ "$(wc -l < "$TEST_DOWNLOADS" | tr -d ' ')" = 3 ]

printf 'release two\n' > "$TEST_FIXTURE"
new_digest="sha256:$(shasum -a 256 "$TEST_FIXTURE" | awk '{print $1}')"
cached=$(cache_release_asset dxmt v1.0 10 runtime.tar.gz https://example.test/asset "$new_digest")
cmp "$TEST_FIXTURE" "$cached"
printf 'corrupt\n' >> "$cached"
cached=$(cache_release_asset dxmt v1.0 10 runtime.tar.gz https://example.test/asset "$new_digest")
cmp "$TEST_FIXTURE" "$cached"
[ "$(wc -l < "$TEST_DOWNLOADS" | tr -d ' ')" = 5 ]

without_digest=$(cache_release_asset wine 1.0 20 runtime.tar.xz https://example.test/asset "")
printf 'corrupt\n' >> "$without_digest"
without_digest=$(cache_release_asset wine 1.0 20 runtime.tar.xz https://example.test/asset "")
cmp "$TEST_FIXTURE" "$without_digest"
[ "$(wc -l < "$TEST_DOWNLOADS" | tr -d ' ')" = 7 ]

if cache_release_asset moltenvk v1.0 30 runtime.tar https://example.test/asset \
  "sha256:0000000000000000000000000000000000000000000000000000000000000000" > "$tmp_dir/error.log" 2>&1; then
  echo "ERROR: A download with the wrong checksum was accepted" >&2
  exit 1
fi
[ ! -e "$DEPENDENCY_CACHE_DIR/moltenvk/v1.0/30-runtime.tar" ]
grep -q 'checksum mismatch' "$tmp_dir/error.log"

export TEST_FAIL=1
if cache_release_asset moltenvk v1.0 31 runtime.tar https://example.test/asset "$new_digest" > "$tmp_dir/error.log" 2>&1; then
  echo "ERROR: A failed download was accepted" >&2
  exit 1
fi
[ ! -e "$DEPENDENCY_CACHE_DIR/moltenvk/v1.0/31-runtime.tar" ]
grep -q 'Failed to download' "$tmp_dir/error.log"

if cache_release_asset wine ../escape 1 runtime.tar https://example.test/asset "" > "$tmp_dir/error.log" 2>&1; then
  echo "ERROR: Invalid release metadata was accepted" >&2
  exit 1
fi
grep -q 'Invalid release asset metadata' "$tmp_dir/error.log"
echo "Release asset cache tests passed"
