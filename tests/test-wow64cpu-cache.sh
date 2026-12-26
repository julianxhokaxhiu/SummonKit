#!/bin/bash

set -euo pipefail

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/summonkit-cache-test.XXXXXX")
trap 'rm -rf "$tmp_dir"' EXIT

mkdir -p "$tmp_dir/project/misc" "$tmp_dir/bin"
cp "$repo_dir/misc/build-wow64cpu.sh" "$tmp_dir/project/misc/build-wow64cpu.sh"
helper="$tmp_dir/project/misc/build-wow64cpu.sh"
script_sha256=$(shasum -a 256 "$helper" | awk '{print $1}')
cache_dir="$tmp_dir/project/.cache/wow64cpu/11.23/$script_sha256"
mkdir -p "$cache_dir"
printf 'cached DLL\n' > "$cache_dir/wow64cpu.dll"
shasum -a 256 "$cache_dir/wow64cpu.dll" | awk '{print $1}' > "$cache_dir/wow64cpu.dll.sha256"

cat > "$tmp_dir/bin/curl" <<'EOF'
#!/bin/sh
echo "Test stopped before network access" >&2
exit 1
EOF
chmod +x "$tmp_dir/bin/curl"
for tool in bison clang llvm-dlltool lld-link make patch; do
  ln -s /usr/bin/true "$tmp_dir/bin/$tool"
done
export PATH="$tmp_dir/bin:/usr/bin:/bin"

bash "$helper" 11.23 "$tmp_dir/output.dll" > "$tmp_dir/hit.log" 2>&1
cmp "$cache_dir/wow64cpu.dll" "$tmp_dir/output.dll"
grep -q 'Reused cached patched WoW64 DLL' "$tmp_dir/hit.log"

if bash "$helper" 11.24 "$tmp_dir/other.dll" > "$tmp_dir/version.log" 2>&1; then
  echo "ERROR: A different Wine version reused the cache" >&2
  exit 1
fi
grep -q 'Building the Rosetta WoW64 workaround for Wine 11.24' "$tmp_dir/version.log"
grep -q 'Test stopped before network access' "$tmp_dir/version.log"

printf 'corrupt\n' >> "$cache_dir/wow64cpu.dll"
if bash "$helper" 11.23 "$tmp_dir/corrupt.dll" > "$tmp_dir/corrupt.log" 2>&1; then
  echo "ERROR: A corrupt cached DLL was reused" >&2
  exit 1
fi
grep -q 'Invalid patched WoW64 DLL cache' "$tmp_dir/corrupt.log"
grep -q 'Test stopped before network access' "$tmp_dir/corrupt.log"

printf 'cached DLL\n' > "$cache_dir/wow64cpu.dll"
printf '\n# Changed build script\n' >> "$helper"
if bash "$helper" 11.23 "$tmp_dir/changed.dll" > "$tmp_dir/changed.log" 2>&1; then
  echo "ERROR: A changed build script reused the cache" >&2
  exit 1
fi
grep -q 'Building the Rosetta WoW64 workaround for Wine 11.23' "$tmp_dir/changed.log"
grep -q 'Test stopped before network access' "$tmp_dir/changed.log"

echo "WoW64 DLL cache tests passed"
