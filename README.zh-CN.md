# Nibble 懒猫微服版

[English](README.md)

Nibble 是自托管的 Git 代码片段库，支持版本历史和 GitHub Gist 同步。本仓库将上游已发布的容器打包为懒猫应用，并负责商店发布。[Nibble 源码和独立部署包](https://github.com/ca-x/nibble)

amd64 包的 ID 为 `community.lazycat.app.nibble`，需要 LazyCat OS 1.5 或更高版本。打开应用即使用当前微服账号登录。安装时可填写 GitHub Device Flow Client ID，以启用 Gist 同步。

| 桌面端 | 移动端 |
| --- | --- |
| [片段库](docs/screenshots/desktop-library.png) | [片段库](docs/screenshots/mobile-library.png) |
| [编辑器](docs/screenshots/desktop-editor.png) | [片段详情](docs/screenshots/mobile-gist.png) |
| [设置](docs/screenshots/desktop-settings.png) | [设置](docs/screenshots/mobile-settings.png) |

## 构建和验证

```sh
scripts/verify-upstream.sh v0.1.0
bash scripts/prepare-lazycat.sh
lzc-cli project build -o /tmp/nibble-v0.1.0.lpk
```

上游检查将公开发行标签解析为 `ca-x/nibble` 的实际 Git 提交，并校验 GHCR 镜像索引摘要、源码提交和 Linux 架构。构建时下载懒猫文件选择器并验证固定的 SHA-256。将 LPK 安装到 amd64 微服后，可检查网关登录、重启后的数据持久化，以及通过懒猫共享存储选择和下载文件。

## 发布

从 `main` 手动运行 **Publish Nibble to both LazyCat stores**，填写 `release-tag=v0.1.0`。试运行会先检查公开的上游发行版和镜像。设备验证完成后，勾选 `device-verified` 并关闭 `dry-run`，即可将镜像送入懒猫镜像仓库，并向官方商店和喵喵商店提交同一个已校验的 `community.lazycat.app.nibble-v0.1.0.lpk`。GitHub Release 和 LPK 归本打包仓库维护，官方商店需要审核。

| Actions Secret | 用途 |
| --- | --- |
| `LZC_API_TOKEN` | 懒猫开发者 PAT，用于复制镜像和提交官方商店。 |
| `APPSTORE_URL` | 喵喵商店地址。 |
| `APPSTORE_TOKEN` | 喵喵商店发布凭据。 |

首次发布固定使用 `v0.1.0`。下一次发布需同步更新 `.github/workflows/lazycat.yml` 和 `.github/lazycat-action.yml` 中的版本选择。
