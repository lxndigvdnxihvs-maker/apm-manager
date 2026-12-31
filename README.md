# APM 模块中心

Magisk / KernelSU / APatch 通用的模块更新检测 + WebUI 模块商店。

> **AI 辅助生成声明**：本模块的代码与文档（包括 WebUI、action.sh、构建脚本及本 README）由 AI 辅助生成和编写，并在用户指导下进行调整与测试。请自行审查代码后再使用或分发。

## 功能

- **Miuix 风格界面**：界面按 [compose-miuix-ui/miuix](https://github.com/compose-miuix-ui/miuix) 的配色、圆角、字号、卡片与悬浮 TabRow 导航重写，支持模块搜索。
- **自动读取已安装模块**：扫描 `/data/adb/modules/*/module.prop`，显示名称、版本、作者、状态。
- **版本检测**：读取每个模块 `module.prop` 里的 `updateJson`，拉取其中的 `version / versionCode / zipUrl`，与本地版本比对，较新就标记「可更新」。
- **WebUI 商店**：预置 LSPosed、Zygisk Next、HMA-OSS、NoMount 四个模块。LSPosed 已不在 GitHub 发版，直接读官方更新源 `https://lsposed.zip/update.json`；其余三个走 GitHub Releases。点右下角 `+` 输入 GitHub 仓库链接（或 `update.json` 链接）即可添加，最多 999 个。
- **来源真实**：版本号、作者、下载地址都实时取自 GitHub Releases / updateJson，不是写死的。
- **自动监测更新**：WebUI 打开期间每 5 分钟复查一次已安装模块并提示可更新项。需要代理解决 GitHub 打不开时，手动点右上角「启动sign-box代理」按钮启动 `io.nekohasekai.sfa`（`am start -a android.intent.action.MAIN -n io.nekohasekai.sfa/io.nekohasekai.sfa.compose.MainActivity`），由 SFA 自动开启代理。可在「主题设置 → 模块 → 自动监测更新」关闭自动检测。

- **README 渲染**：支持 Markdown/受限 HTML、图片与超链接；相对语言的 README 链接可在页内切换。仅英文的 README 会显示「微软翻译」按钮，点击后调用微软翻译接口翻译正文（可切换回原文）。

## 安装

1. 下载 Release 里的 `apm-v1.2.2.zip`。
2. Magisk：模块 → 从本地安装；KernelSU / APatch：模块 → 安装。
3. 重启（本模块没有常驻脚本，其实不重启也能用，重启只是让状态栏干净些）。

## 仓库与协议

- GitHub：[lxndigvdnxihvs-maker/apm-manager](https://github.com/lxndigvdnxihvs-maker/apm-manager)
- 开源协议：GPL-3.0-only（见 [LICENSE](LICENSE)）

## 打开 WebUI

- **KernelSU / APatch**：模块列表里找到「APM 模块中心」→ 打开。
- **Magisk**：自身不带 WebUI，需要装 **MMRL** 或 **KsuWebUI**，在里面打开本模块。

## 命令行更新（action.sh）

Magisk / KernelSU / APatch 的模块页面里点击「操作 / Action」会执行 `action.sh`：

1. 终端提示后，按 **音量上键** 继续，按 **音量下键** 取消。
2. 自动扫描所有已安装模块声明的 `updateJson`，检查是否有新版本；检测失败时会启动 sing-box 代理后重试。
3. 发现更新时启动 sing-box 代理，再访问 `update.json` 里的 `zipUrl` 下载模块 zip，终端显示下载进度。
4. 自动调用 KernelSU (`/data/adb/ksud`)、APatch (`/data/adb/apd`) 或 Magisk (`magisk --install-module`) 安装模块，并在终端展示完整安装输出。

代理应用使用 sing-box for Android（包名 `io.nekohasekai.sfa`，Activity `io.nekohasekai.sfa.compose.MainActivity`）；sing-box 项目地址：
[https://github.com/sagernet/sing-box](https://github.com/sagernet/sing-box)

## 关于 updateJson

模块的更新信息来自它自己 `module.prop` 的 `updateJson`，格式：

```json
{
  "version": "v1.9.2",
  "versionCode": 7024,
  "zipUrl": "https://example.com/module.zip",
  "changelog": "更新说明"
}
```

比较规则：两边 `versionCode` 都是数字就比数字，否则按版本号里的数字段逐段比较。

没有声明 `updateJson` 的模块会显示「无法检测更新」，这是正常的——模块作者没提供更新源。

### 两种数据源

| 类型 | 例子 | 说明 |
|---|---|---|
| GitHub 仓库 | `Dr-TSNG/ZygiskNext` | 取 `/releases/latest`，版本、作者、zip 都从 Release 里读 |
| update.json | `https://lsposed.zip/update.json` | 直接读 `version / versionCode / zipUrl / changelog`，适合已经搬离 GitHub 的模块 |

`zipUrl` 指向网页也支持（LSPosed 的 `zipUrl` 就是 `https://lsposed.zip`），按钮会显示「前往下载」。

`changelog` 既可以是文本，也可以是链接。是链接时 WebUI 会自己拉取并内嵌显示——装了模块、有 Shell 桥接的情况下走系统 `curl`，不受跨域限制；纯浏览器预览时如果对方没开 CORS，会退化成「在浏览器打开 changelog」按钮。

## 数据保存

- 订阅列表存在 `/data/adb/apm/subscriptions.json`（WebUI 有 Shell 桥接时），否则退回浏览器 localStorage。
- 网络请求结果缓存 10 分钟，点右上角刷新可强制重新拉取。

## 限制

- 只做检测和跳转，**不会自动下载安装**（自动安装需要管理器配合，容易出问题）。
- GitHub 未登录接口限流 60 次/小时，加很多模块时可能触发，稍等即可。
- 无 Shell 桥接时（例如直接在浏览器打开 `index.html`）会进入演示模式，已安装列表是示例数据。

## 目录

```
apm/
├── module.prop          # 模块信息（updateJson 在这里）
├── customize.sh         # 安装脚本
├── update.json          # 本模块自己的更新源模板
├── META-INF/            # Magisk 老版本安装入口
└── webroot/index.html   # WebUI（单文件，无外部依赖）
```
