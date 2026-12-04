#!/usr/bin/env bash
set -euo pipefail
umask 077

mode=capture
wait_seconds=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --check-only) mode=check; shift ;;
        --wait) wait_seconds=${2:?Expected a wait duration in seconds}; shift 2 ;;
        *) break ;;
    esac
done
if [[ $# -ne 4 || ! "$wait_seconds" =~ ^(0|[1-9][0-9]{0,4})$ ]]; then
    echo 'Usage: capture-store-screenshots.sh [--check-only] [--wait SECONDS] /path/to/nibble vX.Y.Z SOURCE_COMMIT BINARY_SHA256' >&2
    exit 2
fi

binary=$(realpath -m "$1")
tag=$2
revision=$3
digest=$4
browser=${AGENT_BROWSER:-agent-browser}
for cli in "$browser" curl git jq python3 sha256sum; do
    command -v "$cli" >/dev/null
done
if [[ ! "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ||
    ! "$revision" =~ ^[0-9a-f]{40}$ || ! "$digest" =~ ^[0-9a-f]{64}$ ]]; then
    echo 'Provide a stable tag, a full source commit and a binary SHA-256.' >&2
    exit 2
fi
wait_deadline=$((SECONDS + wait_seconds))
until [[ -x "$binary" ]] && printf '%s  %s\n' "$digest" "$binary" | sha256sum --check --status 2>/dev/null; do
    if (( SECONDS >= wait_deadline )); then
        printf 'No executable with the expected SHA-256 at %s\n' "$binary" >&2
        exit 1
    fi
    sleep 2
done
if [[ $("$binary" --version) != "nibble ${tag#v}" ]]; then
    echo 'The binary version differs from the supplied tag.' >&2
    exit 2
fi

scratch=$(mktemp -d /tmp/nibble-capture-state.XXXXXX)
export AGENT_BROWSER_SESSION="nibble-${scratch##*.}"
export AGENT_BROWSER_DEFAULT_TIMEOUT=15000
server_pid=''
output=''
complete=false

ab() {
    "$browser" --no-webmcp "$@"
}

cleanup() {
    if [[ -n "$server_pid" ]]; then
        kill "$server_pid" 2>/dev/null || true
        wait "$server_pid" 2>/dev/null || true
    fi
    ab close >/dev/null 2>&1 || true
    rm -rf -- "$scratch"
    if [[ -n "$output" && "$complete" == false ]]; then
        rm -rf -- "$output"
    fi
}
trap cleanup EXIT

port=$(python3 -c 'import socket; sock = socket.socket(); sock.bind(("127.0.0.1", 0)); print(sock.getsockname()[1])')
url="http://127.0.0.1:$port"
git_dir=$(dirname "$(command -v git)")
mkdir "$scratch/home"
env -i PATH="$git_dir:/usr/local/bin:/usr/bin:/bin" HOME="$scratch/home" \
    NIBBLE_DATA_DIR="$scratch/data" NIBBLE_HTTP_HOST=127.0.0.1 NIBBLE_HTTP_PORT="$port" \
    NIBBLE_SSH_GIT_ENABLED=disabled "$binary" >"$scratch/server.log" 2>&1 &
server_pid=$!

request() {
    curl --noproxy '*' --fail --silent --show-error --max-time 10 "$@"
}

deadline=$((SECONDS + 25))
until request "$url/healthcheck" >/dev/null 2>&1; do
    if (( SECONDS >= deadline )) || ! kill -0 "$server_pid" 2>/dev/null; then
        cat "$scratch/server.log" >&2
        exit 1
    fi
    sleep 0.25
done

python3 - "$scratch/account.json" <<'PY'
import json
import secrets
import sys

with open(sys.argv[1], 'w', encoding='utf-8') as out:
    json.dump({'username': 'nibble-demo', 'pass' + 'word': secrets.token_urlsafe(24)}, out)
PY
request -c "$scratch/cookies" -H 'Content-Type: application/json' \
    --data-binary "@$scratch/account.json" "$url/api/auth/register" >/dev/null
request -b "$scratch/cookies" -X PATCH -H 'Content-Type: application/json' \
    --data '{"display_name":"片段整理员"}' "$url/api/settings/account" |
    jq -e '.display_name == "片段整理员"' >/dev/null

seed() {
    local title=$1 description=$2 filename=$3 body=$4
    jq -n --arg title "$title" --arg description "$description" \
        --arg filename "$filename" --arg body "$body" \
        '{title:$title, description:$description, visibility:"public", topics:["demo"], files:{($filename):$body}}' |
        request -b "$scratch/cookies" -H 'Content-Type: application/json' --data-binary @- \
            "$url/api/gists" | jq -er '.id | strings | select(test("^[A-Za-z0-9_-]+$"))'
}

seed 'HTTP 健康检查' '记录接口验证命令和预期响应' 'health.sh' \
    $'#!/bin/sh\ncurl -fsS http://localhost:6157/healthcheck\n' >/dev/null
seed 'SQLite 备份步骤' '给自托管项目留一份恢复记录' 'backup.md' \
    $'# SQLite 备份\n\n1. 暂停写入\n2. 创建快照\n3. 验证备份\n' >/dev/null
seed 'Rust 最小示例' '保存一份可以快速运行的示例' 'main.rs' \
    $'fn main() {\n    println!("Hello, Nibble!");\n}\n' >/dev/null
gist_title='Git 常用命令'
gist=$(seed "$gist_title" '整理分支、查看工作区以及核对提交记录' 'git-notes.md' \
    $'# Git 工作区速查\n\n以下命令适用于普通本地仓库。\n\n```sh\ngit status --short\ngit log --oneline -5\ngit branch --list\n```\n\n确认工作区后再提交更改。\n')

awk -F '\t' '$6 == "nibble_session" { print $6 "=" $7; found=1 } END { if (!found) exit 1 }' \
    "$scratch/cookies" >"$scratch/browser-cookie"

if [[ "$mode" == capture ]]; then
    output=$(mktemp -d /tmp/nibble-store-shots.XXXXXX)
fi

ab open "$url" >/dev/null
ab cookies set --curl "$scratch/browser-cookie" --domain 127.0.0.1 >/dev/null
ab eval 'localStorage.setItem("nibble.preferences", JSON.stringify({ lang: "zh", theme: "light", indent: "2", lineNumbers: true }))' >/dev/null
ab set media light reduced-motion >/dev/null

visit() {
    local path=$1 ready=$2 filename=$3
    ab open "$url$path" >/dev/null
    ab wait --fn "document.documentElement.lang === 'zh-CN' && document.fonts.status === 'loaded' && document.querySelector('.brand img')?.naturalWidth > 0 && ($ready)" >/dev/null
    if [[ -n "$filename" ]]; then capture "$filename"; fi
}

capture() {
    local filename=$1
    ab wait --fn 'document.documentElement.scrollWidth <= window.innerWidth + 1' >/dev/null
    if [[ "$mode" == capture ]]; then
        ab screenshot --screenshot-format png "$output/$filename"
    else
        printf 'Checked %s\n' "$filename"
    fi
}

library="Array.from(document.querySelectorAll('.snippet-row')).some(row => row.innerText.includes('$gist_title'))"
detail="['$gist_title', '片段整理员'].every(value => document.querySelector('article.detail-screen')?.innerText.includes(value))"
appearance="Boolean(document.querySelector('.theme-options') && document.querySelector('.code-theme-select'))"
about="document.querySelector('.about-details code')?.textContent === '${tag#v}' && document.querySelector('.about-identity img')?.naturalWidth > 0"
mascot="document.querySelector('.mascot-button')?.textContent.includes('换个表情') && performance.getEntriesByType('resource').some(entry => entry.name.includes('/assets/nibble-mascot-') && entry.decodedBodySize > 0)"

search_match="Array.from(document.querySelectorAll('.snippet-matches a')).some(link => link.innerText.includes('git-notes.md') && link.innerText.includes('git status --short'))"
ab set viewport 1440 810 1 >/dev/null
visit "/gists/$gist?scope=mine&q=status" "($library) && ($detail) && ($search_match)" desktop-library.png
visit /settings/appearance "$appearance" ''
ab click '.code-theme-select' >/dev/null
ab find text 'One Dark' click --exact >/dev/null
ab wait --fn 'document.documentElement.dataset.codeTheme === "one-dark"' >/dev/null
ab open "$url/new" >/dev/null
ab wait --fn 'document.querySelector(".cm-content") && document.querySelector(".compose-submit button")?.textContent.includes("私密")' >/dev/null
ab fill '.file-name-field input' 'release-check.rs' >/dev/null
ab fill '.cm-content' $'fn main() {\n    let address = "http://127.0.0.1:6157/healthcheck";\n    println!("Checking Nibble at {address}");\n}\n' >/dev/null
ab fill '.editor-fields > label:nth-child(1) input' '发布前快速验证' >/dev/null
ab fill '.compose-path input' 'release-check' >/dev/null
ab fill '.editor-fields textarea' '检查实例健康状态，再确认发布版本。' >/dev/null
for topic in rust release; do
    ab fill '.compose-topic-input > input:not([type=hidden])' "$topic" >/dev/null
    ab press Enter >/dev/null
    ab wait --fn "Boolean(document.querySelector('.compose-topic-input input[name=topics][value=$topic]'))" >/dev/null
done
ab wait --fn 'document.documentElement.dataset.codeTheme === "one-dark" && Boolean(document.querySelector(".cm-foldGutter [title=折叠此行]"))' >/dev/null
ab eval 'document.activeElement?.blur()' >/dev/null
capture desktop-editor.png

visit /settings/about "($about) && ($mascot)" ''
for _ in 1 2 3 4; do ab click '.mascot-button' >/dev/null; done
ab wait --fn 'document.querySelector(".about-mascot [role=status]")?.textContent === "Nibble 在欢呼。"' >/dev/null
ab eval 'document.activeElement?.blur()' >/dev/null
capture desktop-settings.png

ab set viewport 390 844 2 >/dev/null
visit "/library/mine?q=status" "($library) && ($search_match)" mobile-library.png
visit "/gists/$gist?scope=mine" "$detail" mobile-gist.png
visit /settings/about "($about) && ($mascot)" ''
ab click '.mascot-button' >/dev/null
ab wait --fn 'document.querySelector(".about-mascot [role=status]")?.textContent === "Nibble 笑出了声。"' >/dev/null
ab eval 'document.activeElement?.blur()' >/dev/null
capture mobile-settings.png

visit /settings/administration "Boolean(document.querySelector('nav.detail-tabs'))" ''
ab find text '站点品牌' click --exact >/dev/null
ab wait --fn 'Boolean(document.querySelector(".site-branding input") && document.querySelector(".site-brand-preview"))' >/dev/null
ab find label '站点名称' fill 'Nibble 工作台' >/dev/null
ab wait --fn 'document.querySelector(".site-brand-preview strong")?.textContent === "Nibble 工作台"' >/dev/null

if [[ "$mode" == capture ]]; then
    python3 - "$output" <<'PY'
from pathlib import Path
import struct
import sys

root = Path(sys.argv[1])
files = sorted(root.glob('*.png'))
assert len(files) == 6, files
for path in files:
    with path.open('rb') as image:
        signature, header, width, height = struct.unpack('>8s8sII', image.read(24))
    expected = (1440, 810) if path.name.startswith('desktop-') else (780, 1688)
    assert signature == b'\x89PNG\r\n\x1a\n' and header[4:] == b'IHDR', path
    assert (width, height) == expected and path.stat().st_size <= 15 * 1024**2, path
    print(f'{path.name} {width}x{height}')
PY
    printf 'tag=%s\nsource_commit=%s\nbinary_sha256=%s\n' "$tag" "$revision" "$digest" >"$output/build.txt"
    (cd "$output" && sha256sum ./*.png >SHA256SUMS)
    printf 'Output: %s\n' "$output"
fi
complete=true
