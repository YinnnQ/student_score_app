from __future__ import annotations

import ctypes
from ctypes import wintypes
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import time

from PIL import ImageGrab

ROOT = Path(__file__).resolve().parents[1]
WORKSPACE = ROOT.parent
EXE = ROOT / 'build/windows/x64/runner/Release/student_score_app.exe'
RUNTIME = ROOT / 'verification/runtime/windows'
SHOT = WORKSPACE / 'deliverables/screenshots/windows_dashboard.png'
RESULT = ROOT / 'verification/windows-smoke.json'

user32 = ctypes.windll.user32
user32.SetProcessDPIAware()


def find_window(pid: int):
    matches = []
    callback_type = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

    def callback(hwnd, _):
        window_pid = wintypes.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(window_pid))
        if window_pid.value == pid and user32.IsWindowVisible(hwnd):
            rect = wintypes.RECT()
            user32.GetWindowRect(hwnd, ctypes.byref(rect))
            if rect.right > rect.left and rect.bottom > rect.top:
                length = user32.GetWindowTextLengthW(hwnd)
                title = ctypes.create_unicode_buffer(length + 1)
                user32.GetWindowTextW(hwnd, title, length + 1)
                matches.append((hwnd, title.value, (rect.left, rect.top, rect.right, rect.bottom)))
        return True

    user32.EnumWindows(callback_type(callback), 0)
    return max(matches, key=lambda item: (item[2][2] - item[2][0]) * (item[2][3] - item[2][1])) if matches else None


def main():
    if not EXE.is_file():
        raise FileNotFoundError(EXE)
    for name in ('appdata', 'localappdata', 'profile'):
        (RUNTIME / name).mkdir(parents=True, exist_ok=True)
    SHOT.parent.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    env['APPDATA'] = str(RUNTIME / 'appdata')
    env['LOCALAPPDATA'] = str(RUNTIME / 'localappdata')
    env['USERPROFILE'] = str(RUNTIME / 'profile')
    process = subprocess.Popen([str(EXE)], cwd=str(EXE.parent), env=env)
    result = {'executable': str(EXE), 'processId': process.pid}
    hwnd = None
    try:
        for _ in range(120):
            if process.poll() is not None:
                raise RuntimeError(f'应用提前退出，退出码 {process.returncode}')
            hwnd = find_window(process.pid)
            if hwnd:
                break
            time.sleep(0.1)
        if not hwnd:
            raise RuntimeError('应用已启动但未找到可见主窗口')
        handle, title, bounds = hwnd
        user32.ShowWindow(handle, 9)
        user32.SetForegroundWindow(handle)
        time.sleep(4)
        # 当前交互桌面为锁屏界面，不把锁屏图片误作应用截图。
        # 应用真实渲染素材由独立 capture_main.dart 入口另行采集。
        SHOT.unlink(missing_ok=True)
        database = RUNTIME / 'appdata/StudentScoreApp/student_score.db'
        for _ in range(50):
            if database.is_file() and database.stat().st_size > 0:
                break
            time.sleep(0.1)
        with sqlite3.connect(database) as connection:
            counts = {
                table: connection.execute(f'SELECT COUNT(*) FROM {table}').fetchone()[0]
                for table in ('students', 'courses', 'exams', 'scores')
            }
            integrity = connection.execute('PRAGMA integrity_check').fetchone()[0]
            # foreign_keys 是每个 SQLite 连接独立的设置；这里检查实际引用完整性。
            foreign_key_violations = connection.execute('PRAGMA foreign_key_check').fetchall()
        assert counts == {'students': 12, 'courses': 5, 'exams': 3, 'scores': 180}, counts
        assert integrity == 'ok', integrity
        assert foreign_key_violations == [], foreign_key_violations
        result.update({
            'status': 'pass',
            'windowTitle': title,
            'windowBounds': bounds,
            'screenshot': None,
            'screenCaptureStatus': '当前桌面显示锁屏，未作为应用截图交付',
            'database': str(database),
            'counts': counts,
            'integrityCheck': integrity,
            'foreignKeyViolations': foreign_key_violations,
            'productionEntry': 'lib/main.dart',
            'isolatedTestProfile': True,
        })
    except Exception as error:
        result.update({'status': 'fail', 'error': str(error)})
        raise
    finally:
        if process.poll() is None:
            if hwnd:
                user32.PostMessageW(hwnd[0], 0x0010, 0, 0)
            try:
                process.wait(timeout=8)
            except subprocess.TimeoutExpired:
                process.terminate()
                process.wait(timeout=5)
        result['processStoppedAfterTest'] = process.poll() is not None
        RESULT.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
