# Nibble for LazyCat

[简体中文](README.zh-CN.md)

Nibble is a self-hosted Git snippet library with revision history and plugins for GitHub Gist and GitLab Snippets. This repository packages the published Nibble container for LazyCat and handles its store releases. [Nibble source and standalone releases](https://github.com/ca-x/nibble)

The amd64 package uses `community.lazycat.app.nibble` and requires LazyCat OS 1.5 or later. Nibble runs as a single instance with `/` open at the LazyCat gateway and applies its own gist permissions. Browsers can sign in with LazyCat OpenID Connect. First-time users confirm their accounts under Nibble's registration policy. The LazyCat client can continue using gateway sign-in. Set the optional GitHub Device Flow client ID during installation to enable Gist sync.

Browser OIDC sign-in requests `profile`. If the provider exposes custom fields, set the OIDC username or display name claim in the deployment options. Blank values use standard profile claims. Existing accounts keep their local profile.

| Desktop | Mobile |
| --- | --- |
| [Library](docs/screenshots/desktop-library.png) | [Library](docs/screenshots/mobile-library.png) |
| [Editor](docs/screenshots/desktop-editor.png) | [Snippet](docs/screenshots/mobile-gist.png) |
| [About](docs/screenshots/desktop-settings.png) | [About](docs/screenshots/mobile-settings.png) |

## Build and verify

```sh
tag=$(gh release view --repo ca-x/nibble --json tagName --jq .tagName)
scripts/verify-upstream.sh "$tag"
bash scripts/prepare-lazycat.sh
lzc-cli project build -o /tmp/nibble.lpk
lzc-cli lpk info /tmp/nibble.lpk
```

The upstream check resolves the stable Git tag to its `ca-x/nibble` commit and prints the verified GHCR index and both Linux platform digests. The build fetches the LazyCat file picker and verifies its pinned SHA-256.

Choose a configured amd64 test device from `lzc-cli box list` with `lzc-cli box switch <boxname>`. Install the test package with `lzc-cli lpk install /tmp/nibble.lpk` and open Nibble in the LazyCat client. The device pulls the image recorded in the manifest.

- Open `/` in a browser before signing in, then verify LazyCat OpenID Connect. Use two LazyCat accounts to check gateway sign-in, identity, and private snippet permissions. Create and edit a snippet, then restart the app and confirm its contents and history persist.
- Upload using both the local and LazyCat file pickers. Save an individual file and a ZIP both locally and to LazyCat. Check that saving to another user's writable shared directory uses `/__lazycat_file_bridge/` with the selector's `Owner` header. Check cancellation and a read-only shared directory as well.
- Check clone and push over Git HTTP. Verify GitHub sign-in and Gist sync if the optional Device Flow client ID is configured. Use `lzc-cli project info --release` and `lzc-cli project log --service nibble --release --follow=false` for runtime diagnostics.

## Publish

**Publish Nibble to both LazyCat stores** runs daily at 03:23 UTC. Run it from `main` to check for updates immediately. It selects the latest stable SemVer tag from GHCR, copies the amd64 image to the LazyCat registry, checks that the OCI index identifies the same commit as the upstream Git tag, and publishes the versioned LPK to this repository and both stores. Packaging can start as soon as the stable Git tag and image are available. The Action maintains `package.yml` and the manifest image and upstream comment together.

Select `dry-run` to preview the discovered version without copying or publishing. Select `review-only` to check for an official review. An official review for the same or a newer version pauses normal publication. Use `repair-release` to recover a missing GitHub Release while an official review is pending. The official store decides whether it can accept a submission in that state. [LazyCat developer portal](https://developer.lazycat.cloud/manage)

Run `scripts/capture-store-screenshots.sh` with a versioned Nibble binary, the upstream tag and commit, and the binary SHA-256. Review its three desktop and three mobile PNGs before copying them into `docs/screenshots/`. The script prints their directory and verifies the version and image dimensions.

| Actions secret | Purpose |
| --- | --- |
| `LZC_API_TOKEN` | LazyCat developer PAT for registry delivery and official submission. |
| `APPSTORE_URL` | MiaoMiao store URL. |
| `APPSTORE_TOKEN` | MiaoMiao store publishing token. |
