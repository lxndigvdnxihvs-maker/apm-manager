#!/system/bin/sh
# APM 模块中心 - Magisk / KernelSU / APatch 模块页「操作 / Action」脚本
# 检查所有已安装模块的 updateJson，发现更新后通过 sing-box(SFA) 代理下载并安装。
# 音量上键 = 继续，音量下键 = 取消。

PATH=/data/adb/ksu/bin:/data/adb/magisk:/system/bin:/system/xbin:$PATH

WORK=/data/adb/apm
CACHE="$WORK/action-cache"
UPDATES="$CACHE/updates.txt"
FAILED="$CACHE/failed.txt"
RETRY="$CACHE/retry.txt"
mkdir -p "$CACHE" 2>/dev/null

SFA_PKG=io.nekohasekai.sfa
SFA_ACTIVITY=io.nekohasekai.sfa.compose.MainActivity
SFA_STARTED=0
INSTALLER=""
INSTALLER_NAME=""
OK_COUNT=0
TOTAL_COUNT=0
INDEX=0

echo "======================================"
echo " APM 模块更新（Magisk / KernelSU / APatch）"
echo "======================================"
echo

prop_get() {
    [ -f "$1" ] || return 0
    sed -n "s/^[[:space:]]*$2=//p" "$1" 2>/dev/null | tr -d '\r' | head -n 1
}

is_num() {
    case "$1" in
        ''|*[!0-9]*) return 1 ;;
        *) return 0 ;;
    esac
}

json_get_str() {
    tr -d '\r\n' < "$1" 2>/dev/null | \
        sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

json_get_int() {
    tr -d '\r\n' < "$1" 2>/dev/null | \
        sed -n 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p' | head -n 1
}

ver_gt() {
    # 返回 0 表示 $1 比 $2 新
    _va=$(printf '%s' "$1" | sed 's/^[^0-9]*//; s/[^0-9][^0-9]*/ /g')
    _vb=$(printf '%s' "$2" | sed 's/^[^0-9]*//; s/[^0-9][^0-9]*/ /g')
    while [ -n "$_va" ] || [ -n "$_vb" ]; do
        _x=${_va%% *}
        [ "$_x" = "$_va" ] && _va='' || _va=${_va#* }
        _y=${_vb%% *}
        [ "$_y" = "$_vb" ] && _vb='' || _vb=${_vb#* }
        [ -z "$_x" ] && _x=0
        [ -z "$_y" ] && _y=0
        if [ "$_x" -gt "$_y" ] 2>/dev/null; then return 0; fi
        if [ "$_x" -lt "$_y" ] 2>/dev/null; then return 1; fi
    done
    return 1
}

is_newer() {
    # $1 当前 versionCode, $2 最新 versionCode, $3 当前版本, $4 最新版本
    if is_num "$1" && is_num "$2"; then
        [ "$2" -gt "$1" ]
        return $?
    fi
    ver_gt "$4" "$3"
}

fetch_url() {
    # $1 url, $2 output
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --connect-timeout 10 --max-time 25 "$1" -o "$2" >/dev/null 2>&1
    elif command -v wget >/dev/null 2>&1; then
        wget -q -T 10 -O "$2" "$1" >/dev/null 2>&1
    else
        return 1
    fi
}

download_file() {
    # $1 url, $2 output，终端直接显示下载进度
    if command -v curl >/dev/null 2>&1; then
        curl -fL --progress-bar --connect-timeout 15 --max-time 900 -o "$2" "$1"
    elif command -v wget >/dev/null 2>&1; then
        wget -O "$2" "$1"
    else
        return 1
    fi
}

sfa_running() {
    # sing-box 已经在运行时不要再次拉起，避免把用户从当前界面切走
    if command -v pidof >/dev/null 2>&1; then
        pidof io.nekohasekai.sfa >/dev/null 2>&1 && return 0
    fi
    for _proc_file in /proc/[0-9]*/cmdline; do
        [ -r "$_proc_file" ] || continue
        _proc_cmd=$(tr '\0' ' ' < "$_proc_file" 2>/dev/null)
        case "$_proc_cmd" in
            *io.nekohasekai.sfa*) return 0 ;;
        esac
    done
    return 1
}

launch_sfa() {
    if [ "$SFA_STARTED" = "1" ]; then return 0; fi
    SFA_STARTED=1
    if sfa_running; then
        echo
        echo ">>> sing-box 已在运行，跳过启动"
        return 0
    fi
    echo
    echo ">>> 正在启动 sing-box (SFA) 代理..."
    if command -v am >/dev/null 2>&1; then
        am start -a android.intent.action.MAIN -n "$SFA_PKG/$SFA_ACTIVITY" >/dev/null 2>&1
    else
        /system/bin/am start -a android.intent.action.MAIN -n "$SFA_PKG/$SFA_ACTIVITY" >/dev/null 2>&1
    fi
    echo "    等待代理连接..."
    sleep 6
}

wait_volume_key() {
    # 返回 0 = 音量上（确认），1 = 音量下（取消），2 = 无法读取
    if command -v getevent >/dev/null 2>&1; then
        GETEVENT=getevent
    elif [ -x /system/bin/getevent ]; then
        GETEVENT=/system/bin/getevent
    else
        echo "! 未找到 getevent，无法读取音量键"
        return 2
    fi
    while :; do
        _ev=$($GETEVENT -lc 1 2>/dev/null)
        case "$_ev" in
            *KEY_VOLUMEUP*) return 0 ;;
            *KEY_VOLUMEDOWN*) return 1 ;;
        esac
    done
}

