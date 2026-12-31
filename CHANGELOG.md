# APM 模块中心 更新日志

## v1.2.2
- 修复 KernelSU / KernelSU Next 更新对话框中不显示更新说明的问题：`update.json` 的 `changelog` 改为指向本文件的 URL，由模块管理器拉取并渲染 Markdown。
- 更新说明现在包含每个版本的变更内容。

## v1.2.1
- LSPosed 的已安装模块卡片和订阅卡片使用专属图标，替换大号“L”首字母。
- 新增模块搜索、页面大标题切换等 Miuix 风格界面细节。

## v1.2.0
- 按 compose-miuix-ui/miuix 重写 WebUI：32sp 大标题、Miuix 配色与字号、16dp 卡片、悬浮胶囊 Tab 导航、偏好设置行、Miuix 开关/按钮/输入框/底部弹层。
- 已安装页面新增模块搜索框。

## v1.1.2
- README 增加 AI 辅助生成声明。

## v1.1.1
- 修复 `action.sh` 在 sing-box 已经运行时仍重复拉起 SFA 的问题。

## v1.1.0
- 新增 `action.sh`：扫描已安装模块的 `updateJson`，检测失败时启动 sing-box 代理重试；发现更新后通过代理下载并调用 KernelSU / APatch / Magisk 安装程序。
- 增加 APatch 适配说明，README 添加 sing-box 项目链接。

## v1.0.0
- 首个版本：自动扫描已安装模块、读取 `updateJson` 检测更新、WebUI 模块商店（预置 4 个、最多 999 个）。
