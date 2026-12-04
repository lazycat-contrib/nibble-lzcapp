# Nibble 懒猫微服版

[English](README.md)

Nibble 是自托管的 Git 代码片段库，支持版本历史，并通过插件同步 GitHub Gist 和 GitLab Snippets。本仓库将上游已发布的容器打包为懒猫应用，并负责商店发布。[Nibble 源码和独立部署包](https://github.com/ca-x/nibble)

amd64 包的 ID 为 `community.lazycat.app.nibble`，需要 LazyCat OS 1.5 或更高版本。应用以单实例部署，微服公开入口为 `/`，由 Nibble 管理片段的访问权限。浏览器可通过内置 LazyCat OIDC 登录，首次登录时按 Nibble 的注册策略确认账户。微服客户端沿用现有的网关免密登录。安装时可填写 GitHub Device Flow Client ID，以启用 Gist 同步。

浏览器 OIDC 登录会请求 `profile`。微服的身份提供方若使用自定义字段，可在安装参数里填写 OIDC 用户名字段或显示名字段。留空使用标准字段，已有 Nibble 用户继续使用自己的本地资料。

| 桌面端 | 移动端 |
| --- | --- |
| [片段库](docs/screenshots/desktop-library.png) | [片段库](docs/screenshots/mobile-library.png) |
| [编辑器](docs/screenshots/desktop-editor.png) | [片段详情](docs/screenshots/mobile-gist.png) |
| [关于](docs/screenshots/desktop-settings.png) | [关于](docs/screenshots/mobile-settings.png) |

## 构建和验证

```sh
tag=$(gh release view --repo ca-x/nibble --json tagName --jq .tagName)
scripts/verify-upstream.sh "$tag"
bash scripts/prepare-lazycat.sh
lzc-cli project build -o /tmp/nibble.lpk
lzc-cli lpk info /tmp/nibble.lpk
```

上游检查将稳定版 Git 标签解析为 `ca-x/nibble` 的提交，并输出经校验的 GHCR 索引和两个 Linux 平台的摘要。构建时下载懒猫文件选择器并校验固定的 SHA-256。

在已配置的 amd64 测试微服上，从 `lzc-cli box list` 选择设备并运行 `lzc-cli box switch <boxname>`。用 `lzc-cli lpk install /tmp/nibble.lpk` 安装，在微服客户端打开 Nibble。设备会拉取 Manifest 中记录的镜像。

- 验证未登录浏览器可访问 `/`，并通过 LazyCat OIDC 登录。用两个微服账号验证免密登录、各自的身份和私有片段权限。创建并编辑一个片段，重启应用后复查内容和版本历史。
- 分别从本机和网盘选文件上传，将单文件和 ZIP 保存到本机和网盘。验证可写的他人共享目录，核对 `/__lazycat_file_bridge/` 请求及选择器返回的 `Owner`，并检查取消选择和只读目录的结果。
- 验证 Git HTTP 的克隆与推送。部署参数有配置 GitHub Device Flow Client ID 时，再验证连接 GitHub 和 Gist 同步。运行故障可通过 `lzc-cli project info --release` 和 `lzc-cli project log --service nibble --release --follow=false` 查看。

## 发布

**Publish Nibble to both LazyCat stores** 每天 03:23 UTC 运行，也可从 `main` 手动触发。工作流从 GHCR 发现最新的稳定 SemVer 标签，将 amd64 镜像复制到懒猫镜像仓库，校验 OCI 索引与上游 Git 标签指向同一提交，然后将带版本号的 LPK 发布到本仓库和两家商店。稳定 Git 标签和镜像就绪后即可开始打包。Action 同步维护 `package.yml` 的版本以及 Manifest 中的镜像引用和上游标签注释。

勾选 `dry-run` 可预览发现的版本，勾选 `review-only` 可查询官方待审记录。官方待审版本相同或更新时，常规发布会暂停。已有官方待审且 GitHub Release 缺失时，可用 `repair-release` 补发 GitHub 产物，审核仍由官方商店处理。[官方开发者后台](https://developer.lazycat.cloud/manage)

运行 `scripts/capture-store-screenshots.sh`，传入新版 Nibble 二进制、上游标签、提交与二进制 SHA-256。脚本会校验版本和图片尺寸，并输出三张桌面、三张移动端 PNG 的目录。确认画面后将图片复制到 `docs/screenshots/`。

| Actions Secret | 用途 |
| --- | --- |
| `LZC_API_TOKEN` | 懒猫开发者 PAT，用于复制镜像和提交官方商店。 |
| `APPSTORE_URL` | 喵喵商店地址。 |
| `APPSTORE_TOKEN` | 喵喵商店发布凭据。 |
