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
# 方式一：直接跑（推荐用 Release 资产地址，见下方「为什么不用 raw」）
curl -fsSL https://github.com/myj114119/dsh-linux-install/releases/latest/download/install.sh | bash

# 方式二：下载后运行（能看清内容，更稳妥）
curl -fsSLO https://github.com/myj114119/dsh-linux-install/releases/latest/download/install.sh
bash install.sh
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

## 为什么用 Release 而不是 raw

GitHub 的网页、`git clone/push`、Release 下载一般不需要翻墙就能用（可能慢）。
真正不稳定的是 `raw.githubusercontent.com` 这个子域名，所以**别把一键安装地址写成 raw 链接**。

`github.com/.../releases/download/...` 属于另一条路径，通常可用；发布时把 `install.sh` 作为 Release 附件上传，别只放在仓库里。

如果还是慢，可以：

- 用 Gitee 镜像仓库（国内快，但需要实名和审核）
- 或把脚本直接 `scp` 到目标机器（只有几台机器时最省事，其实不需要托管）

## 测试状态

- 逻辑与语法经人工审查；**开发环境是 Windows，未在真实 Linux 上执行过**
- 首次使用建议先做语法检查再小范围试跑：

```bash
bash -n install.sh     # 只检查语法，不执行
bash install.sh --prefix "$HOME/.local"
```

- `apt` 分支为主要目标；`dnf` / `yum` / `pacman` 分支未实测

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

## 发布

```bash
cd dsh-linux-install
git init -b main
git add .
git commit -m "feat: one-click installer for dsh on Linux"

git remote add origin https://github.com/myj114119/dsh-linux-install.git
git push -u origin main

# 有 gh CLI 时，顺手把脚本发成 Release 资产
gh release create v1.0.0 install.sh --title "v1.0.0" --notes "首个版本：Node 24 自动安装 + dsh 0.2.2-rc.5"
```

## License

MIT