detect_manager() {
    if [ -x /data/adb/ksud ]; then
        INSTALLER_NAME=KernelSU
    elif command -v ksud >/dev/null 2>&1; then
        INSTALLER_NAME=KernelSU
    elif [ -x /data/adb/apd ]; then
        INSTALLER_NAME=APatch
    elif command -v apd >/dev/null 2>&1; then
        INSTALLER_NAME=APatch
    elif command -v magisk >/dev/null 2>&1; then
        INSTALLER_NAME=Magisk
    elif [ -x /data/adb/magisk/magisk64 ]; then
        INSTALLER_NAME=Magisk
    else
        INSTALLER_NAME=""
    fi
}

run_installer() {
    _zip=$1
    case "$INSTALLER_NAME" in
        KernelSU)
            if [ -x /data/adb/ksud ]; then
                /data/adb/ksud module install "$_zip"
            else
                ksud module install "$_zip"
            fi
            ;;
        APatch)
            if [ -x /data/adb/apd ]; then
                /data/adb/apd module install "$_zip"
            else
                apd module install "$_zip"
            fi
            ;;
        Magisk)
            if command -v magisk >/dev/null 2>&1; then
                magisk --install-module "$_zip"
            else
                /data/adb/magisk/magisk64 --install-module "$_zip"
            fi
            ;;
        *)
            return 1
            ;;
    esac
}

check_module() {
    # $1 模块目录, $2 id, $3 名称, $4 当前版本, $5 当前 versionCode, $6 updateJson
    _dir=$1
    _id=$2
    _name=$3
    _cur=$4
    _curcode=$5
    _url=$6
    echo "[检查] $_name ($_id) 当前 $_cur"
    _tmp="$CACHE/update-$_id.json"
    rm -f "$_tmp"
    if ! fetch_url "$_url" "$_tmp"; then
        echo "  ! 获取更新源失败：$_url"
        printf '%s|%s|%s|%s|%s|%s\n' "$_dir" "$_id" "$_name" "$_cur" "$_curcode" "$_url" >> "$FAILED"
        rm -f "$_tmp"
        return 0
    fi
    _newver=$(json_get_str "$_tmp" version)
    _newcode=$(json_get_int "$_tmp" versionCode)
    if [ -z "$_newcode" ]; then
        _newcode=$(json_get_str "$_tmp" versionCode)
    fi
    _zip=$(json_get_str "$_tmp" zipUrl)
    if [ -z "$_newver" ] && [ -z "$_newcode" ]; then
        echo "  ! update.json 解析失败"
        printf '%s|%s|%s|%s|%s|%s\n' "$_dir" "$_id" "$_name" "$_cur" "$_curcode" "$_url" >> "$FAILED"
        rm -f "$_tmp"
        return 0
    fi
    if [ -z "$_zip" ]; then
        echo "  ! update.json 缺少 zipUrl"
        rm -f "$_tmp"
        return 0
    fi
    if is_newer "$_curcode" "$_newcode" "$_cur" "$_newver"; then
        echo "  ↑ 发现新版本：$_newver"
        printf '%s|%s|%s|%s|%s|%s\n' "$_dir" "$_id" "$_name" "$_cur" "$_newver" "$_zip" >> "$UPDATES"
    else
        echo "  ✓ 已是最新"
    fi
    rm -f "$_tmp"
}

