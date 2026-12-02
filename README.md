# Nibble for LazyCat

[简体中文](README.zh-CN.md)

Nibble is a self-hosted Git snippet library with revision history and GitHub Gist sync. This repository packages the published Nibble container for LazyCat and handles its store releases. [Nibble source and standalone releases](https://github.com/ca-x/nibble)

The amd64 package uses `community.lazycat.app.nibble` and requires LazyCat OS 1.5 or later. Open Nibble to sign in with your LazyCat account. Set the optional GitHub Device Flow client ID during installation to enable Gist sync.

| Desktop | Mobile |
| --- | --- |
| [Library](docs/screenshots/desktop-library.png) | [Library](docs/screenshots/mobile-library.png) |
| [Editor](docs/screenshots/desktop-editor.png) | [Snippet](docs/screenshots/mobile-gist.png) |
| [Settings](docs/screenshots/desktop-settings.png) | [Settings](docs/screenshots/mobile-settings.png) |

## Build and verify

```sh
scripts/verify-upstream.sh v0.1.0
bash scripts/prepare-lazycat.sh
lzc-cli project build -o /tmp/nibble-v0.1.0.lpk
```

The upstream check resolves the public release tag to its `ca-x/nibble` commit and verifies the GHCR index digest, source revision and Linux platforms. The build fetches the LazyCat file picker and verifies its pinned SHA-256. Install the LPK on an amd64 device to check gateway sign-in, persistence after restart, and file selection and downloads through LazyCat shared storage.

## Publish

Run **Publish Nibble to both LazyCat stores** from `main` with `release-tag=v0.1.0`. The dry run checks the public upstream release and image first. After device verification, mark `device-verified` and disable `dry-run` to deliver the image to the LazyCat registry and submit the verified `community.lazycat.app.nibble-v0.1.0.lpk` to the official and MiaoMiao stores. The GitHub Release and LPK belong to this packaging repository. The official store submission enters review.

| Actions secret | Purpose |
| --- | --- |
| `LZC_API_TOKEN` | LazyCat developer PAT for registry delivery and official submission. |
| `APPSTORE_URL` | MiaoMiao store URL. |
| `APPSTORE_TOKEN` | MiaoMiao store publishing token. |

The first rollout is pinned to `v0.1.0`. Update the selected version in `.github/workflows/lazycat.yml` and `.github/lazycat-action.yml` for the next release.
