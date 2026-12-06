#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""学生成绩管理系统（双端版）静态自检脚本。

用途：在没有 flutter/dart 命令的沙箱内，对 lib/ 目录做结构与规范检查。
检查项：
  1. 统计 lib 下 .dart 文件数量与代码行数（总数 / 代码行 / 注释行）；
  2. 逐文件做 Dart 词法扫描，检查括号 () [] {} 是否配对（正确处理字符串、插值、注释）；
  3. 检查是否残留已废弃 API：withOpacity(、WillPopScope、textScaleFactor；
  4. 检查 sqfliteFfiInit( 是否只出现在带平台判断的桌面分支里；
  5. 检查相对 import 的目标文件是否存在（防止改路径后漏文件）；
  6. 检查双端适配的关键配置是否齐全（pubspec 的 sqflite、Android 包名/label/图标）；
  7. 检查文件编码是否全部为 UTF-8，且中文注释无乱码替换字符。

用法：
  python tools/static_check.py [工程根目录]
退出码：0 表示全部通过，1 表示存在错误（错误会逐条打印）。
"""

from __future__ import annotations

import os
import re
import sys

# iOS 的换行与路径解析都按 UTF-8 处理
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

SKIP_DIRS = {"build", ".dart_tool", ".gradle", ".idea", "windows", "web", "test"}


# ---------------------------------------------------------------------------
# Dart 词法扫描：括号配对
# ---------------------------------------------------------------------------
class DartScanError(Exception):
    pass


def _skip_string(src: str, i: int) -> int:
    """从 src[i]（引号）开始跳过一个字符串字面量，返回结束位置后的下标。"""
    n = len(src)
    quote = src[i]
    raw = i > 0 and src[i - 1] == "r"
    triple = src.startswith(quote * 3, i)
    delim = quote * 3 if triple else quote
    i += len(delim)
    while i < n:
        if not raw and src[i] == "\\":
            i += 2
            continue
        if src.startswith(delim, i):
            return i + len(delim)
        if not triple and src[i] == "\n":
            # 单行字符串不允许换行，视为结束（避免一处错误引发连锁误报）
            return i
        if src.startswith("${", i):
            i = _skip_interpolation(src, i + 2)
            continue
        i += 1
    return n


def _skip_interpolation(src: str, i: int) -> int:
    """跳过 ${ ... } 内部表达式，返回匹配的 } 之后的下标。"""
    n = len(src)
    depth = 1
    while i < n:
        c = src[i]
        if c in "\"'":
            i = _skip_string(src, i)
            continue
        if src.startswith("//", i):
            j = src.find("\n", i)
            i = n if j < 0 else j
            continue
        if src.startswith("/*", i):
            j = src.find("*/", i + 2)
            i = n if j < 0 else j + 2
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return i + 1
        i += 1
    return n


PAIRS = {"(": ")", "[": "]", "{": "}"}
CLOSERS = {v: k for k, v in PAIRS.items()}


def check_balanced(path: str) -> list[str]:
    with open(path, "r", encoding="utf-8") as fh:
        src = fh.read()
    n = len(src)
    i = 0
    stack: list[tuple[str, int, int]] = []
    line = 1
    errors: list[str] = []
    while i < n:
        c = src[i]
        if c == "\n":
            line += 1
            i += 1
            continue
        if c in "\"'":
            start_line = line
            j = _skip_string(src, i)
            line += src.count("\n", i, j)
            if j >= n:
                errors.append(f"第 {start_line} 行字符串未闭合")
                break
            i = j
            continue
        if src.startswith("//", i):
            j = src.find("\n", i)
            i = n if j < 0 else j
            continue
        if src.startswith("/*", i):
            j = src.find("*/", i + 2)
            if j < 0:
                errors.append(f"第 {line} 行块注释未闭合")
                break
            line += src.count("\n", i, j)
            i = j + 2
            continue
        if c in PAIRS:
            stack.append((c, i, line))
            i += 1
            continue
        if c in CLOSERS:
            if not stack:
                errors.append(f"第 {line} 行出现多余的 '{c}'")
                break
            opener, _, oline = stack.pop()
            if PAIRS[opener] != c:
                errors.append(f"第 {line} 行 '{c}' 与第 {oline} 行 '{opener}' 不匹配")
                break
            i += 1
            continue
        i += 1
    for opener, _, oline in stack:
        errors.append(f"第 {oline} 行 '{opener}' 没有闭合")
    return errors


# ---------------------------------------------------------------------------
# 工程检查
# ---------------------------------------------------------------------------
def iter_dart_files(root: str):
    for dirpath, dirnames, filenames in os.walk(os.path.join(root, "lib")):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for name in sorted(filenames):
            if name.endswith(".dart"):
                yield os.path.join(dirpath, name)


def classify_lines(text: str) -> tuple[int, int, int]:
    """返回 (总行数, 非空行数, 注释行数)。"""
    total = text.count("\n") + (0 if text.endswith("\n") else 1)
    non_empty = 0
    comment = 0
    in_block = False
    for raw in text.splitlines():
        line = raw.strip()
        if in_block:
            comment += 1
            if "*/" in line:
                in_block = False
            continue
        if not line:
            continue
        non_empty += 1
        if line.startswith("//"):
            comment += 1
        elif line.startswith("/*"):
            comment += 1
            if "*/" not in line:
                in_block = True
    return total, non_empty, comment


def check_relative_imports(root: str, path: str, text: str) -> list[str]:
    errors = []
    for m in re.finditer(r"""^\s*(?:import|export|part)\s+['"]([^'"]+)['"]""", text, re.M):
        target = m.group(1)
        if target.startswith(("package:", "dart:")):
            continue
        resolved = os.path.normpath(os.path.join(os.path.dirname(path), target))
        if not os.path.exists(resolved):
            errors.append(f"import 目标不存在: {os.path.relpath(resolved, root)}")
    return errors


def check_sqflite_guard(root: str, path: str, text: str) -> list[str]:
    errors = []
    if "sqfliteFfiInit(" not in text:
        return errors
    rel = os.path.relpath(path, root)
    lines = text.splitlines()
    for idx, line in enumerate(lines, start=1):
        if "sqfliteFfiInit(" in line and not line.strip().startswith("///"):
            window = "\n".join(lines[max(0, idx - 12): idx + 6])
            if not (("Platform.isWindows" in window) or ("isDesktopPlatform" in window) or ("Platform.isAndroid" in window)):
                errors.append(f"{rel}:{idx} sqfliteFfiInit() 附近未发现平台判断")
    return errors


BANNED = [
    (r"withOpacity\s*\(", "withOpacity 已废弃，请使用 withValues(alpha:)"),
    (r"\bWillPopScope\b", "WillPopScope 已废弃，请使用 PopScope(canPop:, onPopInvokedWithResult:)"),
    (r"\btextScaleFactor\b", "textScaleFactor 已废弃，请使用 textScaler"),
    (r"Colors\.grey\[", "使用 Colors.grey 索引色，请改用主题色"),
]


def check_banned(rel: str, text: str) -> list[str]:
    errors = []
    for pattern, message in BANNED:
        for m in re.finditer(pattern, text):
            line_no = text.count("\n", 0, m.start()) + 1
            errors.append(f"{rel}:{line_no} {message}")
    return errors


def check_project_config(root: str) -> list[str]:
    errors = []
    pubspec = os.path.join(root, "pubspec.yaml")
    with open(pubspec, "r", encoding="utf-8") as fh:
        pub = fh.read()
    for dep in ("sqflite:", "sqflite_common_ffi:", "provider:", "path:"):
        if dep not in pub:
            errors.append(f"pubspec.yaml 缺少依赖 {dep}")
    if "version: 3.0.1" not in pub:
        errors.append("pubspec.yaml version 不是 3.0.1")
    if "source: system" not in pub or "windows: winsqlite3" not in pub:
        errors.append("pubspec.yaml 的 sqlite3 hooks（winsqlite3）配置丢失")

    gradle = os.path.join(root, "android", "app", "build.gradle.kts")
    with open(gradle, "r", encoding="utf-8") as fh:
        gradle_text = fh.read()
    if 'applicationId = "com.yinjunqian.studentscore"' not in gradle_text:
        errors.append("android/app/build.gradle.kts applicationId 未改为 com.yinjunqian.studentscore")
    if 'namespace = "com.yinjunqian.studentscore"' not in gradle_text:
        errors.append("android/app/build.gradle.kts namespace 未同步")
    if "isMinifyEnabled = false" not in gradle_text:
        errors.append("release 未关闭 minify")

    manifest = os.path.join(root, "android", "app", "src", "main", "AndroidManifest.xml")
    with open(manifest, "r", encoding="utf-8") as fh:
        manifest_text = fh.read()
    if 'android:label="学生成绩管理系统"' not in manifest_text:
        errors.append("AndroidManifest.xml label 不是“学生成绩管理系统”")
    if 'android:supportsRtl="true"' not in manifest_text:
        errors.append("AndroidManifest.xml 缺少 supportsRtl")
    if 'android:exported="true"' not in manifest_text:
        errors.append("AndroidManifest.xml 缺少 exported=true")
    if 'android:windowSoftInputMode="adjustResize"' not in manifest_text:
        errors.append("AndroidManifest.xml 缺少 adjustResize")

    activity = os.path.join(
        root, "android", "app", "src", "main", "kotlin", "com", "yinjunqian", "studentscore", "MainActivity.kt"
    )
    if not os.path.exists(activity):
        errors.append("MainActivity.kt 未移动到 com/yinjunqian/studentscore 包")
    else:
        with open(activity, "r", encoding="utf-8") as fh:
            if "package com.yinjunqian.studentscore" not in fh.read():
                errors.append("MainActivity.kt 包名未更新")

    # 图标：5 个密度都要存在，且不能是 1x1 的占位图
    for density, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
        icon = os.path.join(root, "android", "app", "src", "main", "res", f"mipmap-{density}", "ic_launcher.png")
        if not os.path.exists(icon):
            errors.append(f"缺少启动图标 {density}/ic_launcher.png")
        elif os.path.getsize(icon) < 1000:
            errors.append(f"启动图标 {density}/ic_launcher.png 体积异常（疑似占位图）")
    return errors


def main() -> int:
    root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.getcwd())
    dart_files = list(iter_dart_files(root))
    total_lines = 0
    total_code = 0
    total_comments = 0
    errors: list[str] = []
    warnings: list[str] = []

    for path in dart_files:
        rel = os.path.relpath(path, root).replace("\\", "/")
        with open(path, "rb") as fh:
            raw = fh.read()
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError as exc:
            errors.append(f"{rel} 不是合法 UTF-8：{exc}")
            continue
        if "\ufffd" in text:
            errors.append(f"{rel} 含替换字符（疑似乱码）")
        total, non_empty, comments = classify_lines(text)
        total_lines += total
        total_code += non_empty
        total_comments += comments

        for message in check_balanced(path):
            errors.append(f"{rel} 括号/字符串不配对：{message}")
        for message in check_banned(rel, text):
            errors.append(message)
        for message in check_relative_imports(root, path, text):
            errors.append(f"{rel} {message}")
        for message in check_sqflite_guard(root, path, text):
            errors.append(message)

    # 关键改造点存在性检查
    def read(rel: str) -> str:
        p = os.path.join(root, rel)
        if not os.path.exists(p):
            errors.append(f"缺少文件 {rel}")
            return ""
        with open(p, "r", encoding="utf-8") as fh:
            return fh.read()

    responsive = read("lib/ui/responsive.dart")
    if "static const double wide = 900" not in responsive:
        errors.append("responsive.dart 断点未设置为 900")
    if "class AppDialogFrame" not in responsive:
        errors.append("responsive.dart 缺少 AppDialogFrame 全屏弹窗外框")

    shell = read("lib/ui/app_shell.dart")
    if "PopScope(" not in shell or "onPopInvokedWithResult" not in shell:
        errors.append("app_shell.dart 缺少 PopScope 返回键处理")
    if "NavigationBar(" not in shell:
        errors.append("app_shell.dart 缺少底部 NavigationBar")
    if "IndexedStack(" not in shell:
        errors.append("app_shell.dart 缺少 IndexedStack")
    if "AnnotatedRegion<SystemUiOverlayStyle>" not in shell:
        errors.append("app_shell.dart 缺少状态栏/导航栏配色")

    db = read("lib/data/database_service.dart")
    if "Platform.isAndroid" not in db or "databaseFactorySqflitePlugin" not in db:
        errors.append("database_service.dart 未按平台选择 sqflite 工厂")
    if "getDatabasesPath()" not in db:
        errors.append("database_service.dart 移动端未使用 getDatabasesPath()")

    main_dart = read("lib/main.dart")
    if "configurePlatformFactory" not in main_dart:
        errors.append("main.dart 未初始化平台数据库工厂")

    students = read("lib/ui/pages/students_page.dart")
    if "_StudentCard" not in students:
        errors.append("students_page.dart 缺少窄屏学生卡片列表")
    if "ListView.builder" not in students:
        errors.append("students_page.dart 未使用 ListView.builder")

    charts = read("lib/ui/widgets/charts.dart")
    if charts.count("RepaintBoundary") < 3:
        errors.append("charts.dart 中图表未包裹 RepaintBoundary")

    for name in ("student_form_dialog", "score_detail_dialog", "csv_import_dialog"):
        text = read(f"lib/ui/dialogs/{name}.dart")
        if "AppDialogFrame" not in text:
            errors.append(f"{name}.dart 未使用全屏自适应弹窗外框")

    for message in check_project_config(root):
        errors.append(message)

    # 输出报告
    print("=" * 72)
    print("学生成绩管理系统 · 双端版静态自检")
    print("=" * 72)
    print(f"工程根目录 : {root}")
    print(f"Dart 文件数: {len(dart_files)}")
    print(f"总行数     : {total_lines}")
    print(f"非空行数   : {total_code}")
    print(f"注释行数   : {total_comments}")
    print("-" * 72)
    file_rows = []
    for path in dart_files:
        rel = os.path.relpath(path, root).replace("\\", "/")
        with open(path, "r", encoding="utf-8") as fh:
            text = fh.read()
        total, non_empty, comments = classify_lines(text)
        file_rows.append((rel, total, non_empty, comments))
    file_rows.sort(key=lambda r: -r[1])
    print(f"{'文件':<52}{'总行':>6}{'代码':>6}{'注释':>6}")
    for rel, total, non_empty, comments in file_rows:
        print(f"{rel:<52}{total:>6}{non_empty:>6}{comments:>6}")
    print("-" * 72)
    print(f"错误数: {len(errors)}   警告数: {len(warnings)}")
    for message in errors:
        print(f"[ERROR] {message}")
    for message in warnings:
        print(f"[WARN ] {message}")
    if not errors:
        print("结果：全部检查通过（0 error）")
    print("=" * 72)
    return 0 if not errors else 1


if __name__ == "__main__":
    sys.exit(main())
