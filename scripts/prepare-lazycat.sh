#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
if [[ -n ${LAZYCAT_VERSION:-} ]]; then
    tag="v$LAZYCAT_VERSION"
    upstream="ghcr.io/ca-x/nibble:$tag"
    manifest="$root/lzc-manifest.yml"
    recorded_upstream=$(sed -n 's/^    # upstream: //p' "$manifest")
    runtime_image=$(sed -n 's/^    image: //p' "$manifest")
    if [[ "$recorded_upstream" != "$upstream" || ! "$runtime_image" =~ ^registry\.lazycat\.cloud/[^[:space:]]+$ ]]; then
        echo "The Nibble manifest does not record delivery of $upstream." >&2
        exit 1
    fi
    baseline=$(git -C "$root" show HEAD:lzc-manifest.yml)
    previous_upstream=$(sed -n 's/^    # upstream: //p' <<<"$baseline")
    previous_image=$(sed -n 's/^    image: //p' <<<"$baseline")
    if [[ "$previous_upstream" != "$upstream" && "$runtime_image" == "$previous_image" ]]; then
        echo "Delivery of $upstream reused the previous runtime image." >&2
        exit 1
    fi
    "$root/scripts/verify-upstream.sh" "$tag"
fi

content="$root/deploy/lazycat/lazycat-injects"
filename=lzc-file-chooser-inject.js
checksum=4da22e7d0b3167de57a63cb5f31af13a2e98292a17c344ca71bce70331d453b5
source="https://developer.lazycat.cloud/lazycat-injects/$filename"

mkdir -p -- "$content"
if printf '%s  %s\n' "$checksum" "$content/$filename" | sha256sum --check --status 2>/dev/null; then
    exit 0
fi

staged=$(mktemp "$content/.file-picker.XXXXXXXX")
trap 'rm -f -- "$staged"' EXIT
curl --proto '=https' --fail --silent --show-error --location --retry 2 --max-time 60 \
    --output "$staged" "$source"
if ! printf '%s  %s\n' "$checksum" "$staged" | sha256sum --check --status; then
    echo 'The LazyCat file-picker download does not match its pinned SHA256.' >&2
    exit 1
fi
chmod 644 "$staged"
mv -- "$staged" "$content/$filename"
