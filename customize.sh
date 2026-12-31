#!/system/bin/sh
# APM 模块中心 - 安装脚本（Magisk / KernelSU / APatch 通用）

SKIPUNZIP=0

ui_print "- APM 模块中心 v1.2.0"
ui_print "- 正在校验文件..."

if [ ! -f "$MODPATH/webroot/index.html" ]; then
  ui_print "! 缺少 webroot/index.html，安装中止"
  abort "! 压缩包不完整"
fi

ui_print "- 设置 WebUI 权限"
set_perm_recursive "$MODPATH" 0 0 0755 0644

ui_print "- 准备数据目录 /data/adb/apm"
mkdir -p /data/adb/apm 2>/dev/null
chmod 0755 /data/adb/apm 2>/dev/null

ui_print "- 安装完成"
ui_print "- 打开方式：KernelSU / MMRL / KsuWebUI 中本模块 → 打开 WebUI"
