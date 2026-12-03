# Nibble 懒猫微服版

[English](README.md)

Nibble 是自托管的 Git 代码片段库，支持版本历史，并通过插件同步 GitHub Gist 和 GitLab Snippets。本仓库将上游已发布的容器打包为懒猫应用，并负责商店发布。[Nibble 源码和独立部署包](https://github.com/ca-x/nibble)

amd64 包的 ID 为 `community.lazycat.app.nibble`，需要 LazyCat OS 1.5 或更高版本。应用以单实例部署，微服公开入口为 `/`，由 Nibble 管理片段的访问权限。浏览器可通过内置 LazyCat OIDC 登录，首次登录时按 Nibble 的注册策略确认账户。微服客户端沿用现有的网关免密登录。安装时可填写 GitHub Device Flow Client ID，以启用 Gist 同步。

浏览器 OIDC 登录会请求 `profile`。微服的身份提供方若使用自定义字段，可在安装参数里填写 OIDC 用户名字段或显示名字段。留空使用标准字段，已有 Nibble 用户继续使用自己的本地资料。

| 桌面端 | 移动端 |
| --- | --- |
| [片段库](docs/screenshots/desktop-library.png) | [片段库](docs/screenshots/mobile-library.png) |
| [编辑器](docs/screenshots/desktop-editor.png) | [片段详情](docs/screenshots/mobile-gist.png) |
| [同步插件](docs/screenshots/desktop-settings.png) | [站点品牌](docs/screenshots/mobile-settings.png) |

## 构建和验证

```sh
scripts/verify-upstream.sh v0.3.3
bash scripts/prepare-lazycat.sh
lzc-cli project build -o /tmp/nibble-v0.3.3.lpk
lzc-cli lpk info /tmp/nibble-v0.3.3.lpk
```

上游检查将公开发行标签解析为 `ca-x/nibble` 的 Git 提交，并输出经校验的 GHCR 索引与两个 Linux 平台的摘要。记录索引摘要供正式发布使用。构建时下载懒猫文件选择器并校验固定的 SHA-256。

在已配置的 amd64 测试微服上，从 `lzc-cli box list` 选择设备并运行 `lzc-cli box switch <boxname>`。用 `lzc-cli lpk install /tmp/nibble-v0.3.3.lpk` 安装，在微服客户端打开 Nibble。测试 LPK 使用公开 GHCR 镜像，设备需要能拉取它。

- 验证未登录浏览器可访问 `/`，并通过 LazyCat OIDC 登录。用两个微服账号验证免密登录、各自的身份和私有片段权限。创建并编辑一个片段，重启应用后复查内容和版本历史。
- 分别从本机和网盘选文件上传，将单文件和 ZIP 保存到本机和网盘。验证可写的他人共享目录，核对 `/__lazycat_file_bridge/` 请求及选择器返回的 `Owner`，并检查取消选择和只读目录的结果。
- 验证 Git HTTP 的克隆与推送。部署参数有配置 GitHub Device Flow Client ID 时，再验证连接 GitHub 和 Gist 同步。运行故障可通过 `lzc-cli project info --release` 和 `lzc-cli project log --service nibble --release --follow=false` 查看。

## 发布

从 `main` 手动运行 **Publish Nibble to both LazyCat stores**。可先勾选 `review-only`，查询包 ID 对应的官方待审版本。此模式可在上游发版前运行。已结束的审核记录在官方开发者后台查看。[官方开发者后台](https://developer.lazycat.cloud/manage)

`release-tag` 默认为 `v0.3.3`，`dry-run` 默认开启，检查公开的上游发行版和镜像。核对发行镜像并准备截图后，保持 `review-only` 关闭，填入核对过的 `verified-index-digest`，再关闭 `dry-run`。工作流会先重新校验摘要和凭据可用性，再将镜像复制到懒猫镜像仓库，打包并向两家商店提交同一个 `community.lazycat.app.nibble-v0.3.3.lpk`。GitHub Release 和 LPK 归本打包仓库维护。官方待审版本相同或更新时会暂停。已有旧版待审时，是否接受新版提交由官方商店决定。

运行 `scripts/capture-store-screenshots.sh`，传入新版 Nibble 二进制、上游标签、提交与二进制 SHA-256。脚本会校验版本和图片尺寸，并输出三张桌面、三张移动端 PNG 的目录。确认画面后将图片复制到 `docs/screenshots/`。

| Actions Secret | 用途 |
| --- | --- |
| `LZC_API_TOKEN` | 懒猫开发者 PAT，用于复制镜像和提交官方商店。 |
| `APPSTORE_URL` | 喵喵商店地址。 |
| `APPSTORE_TOKEN` | 喵喵商店发布凭据。 |

下一次发布需同步更新工作流、Action 的镜像标签过滤条件、`package.yml` 版本和 Manifest 的上游镜像标签，再核对发行镜像并更新对应版本的截图。
