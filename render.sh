#!/usr/bin/env bash
set -euo pipefail

BASEDIR="$(cd "$(dirname "$0")" && pwd)"
RECORDER="$BASEDIR/L6_SD/RECORDER"
RENDERS="$BASEDIR/renders"
MANIFEST="$RENDERS/.manifest"

usage() {
    echo "Usage: $0 [--sync]"
    echo "  --sync   Only render new files (skip already-rendered hashes)"
    exit 1
}

SYNC=0
for arg in "$@"; do
    case "$arg" in
        --sync) SYNC=1 ;;
        -h|--help) usage ;;
        *) echo "Unknown option: $arg"; usage ;;
    esac
done

mkdir -p "$RENDERS"
touch "$MANIFEST"

# collect hashes, check for collisions
declare -A hash_to_dir
dups=0

for dir in "$RECORDER"/*/; do
    wav="$dir/MASTER.WAV"
    [[ -f "$wav" ]] || continue

    hash=$(sha256sum "$wav" | cut -c1-8)
    folder=$(basename "$dir")

    if [[ -v hash_to_dir["$hash"] ]]; then
        echo "WARNING: hash collision $hash — ${hash_to_dir[$hash]} and $folder"
        dups=$((dups + 1))
    fi
    hash_to_dir["$hash"]="$folder"
done

if (( dups > 0 )); then
    echo "Found $dups collision(s). Aborting."
    exit 1
fi

rendered=0
skipped=0

for hash in "${!hash_to_dir[@]}"; do
    folder="${hash_to_dir[$hash]}"
    wav="$RECORDER/$folder/MASTER.WAV"
    mp3="$RENDERS/$hash.mp3"

    if (( SYNC )) && grep -qF "$hash" "$MANIFEST"; then
        skipped=$((skipped + 1))
        continue
    fi

    echo "Rendering $folder -> $hash.mp3"
    lame -V2 --quiet "$wav" "$mp3"
    # record: hash folder-name
    grep -qF "$hash" "$MANIFEST" 2>/dev/null || echo "$hash $folder" >> "$MANIFEST"
    rendered=$((rendered + 1))
done

echo "Done. Rendered: $rendered, Skipped: $skipped, Total: ${#hash_to_dir[@]}"
