# dsh-linux-install

在 Linux 上一键安装 [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness)（`dsh`）CLI 的脚本。

装完之后：

```bash
cd ~/work
dsh web --port 8787
```

浏览器打开 `http://127.0.0.1:8787`，在 **设置 → 模型** 里填 DeepSeek API Key 就能用。

> Linux 上没有桌面端安装包，这是官方形态（CLI + Web UI），功能完整。

## 快速开始

```bash
# 方式一：一条命令（走 gh-proxy 镜像，国内网络实测可用）
curl -fsSL https://gh-proxy.com/https://github.com/myj114119/dsh-linux-install/releases/latest/download/install.sh | bash

# 方式二：先下载、看过再跑（更稳妥）
curl -fsSL -o install.sh https://gh-proxy.com/https://github.com/myj114119/dsh-linux-install/releases/latest/download/install.sh
bash -n install.sh && bash install.sh

# 备用：jsDelivr CDN（按 tag 固定，不自动跟随新版本）
curl -fsSL -o install.sh https://cdn.jsdelivr.net/gh/myj114119/dsh-linux-install@v1.0.0/install.sh
```

常用参数：

```bash
bash install.sh --version 0.2.2-rc.5      # 指定版本
bash install.sh --prefix "$HOME/.local"   # 装到用户目录，不需要 root
bash install.sh --no-bwrap                # 跳过 bubblewrap
bash install.sh --yes                     # 无人值守
bash install.sh --help
```

## 脚本做了什么

1. 检查系统（仅 Linux），识别 apt / dnf / yum / pacman
2. 检查 Node.js ≥ **24.9**；不满足就用 **nvm** 安装 24.x（不改系统 node），官方源失败自动切 npmmirror
3. `npm install -g @deepseek-ai/dsh@0.2.2-rc.5`；全局目录不可写时自动装到 `~/.local`；registry 失败自动切 npmmirror
4. 安装 `bubblewrap`（dsh 在 Linux 上的沙箱 runner，缺了会导致命令被执行器以 `SANDBOX_UNAVAILABLE` 拒绝）
5. 打印下一步和路径提示

**幂等**：可以反复执行，已满足的步骤会跳过。

## 脚本不做什么

- 不写 API Key —— 在 Web UI 的「设置 → 模型」里填（密钥存在 `~/.dsh/.credentials.yaml`，只写不可读）
- 不注册 systemd、不自动启动、不后台常驻
- 不修改 npm 全局配置，不替换系统 Node
- 不动你的 shell 配置文件（PATH 只给提示，不自动写入）

## 卸载

```bash
npm uninstall -g @deepseek-ai/dsh   # 若装到了用户目录，加 --prefix "$HOME/.local"
rm -rf ~/.dsh                       # 会话、凭据、插件、配置都在这里（可选）
```

## 下载地址与镜像（实测）

国内网络实测的连通性：

| 域名 | 通 | 用途 |
|---|---|---|
| `api.github.com` | ✅ | gh 的 API 调用 |
| `uploads.github.com` | ✅ | Release 资产上传 |
| `github.com` | ❌ 超时 | 网页、`git push`、Release 直链 |
| `raw.githubusercontent.com` | ❌ | 仓库文件直链 |
| `objects.githubusercontent.com` | ❌ | Release 资产的实际下载域 |
| `gh-proxy.com` / `ghfast.top` | ✅ | GitHub 下载代理 |
| `cdn.jsdelivr.net` | ✅ | 仓库文件 CDN |

所以一键安装地址用镜像包装；Release 原始地址保留给能直连的网络：

```
https://github.com/myj114119/dsh-linux-install/releases/latest/download/install.sh
```

如果镜像也失效，最省事的办法是直接 `scp` 脚本过去（只有几台机器时不需要托管）。

## 测试状态

- 逻辑与语法经人工审查；**开发环境是 Windows，未在真实 Linux 上执行过**
- 首次使用建议先做语法检查再小范围试跑：

```bash
bash -n install.sh     # 只检查语法，不执行
bash install.sh --prefix "$HOME/.local"
```

- `apt` 分支为主要目标；`dnf` / `yum` / `pacman` 分支未实测
- Release 资产与镜像地址已实测：`gh-proxy`、`ghfast`、`jsDelivr` 三条均返回 200、字节数一致、**LF 未被转成 CRLF**

## 离线 / 内网机器

目标机器不能上外网时，脚本里的 nvm 和 npm 都会失败。离线方案：

```bash
# 联网机器上
npm pack @deepseek-ai/dsh@0.2.2-rc.5            # 得到 tgz，但依赖仍需一并打包
npm pack @deepseek-ai/dsh@0.2.2-rc.5 --pack-destination ./offline
# 更省事的做法：直接打包整个 Node 24 运行时 + 已安装的 node_modules
tar czf dsh-offline.tar.gz ~/.nvm/versions/node/v24.*/ ~/.local/lib/node_modules/@deepseek-ai
```

拷贝过去解包、配好 PATH 即可，不需要联网安装。需要的话我可以补一个 `install-offline.sh`。

## 维护（本仓库的实际做法）

这个仓库第一次提交时 `github.com:443` 超时，`git push` 不可用，所以改用 **GitHub API 提交**（等价于 push，产生正常 commit）：

```powershell
$repo = "myj114119/dsh-linux-install"
$b64  = [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD/install.sh"))
$sha  = (gh api "repos/$repo/contents/install.sh" | ConvertFrom-Json).sha

gh api --method PUT "repos/$repo/contents/install.sh" `
  -f "message=fix: ..." -f "content=$b64" -f "sha=$sha"
```

发新版本：

```bash
gh release create v1.0.1 install.sh --title "v1.0.1" --notes "..."
```

> `gh release` 走 `api.github.com` 与 `uploads.github.com`，这两个域名在受限网络下是通的，所以**发版不受影响**，只有 `git push` 受影响。
> 网络正常时，`git push` + `gh release` 仍是更顺手的组合。

## License

MIT
