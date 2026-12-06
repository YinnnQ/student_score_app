# v3.0.1 修改说明

本版以 D（v3.0.0）为主版本做“补短板”，不合并 K 的独立手机页面。

## 1. Android 文件交换（P0）

- 新增原生 Kotlin `MethodChannel`：`com.yinjunqian.studentscore/file_exchange`
  - `shareFile`：把文件复制到应用缓存 `shared/`，通过 `FileProvider` 生成
    `content://` URI，调起系统分享面板；
  - `pickFile`：使用 `ACTION_OPEN_DOCUMENT`（SAF）选择 CSV/JSON，复制到缓存后
    返回路径，不需要存储权限。
- Dart 端新增 `lib/services/file_exchange_service.dart`，统一封装分享与文件选择。
- CSV 导入新增“从设备选择 CSV”（Android）；JSON 恢复新增“选择备份文件恢复”。
- 导出 CSV、JSON 备份、成绩单 PNG/PDF/全班 PDF 后，提示条提供“分享”入口。
- 保持零第三方插件：不引入 share_plus / file_picker / file_selector，避免插件
  版本与 AGP/Gradle 兼容问题；Windows 端继续使用导出目录扫描与“打开文件夹”。
- 修正 Android `android:label`：`成绩管理` → `学生成绩管理系统`。

## 2. 窄屏与桌面体验（P1）

- `< 420dp`：
  - AppBar 隐藏 Logo 与副标题，考试切换收进“更多操作”底部弹窗；
  - 学生卡操作从 4 个图标改为“成绩单 + 更多（详情/编辑/删除）”；
  - 概览统计卡副文案缩短，成绩分布标题在窄屏不再被平均分徽标挤压。
- 桌面快捷键补齐并与文档一致：
  - `Ctrl+B` 批量录入；
  - `Ctrl+E` 导出当前考试 CSV，移动端可直接分享；
  - `Esc` 关闭 `AppDialogFrame` 对话框（导入/保存进行中除外）。

## 3. 测试与构建

- 原 159 项测试全部通过；新增 7 项：
  - 指定 JSON 备份恢复；
  - 备份文件不存在异常；
  - 桌面端分享服务不触发平台通道；
  - 360×800 下 1.3 / 1.5 倍字体无溢出；
  - 窄屏返回键回概览；
  - 桌面 `Ctrl+B` 打开批量录入；
  - `AppDialogFrame` Esc 关闭。
- 总计 **166 项**，`flutter test` 全部通过。
- `flutter analyze`：无 error / warning；仅保留 Flutter 3.50 对 `material.dart`
  的框架迁移 info。
- 重新构建 Windows Release 与 Android Release APK。

## 4. 版本与签名

- `pubspec.yaml`：`3.0.0+4` → `3.0.1+5`
- `AppInfo.version`：`3.0.0` → `3.0.1`，构建号 `5`
- APK 仍使用课程演示签名（Android Debug 证书），正式发布前需改用独立发布密钥。

## 5. 验证边界

- Android 15 模拟器：安装、启动、返回键、状态栏、系统分享、SAF 文件选择。
- Windows：exe 启动、SQLite 创建、166 项测试、Release 构建。
- 当前远程会话已改为使用程序内 `RepaintBoundary` 渲染截图；Windows 与 Android
  的新界面截图均来自真实运行画面，不使用外部窗口截图。

## 6. 最终界面精修（本版附加）

在功能、数据和 166 项测试全部保持不变的前提下，对双端界面做一次完整视觉升级：

- 建立统一的「淡蓝浅色工作台 + 白色浮层卡片 + 靛蓝/青绿品牌色」视觉系统，
  补充 AppBrandMark 品牌标识；用画布、卡片、强调色三层关系建立空间层次；
- 引入 Manrope 数字字体，中文回退到系统高质量黑体；全局重设标题、按钮、
  输入框、弹窗、滚动条与状态色；
- 桌面端：重做浅色侧边导航、白色浮起顶部工具栏、浅色渐变数据概览横幅与
  彩色 KPI 卡片，优化图表、学生表格、课程 / 考试和设置页层级；
- 图表：柱状图增加全高轨道、渐变柱体与高光，折线图增加柔光趋势线与虚线网格，
  环形图、迷你趋势线、进度条同步换色；
- 移动端：浅色渐变品牌顶栏、悬浮式五项底部导航、补全 AppBar 上下文副标题，
  学生卡增加「查看详情」入口，顶部筛选在 360dp 下完整展示；
- 所有弹窗统一加品牌渐变顶边与标题区渐变，成绩单预览区改为浅灰渐变承托；
- 浅色 / 深色主题、360×800、800×360、1.3 / 1.5 倍字体与桌面快捷键全部回归通过；
- 课程设计报告 01/02 中的 23 张界面图与 Android 配图同步替换为本版真实截图。
- 将报告截图采集入口与生产入口分离：生产 `main.dart` 固定启动正常 App，
  截图改由 `lib/capture_main.dart` 独立入口，避免再次误打包自动演示模式。

验证结果：`flutter test` 166 项全部通过；`flutter analyze` 无 error / warning
（仅保留 Flutter 3.50 框架自身的 `material.dart` 迁移 info）；Windows Release 与
Android Release 已重新构建。版本号仍保持 `3.0.1+5`，不改变既有数据与升级路径。
