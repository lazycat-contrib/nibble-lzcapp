#!/usr/bin/env bash
set -euo pipefail

tag=${1:?Expected an upstream stable release tag}
expected_digest=${2:-}
if [[ ! "$tag" =~ ^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
    echo 'Expected a stable Nibble tag such as v0.2.0.' >&2
    exit 1
fi
if [[ -n "$expected_digest" && ! "$expected_digest" =~ ^sha256:[0-9a-f]{64}$ ]]; then
    echo 'Expected an OCI index digest in sha256:<64 lowercase hex digits> format.' >&2
    exit 1
fi

repo=ca-x/nibble
api="https://api.github.com/repos/$repo"
registry=https://ghcr.io
fetch=(curl --proto '=https' --fail --silent --show-error --retry 2 --max-time 30)

github_fetch=("${fetch[@]}" -H 'Accept: application/vnd.github+json')
if [[ -n ${GH_TOKEN:-} ]]; then
    github_fetch+=(-H "Authorization: Bearer $GH_TOKEN")
fi

github() {
    if ! "${github_fetch[@]}" "$api/$1"; then
        printf 'GitHub upstream verification failed at %s.\n' "$1" >&2
        return 1
    fi
}

github "releases/tags/$tag" | jq -e --arg tag "$tag" '
    .tag_name == $tag and .draft == false and .prerelease == false and
    ([.assets[].name] | (index("SHA256SUMS") != null) and
                     (index("nibble-" + $tag + "-linux-amd64.tar.gz") != null))
' >/dev/null

ref=$(github "git/ref/tags/$tag")
for ((depth = 0; depth < 8; depth++)); do
    object=$(jq -er '.object | [.type, .sha] | @tsv' <<<"$ref")
    read -r kind revision <<<"$object"
    if [[ ! "$revision" =~ ^[0-9a-f]{40}$ ]]; then
        echo 'The upstream tag does not identify a Git object.' >&2
        exit 1
    fi
    case "$kind" in
        commit) break ;;
        tag) ref=$(github "git/tags/$revision") ;;
        *) echo 'The upstream tag does not resolve to a commit.' >&2; exit 1 ;;
    esac
done
if [[ "$kind" != commit ]]; then
    echo 'The upstream annotated tag chain exceeds eight objects.' >&2
    exit 1
fi

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
token=$("${fetch[@]}" --get "$registry/token" \
    --data-urlencode service=ghcr.io --data-urlencode "scope=repository:$repo:pull" |
    jq -er '.token | strings | select(length > 0)')
"${fetch[@]}" -H "Authorization: Bearer $token" \
    -H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json' \
    --dump-header "$scratch/headers" --output "$scratch/index.json" \
    "$registry/v2/$repo/manifests/$tag"
digest=$(awk 'tolower($1) == "docker-content-digest:" { sub(/\r$/, "", $2); print $2 }' "$scratch/headers")
actual="sha256:$(sha256sum "$scratch/index.json" | cut -d' ' -f1)"
if [[ "$digest" != "$actual" ]]; then
    echo 'The registry digest does not match the OCI index bytes.' >&2
    exit 1
fi
if [[ -n "$expected_digest" && "$digest" != "$expected_digest" ]]; then
    echo 'The current OCI index differs from the index verified on the device.' >&2
    exit 1
fi

jq -e --arg tag "$tag" --arg revision "$revision" '
    .annotations["org.opencontainers.image.version"] == $tag and
    .annotations["org.opencontainers.image.revision"] == $revision and
    ([.manifests[] | select(.platform.os == "linux") | .platform.architecture] | sort) == ["amd64", "arm64"] and
    ([.manifests[] | select(.platform.os == "linux") | .digest] |
        all(type == "string" and test("^sha256:[0-9a-f]{64}$")))
' "$scratch/index.json" >/dev/null || {
    echo 'The upstream OCI index has an unexpected tag, revision, or platform list.' >&2
    exit 1
}

printf 'Upstream commit %s\nVerified image %s/%s:%s@%s\n' "$revision" ghcr.io "$repo" "$tag" "$digest"
jq -r '.manifests[] | select(.platform.os == "linux") | "linux/\(.platform.architecture) \(.digest)"' "$scratch/index.json"
