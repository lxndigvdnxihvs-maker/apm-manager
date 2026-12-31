#!/usr/bin/env python3
"""打包 APM 模块为 Magisk / KernelSU 可刷入的 zip。"""
import os
import shutil
import sys
import zipfile

ROOT = os.path.dirname(os.path.abspath(__file__))
DIST = os.path.join(ROOT, "dist")
NAME = "apm-v1.2.0.zip"

INCLUDE = [
    "module.prop",
    "action.sh",
    "customize.sh",
    "update.json",
    "README.md",
    "META-INF/com/google/android/update-binary",
    "META-INF/com/google/android/updater-script",
    "webroot/index.html",
]
EXECUTABLE = {"action.sh", "customize.sh", "META-INF/com/google/android/update-binary"}


def build():
    os.makedirs(DIST, exist_ok=True)
    out = os.path.join(DIST, NAME)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for rel in INCLUDE:
            path = os.path.join(ROOT, rel)
            if not os.path.exists(path):
                sys.exit("缺少文件: " + rel)
            info = zipfile.ZipInfo(rel)
            info.date_time = (2026, 12, 12, 0, 0, 0)
            info.compress_type = zipfile.ZIP_DEFLATED
            mode = 0o755 if rel in EXECUTABLE else 0o644
            info.external_attr = (0o100000 | mode) << 16
            with open(path, "rb") as f:
                z.writestr(info, f.read())
        # 只建目录项，保证空目录结构完整
        for d in ("META-INF/", "META-INF/com/", "META-INF/com/google/",
                  "META-INF/com/google/android/", "webroot/"):
            zi = zipfile.ZipInfo(d)
            zi.external_attr = (0o40000 | 0o755) << 16
            z.writestr(zi, b"")
    print("已生成:", out, os.path.getsize(out), "bytes")
    # 每次构建都导出一份可直接覆盖的 WebUI，固定命名为 index.html
    webui = os.path.join(ROOT, "webroot", "index.html")
    export_dir = "/sdcard/Download/DSH-Go"
    if os.path.isdir(export_dir):
        dst = os.path.join(export_dir, "index.html")
        shutil.copyfile(webui, dst)
        print("已导出:", dst)
    return out


if __name__ == "__main__":
    build()
