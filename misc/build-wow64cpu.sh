#!/bin/bash

set -eo pipefail

wine_version="${1:-}"
output="${2:-}"
if [[ ! "$wine_version" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || [ -z "$output" ]; then
  echo "ERROR: Expected a Wine version and output DLL path" >&2
  exit 1
fi

if command -v brew >/dev/null 2>&1; then
  for package in bison llvm lld; do
    package_bin="$(brew --prefix "$package")/bin"
    if [ -d "$package_bin" ]; then
      PATH="$package_bin:$PATH"
    fi
  done
  export PATH
fi

for tool in bison clang llvm-dlltool lld-link make patch curl shasum; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: $tool is required to build the patched WoW64 DLL" >&2
    exit 1
  fi
done

tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/summonkit-wow64.XXXXXX")
trap 'rm -rf "$tmp_dir"' EXIT

major="${wine_version%%.*}"
archive="wine-${wine_version}.tar.xz"
source_url="https://dl.winehq.org/wine/source/${major}.x"
patch_sha256="0903f9a31a61456b5621b0264172c2e612ab25b5427b148cb9099f958835768e"

echo "→ Building the Rosetta WoW64 workaround for Wine $wine_version..."
curl -fsSL --retry 2 -o "$tmp_dir/$archive" "$source_url/$archive"
curl -fsSL --retry 2 -o "$tmp_dir/sha512sums.asc" "$source_url/sha512sums.asc"
source_sha512=$(awk -v archive="$archive" '$2 == archive { print $1; exit }' "$tmp_dir/sha512sums.asc")
if [[ ! "$source_sha512" =~ ^[[:xdigit:]]{128}$ ]]; then
  echo "ERROR: Wine source checksum not found for $archive" >&2
  exit 1
fi
printf '%s  %s\n' "$source_sha512" "$tmp_dir/$archive" | shasum -a 512 -c -

curl -fsSL --retry 2 -o "$tmp_dir/rosetta.patch" 'https://bugs.winehq.org/attachment.cgi?id=81767'
printf '%s  %s\n' "$patch_sha256" "$tmp_dir/rosetta.patch" | shasum -a 256 -c -

mkdir "$tmp_dir/source" "$tmp_dir/build"
tar -xJf "$tmp_dir/$archive" -C "$tmp_dir/source" --strip-components=1
(
  cd "$tmp_dir/source"
  patch --batch -F 0 -p1 < "$tmp_dir/rosetta.patch"
)
(
  cd "$tmp_dir/build"
  "$tmp_dir/source/configure" --enable-archs=x86_64 --disable-tests \
    --without-x --without-wayland --without-gstreamer --without-opencl \
    --without-cups --without-freetype
  make -j4 dlls/wow64cpu/x86_64-windows/wow64cpu.dll
)

cp "$tmp_dir/build/dlls/wow64cpu/x86_64-windows/wow64cpu.dll" "$output"
echo "✓ Patched WoW64 DLL installed"
