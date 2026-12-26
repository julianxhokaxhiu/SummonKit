#!/bin/bash

select_release_asset() {
  case "$1" in
    wine)
      jq -c '[.assets[] | select(.name | test("^wine-staging-.*(osx64|macos-x64)\\.tar\\.xz$"))][0] // empty'
      ;;
    dxmt)
      jq -c '[.assets[] | select(.name | test("^dxmt-v[0-9][0-9.]*(-builtin)?\\.tar\\.gz$"))][0] // empty'
      ;;
    moltenvk)
      jq -c '[.assets[] | select(.name == "MoltenVK-macos.tar")][0] // empty'
      ;;
    *)
      echo "ERROR: Unknown release dependency: $1" >&2
      return 1
      ;;
  esac
}

cache_release_asset() (
  set -eo pipefail

  local dependency="$1" version="$2" asset_id="$3" asset_name="$4" url="$5" digest="$6"
  local cache_dir archive checksum expected actual tmp_archive tmp_checksum

  if [[ ! "$dependency" =~ ^[[:alnum:]][[:alnum:]_.+-]*$ ]] ||
     [[ ! "$version" =~ ^[[:alnum:]][[:alnum:]_.+-]*$ ]] ||
     [[ ! "$asset_id" =~ ^[0-9]+$ ]] ||
     [[ ! "$asset_name" =~ ^[[:alnum:]][[:alnum:]_.+-]*$ ]] ||
     [ -z "$url" ]; then
    echo "ERROR: Invalid release asset metadata for $dependency" >&2
    exit 1
  fi
  if [ -n "$digest" ] && [[ ! "$digest" =~ ^sha256:[a-f0-9]{64}$ ]]; then
    echo "ERROR: Invalid release checksum for $dependency $version" >&2
    exit 1
  fi

  cache_dir="$DEPENDENCY_CACHE_DIR/$dependency/$version"
  archive="$cache_dir/$asset_id-$asset_name"
  checksum="$archive.sha256"
  expected="${digest#sha256:}"
  mkdir -p "$cache_dir"

  if [ -e "$archive" ] || [ -e "$checksum" ]; then
    if [ -s "$archive" ] && { [ -n "$expected" ] || [ -s "$checksum" ]; }; then
      actual=$(shasum -a 256 "$archive" | awk '{print $1}')
      if [ -z "$expected" ]; then
        expected=$(cat "$checksum")
      fi
      if [ "$actual" = "$expected" ]; then
        echo "✓ Reusing cached $dependency $version archive" >&2
        printf '%s\n' "$archive"
        exit 0
      fi
    fi
    echo "WARNING: Invalid cached $dependency $version archive; downloading again" >&2
  fi

  tmp_archive=$(mktemp "$cache_dir/.download.XXXXXX")
  tmp_checksum=""
  cleanup_release_asset() {
    rm -f "$tmp_archive"
    if [ -n "$tmp_checksum" ]; then
      rm -f "$tmp_checksum"
    fi
  }
  trap cleanup_release_asset EXIT
  echo "→ Downloading $dependency $version..." >&2
  if ! curl -fsSL --progress-bar -o "$tmp_archive" "$url"; then
    echo "ERROR: Failed to download $dependency $version" >&2
    exit 1
  fi
  if [ ! -s "$tmp_archive" ]; then
    echo "ERROR: Downloaded $dependency $version archive is empty" >&2
    exit 1
  fi
  actual=$(shasum -a 256 "$tmp_archive" | awk '{print $1}')
  if [ -n "$digest" ] && [ "$actual" != "${digest#sha256:}" ]; then
    echo "ERROR: $dependency $version archive checksum mismatch" >&2
    exit 1
  fi
  tmp_checksum=$(mktemp "$cache_dir/.checksum.XXXXXX")
  printf '%s\n' "$actual" > "$tmp_checksum"
  mv -f "$tmp_archive" "$archive"
  mv -f "$tmp_checksum" "$checksum"
  printf '%s\n' "$archive"
)
