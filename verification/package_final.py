from __future__ import annotations

import hashlib
import json
from pathlib import Path
import shutil
import zipfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT.parent / 'deliverables'
VERSION = '4.0.0'
WINDOWS_ZIP = OUT / f'学生成绩管理系统_Windows_v{VERSION}.zip'
ANDROID_APK = OUT / f'学生成绩管理系统_Android_v{VERSION}.apk'
SOURCE_ZIP = OUT / f'学生成绩管理系统_双端源码_v{VERSION}.zip'
SHOTS_ZIP = OUT / f'学生成绩管理系统_界面截图_v{VERSION}.zip'
GUIDE = OUT / '使用与验证说明.md'
CHECKSUMS = OUT / 'SHA256SUMS.txt'

EXCLUDED_DIRS = {
    '.git', '.dart_tool', '.idea', '.vscode', 'build', '.gradle',
    '.android-build', 'android_old', 'test_tmp', 'report_assets',
    'student_score_data', 'ephemeral', 'runtime',
}
EXCLUDED_NAMES = {
    'key.properties', 'local.properties', '.env', '.packages',
    '.flutter-plugins', '.flutter-plugins-dependencies',
}
EXCLUDED_SUFFIXES = {
    '.db', '.jks', '.keystore', '.p12', '.pfx', '.log', '.hprof',
}


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def include_source(path: Path) -> bool:
    relative = path.relative_to(ROOT)
    if any(part in EXCLUDED_DIRS for part in relative.parts):
        return False
    if path.name.lower() in EXCLUDED_NAMES:
        return False
    if path.suffix.lower() in EXCLUDED_SUFFIXES:
        return False
    if path.name.endswith(('.db-journal', '.db-wal', '.db-shm')):
        return False
    # 只交付可复现验证脚本与摘要，不把带本机路径/终端编码的日志塞进源码。
    if relative.parts and relative.parts[0] == 'verification':
        return path.name in {
            'summary.json', 'windows-smoke.json', 'windows_smoke.py',
            'android-output-metadata.json', 'package_final.py',
        }
    return True


def create_windows_zip() -> None:
    release = ROOT / 'build/windows/x64/runner/Release'
    executable = release / 'student_score_app.exe'
    if not executable.is_file():
        raise FileNotFoundError(executable)
    with zipfile.ZipFile(WINDOWS_ZIP, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for file in sorted(release.rglob('*')):
            if file.is_file():
                archive.write(file, f'学生成绩管理系统_Windows_v{VERSION}/{file.relative_to(release).as_posix()}')
        archive.writestr(
            f'学生成绩管理系统_Windows_v{VERSION}/启动说明.txt',
            '学生成绩管理系统 v4.0.0（Windows x64）\n\n'
            '1. 完整解压后运行 student_score_app.exe。\n'
            '2. 请保留 flutter_windows.dll 与 data 目录，不要只移动 EXE。\n'
            '3. 若提示缺少 Visual C++ 运行库，请安装 Microsoft Visual C++ 2015–2022 x64 运行库。\n'
            '4. 首次启动使用演示数据；重要操作前请在“系统设置”生成 JSON 备份。\n'
            '5. 应用完全离线，详细操作、验证范围与校验值见同批交付说明。\n',
        )


def create_source_zip() -> int:
    metadata = ROOT / 'build/app/outputs/apk/release/output-metadata.json'
    shutil.copy2(metadata, ROOT / 'verification/android-output-metadata.json')
    count = 0
    with zipfile.ZipFile(SOURCE_ZIP, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for file in sorted(ROOT.rglob('*')):
            if file.is_file() and include_source(file):
                archive.write(file, f'student_score_app/{file.relative_to(ROOT).as_posix()}')
                count += 1
    required = {
        'student_score_app/pubspec.yaml',
        'student_score_app/pubspec.lock',
        'student_score_app/lib/main.dart',
        'student_score_app/lib/app.dart',
        'student_score_app/android/app/build.gradle.kts',
        'student_score_app/android/gradlew.bat',
        'student_score_app/android/key.properties.example',
        'student_score_app/windows/CMakeLists.txt',
        'student_score_app/test/responsive_layout_test.dart',
        'student_score_app/verification/summary.json',
    }
    with zipfile.ZipFile(SOURCE_ZIP) as archive:
        names = set(archive.namelist())
        missing = required - names
        if missing:
            raise AssertionError(f'源码包缺少必要文件：{sorted(missing)}')
        forbidden = [
            name for name in names
            if name.endswith(('.jks', '.keystore', '.p12', '.pfx', '.db'))
            or name.endswith('/key.properties')
            or name.endswith('/local.properties')
            or '/build/' in name
            or '/.dart_tool/' in name
            or '/verification/runtime/' in name
        ]
        if forbidden:
            raise AssertionError(f'源码包包含排除项：{forbidden}')
    return count


def create_shots_zip() -> int:
    shots = OUT / 'screenshots/windows'
    files = sorted(shots.glob('*.png'))
    if len(files) != 24:
        raise AssertionError(f'截图数量应为 24，实际为 {len(files)}')
    with zipfile.ZipFile(SHOTS_ZIP, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for file in files:
            if file.stat().st_size <= 0:
                raise AssertionError(f'空截图：{file}')
            archive.write(file, f'界面截图/{file.name}')
    return len(files)


def verify_zip(path: Path) -> int:
    with zipfile.ZipFile(path) as archive:
        corrupt = archive.testzip()
        if corrupt is not None:
            raise AssertionError(f'{path.name} 的损坏条目：{corrupt}')
        return len(archive.infolist())


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / 'build/app/outputs/apk/release/app-release.apk', ANDROID_APK)
    create_windows_zip()
    source_count = create_source_zip()
    shots_count = create_shots_zip()
    for guide in (GUIDE,):
        if not guide.is_file():
            raise FileNotFoundError(guide)
    zip_counts = {path.name: verify_zip(path) for path in (WINDOWS_ZIP, SOURCE_ZIP, SHOTS_ZIP)}
    delivered = (WINDOWS_ZIP, ANDROID_APK, SOURCE_ZIP, SHOTS_ZIP, GUIDE)
    hashes = {path.name: sha256(path) for path in delivered}
    CHECKSUMS.write_text(
        ''.join(f'{digest}  {name}\n' for name, digest in hashes.items()),
        encoding='utf-8',
    )
    built_apk = ROOT / 'build/app/outputs/apk/release/app-release.apk'
    if hashes[ANDROID_APK.name] != sha256(built_apk):
        raise AssertionError('交付 APK 与本次已验签构建的哈希不一致')
    report = {
        'status': 'pass',
        'version': VERSION,
        'sourceFiles': source_count,
        'screenshots': shots_count,
        'zipEntries': zip_counts,
        'files': {
            path.name: {'bytes': path.stat().st_size, 'sha256': hashes[path.name]}
            for path in delivered
        },
        'privateSigningMaterialsExcluded': True,
        'generatedBuildAndRuntimeDirectoriesExcluded': True,
    }
    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