scan_all() {
    : > "$UPDATES"
    : > "$FAILED"
    TOTAL_COUNT=0
    for _dir in /data/adb/modules/*; do
        [ -d "$_dir" ] || continue
        [ -f "$_dir/module.prop" ] || continue
        _id=$(prop_get "$_dir/module.prop" id)
        _name=$(prop_get "$_dir/module.prop" name)
        [ -z "$_name" ] && _name=$_id
        if [ -f "$_dir/disable" ]; then
            echo "[跳过] $_name ($_id)（已禁用）"
            continue
        fi
        _url=$(prop_get "$_dir/module.prop" updateJson)
        if [ -z "$_url" ]; then
            echo "[跳过] $_name ($_id)（未声明 updateJson）"
            continue
        fi
        _cur=$(prop_get "$_dir/module.prop" version)
        _curcode=$(prop_get "$_dir/module.prop" versionCode)
        TOTAL_COUNT=$((TOTAL_COUNT + 1))
        check_module "$_dir" "$_id" "$_name" "$_cur" "$_curcode" "$_url"
    done
    echo
    echo "共检查 $TOTAL_COUNT 个带更新源的模块"
}

echo "音量上键 = 继续，音量下键 = 取消"
wait_volume_key
_choice=$?
echo
if [ "$_choice" = "1" ]; then
    echo "已取消。"
    exit 0
elif [ "$_choice" != "0" ]; then
    echo "未确认，退出。"
    exit 1
fi

detect_manager
if [ -z "$INSTALLER_NAME" ]; then
    echo "! 未检测到 KernelSU / APatch / Magisk 模块安装命令"
    echo "  仍会检测更新，但无法自动安装。"
else
    echo "检测到模块管理器：$INSTALLER_NAME"
fi
echo

scan_all

# 有检测失败：启动 SFA 代理后重试失败项
if [ -s "$FAILED" ]; then
    echo
    echo "部分模块检测失败，准备通过 sing-box 代理重试..."
    launch_sfa
    cp "$FAILED" "$RETRY"
    : > "$FAILED"
    while IFS='|' read -r _dir _id _name _cur _curcode _url; do
        [ -n "$_id" ] || continue
        check_module "$_dir" "$_id" "$_name" "$_cur" "$_curcode" "$_url"
    done < "$RETRY"
    echo
fi

if [ -s "$FAILED" ]; then
    echo "以下模块在代理下仍检测失败："
    while IFS='|' read -r _dir _id _name _cur _curcode _url; do
        [ -n "$_id" ] || continue
        echo "  - $_name ($_id)"
    done < "$FAILED"
    echo
fi

if [ ! -s "$UPDATES" ]; then
    echo "没有发现需要更新的模块。"
    exit 0
fi

echo "发现以下可更新模块："
while IFS='|' read -r _dir _id _name _cur _newver _zip; do
    [ -n "$_id" ] || continue
    echo "  - $_name : $_cur -> $_newver"
done < "$UPDATES"
echo

echo ">>> 启动 sing-box 代理后开始下载更新"
launch_sfa
echo

while IFS='|' read -r _dir _id _name _cur _newver _zip; do
    [ -n "$_id" ] || continue
    INDEX=$((INDEX + 1))
    echo "======================================"
    echo "更新 $_name : $_cur -> $_newver"
    echo "======================================"
    if [ -z "$INSTALLER_NAME" ]; then
        echo "! 没有可用的模块安装程序，跳过安装。"
        continue
    fi
    _file="$CACHE/update-$_id-$INDEX.zip"
    rm -f "$_file"
    echo "下载：$_zip"
    if ! download_file "$_zip" "$_file"; then
        echo "! 下载失败：$_name"
        rm -f "$_file"
        continue
    fi
    _sz=$(stat -c %s "$_file" 2>/dev/null || echo 0)
    if [ "$_sz" -lt 2048 ] 2>/dev/null; then
        echo "! 下载文件异常（$_sz 字节），跳过"
        rm -f "$_file"
        continue
    fi
    echo "下载完成：$((_sz / 1024)) KB"
    echo ">>> 调起 $INSTALLER_NAME 安装..."
    if run_installer "$_file"; then
        echo ">>> 安装命令执行完成：$_name（重启后生效）"
        OK_COUNT=$((OK_COUNT + 1))
    else
        echo ">>> 安装失败：$_name"
    fi
    rm -f "$_file"
    echo
done < "$UPDATES"

echo "======================================"
echo "更新流程结束：成功 $OK_COUNT 个"
echo "如安装了新模块或覆盖了模块，请重启设备生效。"
echo "======================================"
exit 0
