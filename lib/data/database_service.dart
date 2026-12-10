import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
// 移动端工厂（sqflite 插件）用前缀引入，避免与 sqflite_common_ffi 的同名导出冲突；
// 两者底层都来自 sqflite_common，Database / DatabaseFactory 等类型完全一致。
import 'package:sqflite/sqflite.dart' as mobile;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../core/app_info.dart';
import '../models/entities.dart';
import 'seed_data.dart';

/// 课程 / 考试名称违反 UNIQUE 约束时抛出。
///
/// 数据层用类型化异常表达“业务冲突”，由 Provider 翻译成面向用户的中文提示，
/// 避免界面层依赖 sqflite 的异常细节。
class DuplicateNameException implements Exception {
  const DuplicateNameException(this.name);

  /// 触发冲突的名称（课程名或考试名）。
  final String name;

  @override
  String toString() => '名称「$name」已存在';
}

/// 班级仍有学生时禁止删除。
class ClassNotEmptyException implements Exception {
  const ClassNotEmptyException(this.name, this.studentCount);

  final String name;
  final int studentCount;

  @override
  String toString() => '班级「$name」还有 $studentCount 名学生，不能直接删除';
}

/// 成绩网格中的一格的坐标（学生 × 课程）。
typedef ScoreCell = ({int studentId, int courseId});

/// 一次性读取的数据库快照，避免界面层多次访问数据库。
class DatabaseSnapshot {
  const DatabaseSnapshot({
    required this.students,
    required this.courses,
    required this.exams,
    required this.scores,
    this.classes = const [],
  });

  final List<Student> students;
  final List<Course> courses;
  final List<Exam> exams;
  final List<SchoolClass> classes;

  /// studentId -> examId -> courseId -> 分数。
  final Map<int, Map<int, Map<int, double>>> scores;

  bool get isEmpty => students.isEmpty;
}

/// SQLite 数据访问层。
///
/// 数据库采用四表规范化设计：
///   students（学生） 1 ── n scores n ── 1 courses（课程）
///                              │
///                              └── n ── 1 exams（考试场次）
/// 外键开启级联删除，唯一约束保证同一学生同一课程同一考试只有一条成绩。
class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  /// 演示数据修复标记：相同数据版本只检查一次，后续启动直接跳过。
  static const String _demoMarkerKey = 'demo_data_version';
  static const String _demoMarkerValue = '9x48x8-v1';

  /// 平台工厂是否已配置（幂等标记，避免重复设置全局 databaseFactory）。
  static bool _factoryReady = false;

  Database? _db;
  String? _dbPath;

  /// 当前运行平台是否为移动端（Android / iOS）。
  static bool get isMobilePlatform => Platform.isAndroid || Platform.isIOS;

  /// 当前运行平台是否为桌面端（Windows / Linux / macOS）。
  static bool get isDesktopPlatform =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  /// 按平台选择数据库工厂：双端适配的唯一入口。
  ///
  /// - Android / iOS：使用 sqflite 插件的系统 SQLite 实现，
  ///   不调用 [sqfliteFfiInit]（移动端没有 FFI 动态库，调用会直接崩溃）；
  /// - Windows / Linux / macOS：桌面端没有 sqflite 平台实现，
  ///   必须初始化 sqlite3 FFI 后使用 [databaseFactoryFfi]（本机走 winsqlite3）。
  ///
  /// 该方法幂等，可被 main() 与 [init] 重复调用；测试中已手动指定工厂时不会覆盖。
  static void configurePlatformFactory() {
    if (_factoryReady) return;
    if (isMobilePlatform) {
      mobile.databaseFactory = mobile.databaseFactorySqflitePlugin;
    } else if (isDesktopPlatform) {
      // 只有桌面端才允许初始化 sqlite3 FFI 动态库
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    _factoryReady = true;
  }

  /// 若外部（main / 单元测试）还没有指定工厂，则按平台补上默认值。
  static void _ensureFactory() {
    // databaseFactoryOrNull 在 sqflite_common 中标注为 @visibleForTesting，
    // 这里用它判断“外部是否已经指定过工厂”，避免重复设置触发 sqflite 警告。
    // ignore: invalid_use_of_visible_for_testing_member
    if (databaseFactoryOrNull != null) return;
    configurePlatformFactory();
  }

  Database get db {
    final database = _db;
    if (database == null) {
      throw StateError('数据库尚未初始化，请先调用 init()');
    }
    return database;
  }

  String get databasePath => _dbPath ?? '';

  /// 打开数据库；[overridePath] 供单元测试指定临时路径。
  ///
  /// 打开过程做了**并发去重**：界面与采集脚本可能同时触发初始化，
  /// 若两次 `openDatabase` 同时执行，第二次会撞上第一次建表时的排他锁，
  /// 直接报 `SqliteException(14): unable to open database file`。
  /// 这里用 [_opening] 缓存进行中的 Future，保证同一时刻只有一次真正打开。
  Future<Database>? _opening;

  Future<Database> init({String? overridePath}) {
    if (_db != null) return Future.value(_db!);
    return _opening ??= _open(overridePath);
  }

  Future<Database> _open(String? overridePath) async {
    _ensureFactory();
    final path = overridePath ?? await _resolveDefaultPath();
    _dbPath = path;
    _db = await openDatabase(
      path,
      version: DbConfig.version,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        // 多实例/后台备份时给锁等待留出时间，避免直接报 database is locked。
        await db.execute('PRAGMA busy_timeout = 8000');
        // WAL 降低读写互相阻塞；synchronous=NORMAL 在本地演示数据场景足够安全。
        await db.rawQuery('PRAGMA journal_mode = WAL');
        await db.execute('PRAGMA synchronous = NORMAL');
      },
      onCreate: (db, version) async {
        await _createSchema(db);
        await seedDemoData(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _migrateFromV1(db);
        }
        if (oldVersion < 3) {
          await _ensureClassesTable(db);
          // v2 旧库可能仍是 5 门课程；先补齐课程，再追加多班级演示数据。
          await _ensureDemoCourses(db);
          await _appendMultiClassDemo(db);
        }
      },
    );
    await _ensurePerformanceIndexes(_db!);
    await _ensureMetaTable(_db!);
    final marker = await _readMeta(_db!, _demoMarkerKey);
    if (marker != _demoMarkerValue) {
      // 旧演示库只有 5 门课程；启动时自动补齐到 8 门，保留已有成绩。
      await _ensureDemoCourses(_db!);
      // 旧版 6 班 × 24 人演示库自动升级为 9 班 × 48 人。
      await _ensureNineClassDemo(_db!);
      // 旧演示库的三场考试日期整体延后到 2026-11 / 2026-12 / 2027-01。
      await _ensureDemoExamDates(_db!);
      await _writeMeta(_db!, _demoMarkerKey, _demoMarkerValue);
    }
    return _db!;
  
    _opening = null;}

  /// 把演示考试日期统一到当前日期之前，保证三场考试都已结束。
  /// 只要名称和日期仍匹配任一历史版本就迁移；用户改过日期时不动。
  Future<void> _ensureDemoExamDates(Database db) async {
    const oldDateSets = <Map<String, String>>[
      {'第一次月考': '2026-09-25', '期中考试': '2026-10-30', '期末考试': '2026-11-27'},
      {'第一次月考': '2026-11-06', '期中考试': '2026-12-11', '期末考试': '2027-01-15'},
    ];
    const newDates = <String, String>{
      '第一次月考': '2026-10-09',
      '期中考试': '2026-11-13',
      '期末考试': '2026-12-04',
    };
    final rows = await db.query('exams');
    if (rows.length != oldDateSets.first.length) return;
    final current = <String, String>{
      for (final row in rows) row['name'] as String: row['exam_date'] as String,
    };
    final matchesOld = oldDateSets.any(
      (old) => old.entries.every((e) => current[e.key] == e.value),
    );
    if (!matchesOld) return;
    for (final row in rows) {
      final name = row['name'] as String;
      await db.update(
        'exams',
        {'exam_date': newDates[name]},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
  }

  /// 把旧版 6 班 × 24 人的演示库平滑扩充为 9 班 × 48 人。
  ///
  /// 只在班级名、人数、课程数与考试数都完全符合旧演示数据时执行；
  /// 已有学生按“班级 + 姓名”匹配保留，不重编学号，也不动原有成绩。
  Future<void> _ensureNineClassDemo(Database db) async {
    const oldClassNames = <String>{
      '23人工智能1班',
      '23人工智能2班',
      '23软件工程1班',
      '23软件工程2班',
      '23大数据1班',
      '23大数据2班',
    };
    final classRows = await db.query('classes');
    final names = classRows.map((row) => row['name'] as String).toSet();
    if (names.length != oldClassNames.length ||
        !names.containsAll(oldClassNames)) {
      return;
    }
    final studentRows = await db.query('students', columns: ['id']);
    if (studentRows.length != 144) return;
    for (final name in oldClassNames) {
      final count = await db.rawQuery(
        'SELECT COUNT(*) AS c FROM students WHERE class_name = ?',
        [name],
      );
      if ((count.first['c'] as int) != 24) return;
    }
    final courses = await db.query('courses', orderBy: 'sort_order, id');
    final exams = await db.query('exams', orderBy: 'seq, id');
    if (courses.length != kSeedCourses.length ||
        exams.length != kSeedExams.length) {
      return;
    }
    final courseIds = courses.map((row) => row['id'] as int).toList();
    final examIds = exams.map((row) => row['id'] as int).toList();

    await db.transaction((txn) async {
      for (var i = 0; i < kSeedClasses.length; i++) {
        await txn.insert('classes', {
          'name': kSeedClasses[i],
          'sort_order': i,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.update(
          'classes',
          {'sort_order': i},
          where: 'name = ?',
          whereArgs: [kSeedClasses[i]],
        );
      }
      for (var s = 0; s < kSeedStudents.length; s++) {
        final student = kSeedStudents[s];
        final existing = await txn.query(
          'students',
          columns: ['id'],
          where: 'class_name = ? AND name = ?',
          whereArgs: [student.className, student.name],
          limit: 1,
        );
        if (existing.isNotEmpty) continue;
        final id = await txn.insert('students', {
          'student_no': student.no,
          'name': student.name,
          'age': student.age,
          'class_name': student.className,
          'created_at': '2026-09-01 08:00:00',
        });
        final batch = txn.batch();
        for (var e = 0; e < kSeedScores[s].length; e++) {
          for (var c = 0; c < kSeedScores[s][e].length; c++) {
            batch.insert('scores', {
              'student_id': id,
              'course_id': courseIds[c],
              'exam_id': examIds[e],
              'score': kSeedScores[s][e][c],
            });
          }
        }
        await batch.commit(noResult: true);
      }
    });
  }

  /// 选择可写的数据库目录。
  ///
  /// 移动端走 sqflite 提供的应用私有目录（无需申请存储权限）；
  /// 桌面端依次尝试：%APPDATA% → %LOCALAPPDATA% → 可执行文件所在目录 →
  /// 当前工作目录 → 系统临时目录，确保在受限账户、便携运行、
  /// 只读安装目录等场景下依然可以正常启动。
  Future<String> _resolveDefaultPath() async {
    if (isMobilePlatform) {
      return _resolveMobilePath();
    }
    for (final dir in _candidateDirs()) {
      try {
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        final probe = File(p.join(dir.path, '.write_probe'));
        await probe.writeAsString('ok', flush: true);
        await probe.delete();
        return p.join(dir.path, DbConfig.fileName);
      } catch (_) {
        continue;
      }
    }
    return p.join(Directory.systemTemp.path, DbConfig.fileName);
  }

  /// 移动端数据库路径：`getDatabasesPath()` 在 Android 上返回
  /// `/data/user/0/<包名>/databases`，iOS 上返回应用沙盒目录，二者均可直接写入。
  Future<String> _resolveMobilePath() async {
    try {
      final base = await getDatabasesPath();
      final dir = Directory(base);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final probe = File(p.join(dir.path, '.write_probe'));
      await probe.writeAsString('ok', flush: true);
      await probe.delete();
      return p.join(dir.path, DbConfig.fileName);
    } catch (_) {
      // 极端情况下退回缓存目录，保证应用仍可启动。
      final fallback = Directory(
        p.join(Directory.systemTemp.path, 'StudentScoreApp'),
      );
      if (!await fallback.exists()) {
        await fallback.create(recursive: true);
      }
      return p.join(fallback.path, DbConfig.fileName);
    }
  }

  Iterable<Directory> _candidateDirs() sync* {
    if (Platform.isWindows) {
      final appData = Platform.environment['APPDATA'];
      if (appData != null && appData.isNotEmpty) {
        yield Directory(p.join(appData, 'StudentScoreApp'));
      }
      final localAppData = Platform.environment['LOCALAPPDATA'];
      if (localAppData != null && localAppData.isNotEmpty) {
        yield Directory(p.join(localAppData, 'StudentScoreApp'));
      }
    }
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    yield Directory(p.join(exeDir, 'student_score_data'));
    yield Directory(p.join(Directory.current.path, 'student_score_data'));
    yield Directory(p.join(Directory.systemTemp.path, 'StudentScoreApp'));
  }

  // ---------------------------------------------------------------------------
  // 建表与初始化数据
  // ---------------------------------------------------------------------------

  /// 为已有数据库补建复合索引；IF NOT EXISTS 保证可重复执行。
  Future<void> _ensurePerformanceIndexes(Database db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_scores_student_exam_course '
      'ON scores(student_id, exam_id, course_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_scores_exam_course '
      'ON scores(exam_id, course_id)',
    );
  }

  Future<void> _ensureMetaTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_meta(
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<String?> _readMeta(Database db, String key) async {
    final rows = await db.query(
      'app_meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> _writeMeta(Database db, String key, String value) async {
    await db.insert('app_meta', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE classes(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE students(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        student_no TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        age INTEGER NOT NULL CHECK(age BETWEEN 15 AND 60),
        class_name TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE courses(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        credit REAL NOT NULL DEFAULT 2.0,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE exams(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        exam_date TEXT NOT NULL,
        seq INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE scores(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        student_id INTEGER NOT NULL REFERENCES students(id) ON DELETE CASCADE,
        course_id INTEGER NOT NULL REFERENCES courses(id) ON DELETE CASCADE,
        exam_id INTEGER NOT NULL REFERENCES exams(id) ON DELETE CASCADE,
        score REAL NOT NULL CHECK(score >= 0 AND score <= 100),
        UNIQUE(student_id, course_id, exam_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_meta(
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_scores_student ON scores(student_id)');
    await db.execute('CREATE INDEX idx_scores_exam ON scores(exam_id)');
    await db.execute('CREATE INDEX idx_students_class ON students(class_name)');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_scores_student_exam_course '
      'ON scores(student_id, exam_id, course_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_scores_exam_course '
      'ON scores(exam_id, course_id)',
    );
  }

  /// 为旧版单班级数据库补建 classes 表，并从现有学生反填班级。
  Future<void> _ensureClassesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS classes(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_students_class ON students(class_name)',
    );
    final rows = await db.rawQuery(
      'SELECT class_name FROM students GROUP BY class_name ORDER BY MIN(id)',
    );
    if (rows.isEmpty) {
      await db.insert('classes', {'name': AppInfo.className, 'sort_order': 0});
      return;
    }
    for (var i = 0; i < rows.length; i++) {
      final name = (rows[i]['class_name'] as String?)?.trim() ?? '';
      if (name.isEmpty) continue;
      await db.insert('classes', {
        'name': name,
        'sort_order': i,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  /// 旧版单班级演示库升级到多班级演示库。
  ///
  /// 只认“最初的 12 名演示学生且没有新增学生”的干净演示库：
  /// 追加 23人工智能1班 / 23大数据1班与 16 名演示学生；
  /// 不覆盖任何已有成绩，用户自己改过的数据保持不变。
  Future<void> _appendMultiClassDemo(Database db) async {
    final studentRows = await db.query('students', columns: ['student_no']);
    if (studentRows.length != 12) return;
    final numbers = studentRows
        .map((row) => row['student_no'] as String)
        .toSet();
    final legacyNumbersOld = <String>{
      for (var i = 1; i <= 12; i++)
        '202303094303${i.toString().padLeft(2, '0')}',
    };
    final legacyNumbersNew = <String>{
      for (var i = 1; i <= 12; i++)
        '202303095002${i.toString().padLeft(2, '0')}',
    };
    if (!numbers.containsAll(legacyNumbersOld) &&
        !numbers.containsAll(legacyNumbersNew)) {
      return;
    }
    final courses = await db.query('courses', orderBy: 'sort_order, id');
    final exams = await db.query('exams', orderBy: 'seq, id');
    if (courses.length != kSeedCourses.length ||
        exams.length != kSeedExams.length) {
      return;
    }
    for (var i = 0; i < kSeedClasses.length; i++) {
      await db.insert('classes', {
        'name': kSeedClasses[i],
        'sort_order': i,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      await db.update(
        'classes',
        {'sort_order': i},
        where: 'name = ?',
        whereArgs: [kSeedClasses[i]],
      );
    }
    final courseIds = courses.map((row) => row['id'] as int).toList();
    final examIds = exams.map((row) => row['id'] as int).toList();
    // 保留旧 12 人的原成绩；补齐 6 个班共 144 人，已有学号跳过。
    for (var s = 0; s < kSeedStudents.length; s++) {
      final student = kSeedStudents[s];
      final existing = await db.query(
        'students',
        columns: ['id'],
        where: 'student_no = ?',
        whereArgs: [student.no],
        limit: 1,
      );
      if (existing.isNotEmpty) continue;
      final id = await db.insert('students', {
        'student_no': student.no,
        'name': student.name,
        'age': student.age,
        'class_name': student.className,
        'created_at': '2026-09-01 08:00:00',
      });
      final batch = db.batch();
      for (var e = 0; e < kSeedScores[s].length; e++) {
        for (var c = 0; c < kSeedScores[s][e].length; c++) {
          batch.insert('scores', {
            'student_id': id,
            'course_id': courseIds[c],
            'exam_id': examIds[e],
            'score': kSeedScores[s][e][c],
          });
        }
      }
      await batch.commit(noResult: true);
    }
  }

  /// 旧演示库只有前 5 门课程时，自动补齐后 3 门及对应成绩。
  ///
  /// 只在课程名恰好等于 `kSeedCourses.take(5)` 时执行；用户自建课程或
  /// 已经 8 门课程时直接返回，不触碰任何数据。已存在的成绩也跳过。
  Future<void> _ensureDemoCourses(Database db) async {
    final courses = await db.query('courses', orderBy: 'sort_order, id');
    if (courses.length != 5) return;
    final expected = kSeedCourses.take(5).map((c) => c.name).toSet();
    final actual = courses.map((row) => row['name'] as String).toSet();
    if (!actual.containsAll(expected) || actual.length != 5) return;
    final students = await db.query('students', columns: ['id']);
    if (students.isEmpty) return;
    final exams = await db.query('exams', orderBy: 'seq, id');
    if (exams.isEmpty) return;

    await db.transaction((txn) async {
      for (var i = 5; i < kSeedCourses.length; i++) {
        final c = kSeedCourses[i];
        await txn.insert('courses', {
          'name': c.name,
          'credit': c.credit,
          'sort_order': i,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      final allCourses = await txn.query('courses', orderBy: 'sort_order, id');
      final newCourses = allCourses.skip(5).toList(growable: false);
      if (newCourses.isEmpty) return;
      for (var s = 0; s < students.length; s++) {
        final studentId = students[s]['id'] as int;
        final existing = await txn.query(
          'scores',
          where: 'student_id = ?',
          whereArgs: [studentId],
        );
        final byExam = <int, List<double>>{};
        for (final row in existing) {
          final examId = row['exam_id'] as int;
          byExam
              .putIfAbsent(examId, () => <double>[])
              .add((row['score'] as num).toDouble());
        }
        for (var e = 0; e < exams.length; e++) {
          final examId = exams[e]['id'] as int;
          final oldScores = byExam[examId] ?? const <double>[];
          final mean = oldScores.isEmpty
              ? 75.0
              : oldScores.reduce((a, b) => a + b) / oldScores.length;
          for (var ci = 0; ci < newCourses.length; ci++) {
            final jitter = ((((s * 37 + e * 11 + ci * 7) % 13) - 6) * 0.55)
                .toDouble();
            final offset = const [-1.5, -2.5, -0.5][ci % 3];
            final value = (mean + offset + jitter).clamp(35.0, 100.0);
            await txn.insert('scores', {
              'student_id': studentId,
              'course_id': newCourses[ci]['id'],
              'exam_id': examId,
              'score': value,
            }, conflictAlgorithm: ConflictAlgorithm.ignore);
          }
        }
      }
    });
  }

  /// 确保学生所属班级已登记在 classes 表中（导入 CSV / 新增学生时使用）。
  Future<void> _ensureClassRegistered(
    DatabaseExecutor executor,
    String className,
  ) async {
    final name = className.trim();
    if (name.isEmpty) return;
    final next = await executor.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 AS next FROM classes',
    );
    final sortOrder = (next.first['next'] as num?)?.toInt() ?? 0;
    await executor.insert('classes', {
      'name': name,
      'sort_order': sortOrder,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// 首次启动写入演示数据（9 个班级 × 48 人 = 432 名学生 / 8 门课程 × 3 次考试）。
  static Future<void> seedDemoData(
    DatabaseExecutor db, {
    bool clear = false,
  }) async {
    if (clear) {
      await db.delete('scores');
      await db.delete('students');
      await db.delete('courses');
      await db.delete('exams');
      await db.delete('classes');
    }
    for (var i = 0; i < kSeedClasses.length; i++) {
      await db.insert('classes', {
        'name': kSeedClasses[i],
        'sort_order': i,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    final courseIds = <int>[];
    for (var i = 0; i < kSeedCourses.length; i++) {
      final c = kSeedCourses[i];
      courseIds.add(
        await db.insert('courses', {
          'name': c.name,
          'credit': c.credit,
          'sort_order': i,
        }),
      );
    }
    final examIds = <int>[];
    for (var i = 0; i < kSeedExams.length; i++) {
      final e = kSeedExams[i];
      examIds.add(
        await db.insert('exams', {
          'name': e.name,
          'exam_date': e.date,
          'seq': i + 1,
        }),
      );
    }
    for (var s = 0; s < kSeedStudents.length; s++) {
      final stu = kSeedStudents[s];
      final studentId = await db.insert('students', {
        'student_no': stu.no,
        'name': stu.name,
        'age': stu.age,
        'class_name': stu.className,
        'created_at': '2026-09-01 08:00:00',
      });
      final batch = db.batch();
      for (var e = 0; e < kSeedScores[s].length; e++) {
        for (var c = 0; c < kSeedScores[s][e].length; c++) {
          batch.insert('scores', {
            'student_id': studentId,
            'course_id': courseIds[c],
            'exam_id': examIds[e],
            'score': kSeedScores[s][e][c],
          });
        }
      }
      await batch.commit(noResult: true);
    }
  }

  /// 从旧版本（students 表用 JSON 保存成绩）迁移数据。
  Future<void> _migrateFromV1(Database db) async {
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='students'",
    );
    if (tables.isEmpty) {
      await _createSchema(db);
      return;
    }
    await db.execute('ALTER TABLE students RENAME TO students_legacy');
    await _createSchema(db);
    final courseId = await db.insert('courses', {
      'name': '历史综合成绩',
      'credit': 2.0,
      'sort_order': 99,
    });
    final examId = await db.insert('exams', {
      'name': '历史成绩',
      'exam_date': '2026-09-01',
      'seq': 0,
    });
    final legacy = await db.query('students_legacy');
    for (final row in legacy) {
      final newId = await db.insert('students', {
        'student_no': row['studentId'],
        'name': row['name'],
        'age': row['age'],
        'class_name': AppInfo.className,
        'created_at': '2026-09-01 08:00:00',
      });
      final raw = row['scores'];
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List && decoded.isNotEmpty) {
          final values = decoded.map((e) => (e as num).toDouble()).toList();
          final avg = values.reduce((a, b) => a + b) / values.length;
          await db.insert('scores', {
            'student_id': newId,
            'course_id': courseId,
            'exam_id': examId,
            'score': avg,
          });
        }
      }
    }
    await db.execute('DROP TABLE students_legacy');
  }

  // ---------------------------------------------------------------------------
  // 读取
  // ---------------------------------------------------------------------------

  Future<DatabaseSnapshot> loadSnapshot() async {
    final students = (await db.query(
      'students',
      orderBy: 'student_no',
    )).map(Student.fromMap).toList(growable: false);
    final courses = (await db.query(
      'courses',
      orderBy: 'sort_order, id',
    )).map(Course.fromMap).toList(growable: false);
    final exams = (await db.query(
      'exams',
      orderBy: 'seq',
    )).map(Exam.fromMap).toList(growable: false);
    var classes = (await db.query(
      'classes',
      orderBy: 'sort_order, id',
    )).map(SchoolClass.fromMap).toList(growable: false);
    if (classes.isEmpty && students.isNotEmpty) {
      final names = <String>[];
      for (final student in students) {
        if (student.className.trim().isEmpty) continue;
        if (!names.contains(student.className)) names.add(student.className);
      }
      classes = [
        for (var i = 0; i < names.length; i++)
          SchoolClass(id: i + 1, name: names[i], sortOrder: i),
      ];
    }
    final rows = await db.query('scores');
    final scores = <int, Map<int, Map<int, double>>>{};
    for (final row in rows) {
      final sid = row['student_id'] as int;
      final eid = row['exam_id'] as int;
      final cid = row['course_id'] as int;
      final value = (row['score'] as num).toDouble();
      scores
              .putIfAbsent(sid, () => <int, Map<int, double>>{})
              .putIfAbsent(eid, () => <int, double>{})[cid] =
          value;
    }
    return DatabaseSnapshot(
      students: students,
      courses: courses,
      exams: exams,
      classes: classes,
      scores: scores,
    );
  }

  Future<bool> studentNoExists(String studentNo, {int? excludeId}) async {
    final result = await db.query(
      'students',
      columns: ['id'],
      where: excludeId == null
          ? 'student_no = ?'
          : 'student_no = ? AND id <> ?',
      whereArgs: excludeId == null ? [studentNo] : [studentNo, excludeId],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  // ---------------------------------------------------------------------------
  // 写入
  // ---------------------------------------------------------------------------

  /// 新增学生及其当前考试的各科成绩，返回新学生主键。
  Future<int> insertStudent({
    required Student student,
    required Map<int, double> scores,
    required int examId,
  }) async {
    return db.transaction((txn) async {
      await _ensureClassRegistered(txn, student.className);
      final id = await txn.insert('students', student.toMap());
      final batch = txn.batch();
      scores.forEach((courseId, score) {
        batch.insert('scores', {
          'student_id': id,
          'course_id': courseId,
          'exam_id': examId,
          'score': score,
        });
      });
      await batch.commit(noResult: true);
      return id;
    });
  }

  /// 更新学生信息与该次考试的成绩（先删后插，保证成绩同步）。
  Future<void> updateStudent({
    required Student student,
    required Map<int, double> scores,
    required int examId,
  }) async {
    final id = student.id!;
    await db.transaction((txn) async {
      await _ensureClassRegistered(txn, student.className);
      await txn.update(
        'students',
        student.toMap()..remove('id'),
        where: 'id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        'scores',
        where: 'student_id = ? AND exam_id = ?',
        whereArgs: [id, examId],
      );
      final batch = txn.batch();
      scores.forEach((courseId, score) {
        batch.insert('scores', {
          'student_id': id,
          'course_id': courseId,
          'exam_id': examId,
          'score': score,
        });
      });
      await batch.commit(noResult: true);
    });
  }

  /// 删除学生，成绩记录由外键级联删除。
  Future<int> deleteStudent(int id) {
    return db.delete('students', where: 'id = ?', whereArgs: [id]);
  }

  /// 仅更新成绩（供撤销删除等场景使用）。
  Future<void> upsertScores({
    required int studentId,
    required Map<int, double> scores,
    required int examId,
  }) async {
    final batch = db.batch();
    scores.forEach((courseId, score) {
      batch.insert('scores', {
        'student_id': studentId,
        'course_id': courseId,
        'exam_id': examId,
        'score': score,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    await batch.commit(noResult: true);
  }

  // ---------------------------------------------------------------------------
  // 课程管理（课程与考试管理页）
  // ---------------------------------------------------------------------------

  /// 新增课程，返回新主键；名称重复时抛出 [DuplicateNameException]。
  Future<int> insertCourse({
    required String name,
    required double credit,
    required int sortOrder,
  }) async {
    try {
      return await db.insert('courses', {
        'name': name,
        'credit': credit,
        'sort_order': sortOrder,
      });
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) throw DuplicateNameException(name);
      rethrow;
    }
  }

  /// 更新课程；名称与其他课程重复时抛出 [DuplicateNameException]。
  Future<void> updateCourse({
    required int id,
    required String name,
    required double credit,
    required int sortOrder,
  }) async {
    await db.transaction((txn) async {
      try {
        await txn.update(
          'courses',
          {'name': name, 'credit': credit, 'sort_order': sortOrder},
          where: 'id = ?',
          whereArgs: [id],
        );
      } on DatabaseException catch (e) {
        if (e.isUniqueConstraintError()) throw DuplicateNameException(name);
        rethrow;
      }
    });
  }

  /// 删除课程并返回被级联删除的成绩条数（删除前用 COUNT 统计）。
  Future<int> deleteCourse(int id) async {
    return db.transaction((txn) async {
      final count = await _countScores(
        txn,
        where: 'course_id = ?',
        whereArgs: [id],
      );
      await txn.delete('courses', where: 'id = ?', whereArgs: [id]);
      return count;
    });
  }

  // ---------------------------------------------------------------------------
  // 考试管理（课程与考试管理页）
  // ---------------------------------------------------------------------------

  /// 新增考试场次，返回新主键；名称重复时抛出 [DuplicateNameException]。
  Future<int> insertExam({
    required String name,
    required String date,
    required int seq,
  }) async {
    try {
      return await db.insert('exams', {
        'name': name,
        'exam_date': date,
        'seq': seq,
      });
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) throw DuplicateNameException(name);
      rethrow;
    }
  }

  /// 更新考试场次；名称与其他场次重复时抛出 [DuplicateNameException]。
  Future<void> updateExam({
    required int id,
    required String name,
    required String date,
    required int seq,
  }) async {
    await db.transaction((txn) async {
      try {
        await txn.update(
          'exams',
          {'name': name, 'exam_date': date, 'seq': seq},
          where: 'id = ?',
          whereArgs: [id],
        );
      } on DatabaseException catch (e) {
        if (e.isUniqueConstraintError()) throw DuplicateNameException(name);
        rethrow;
      }
    });
  }

  /// 删除考试场次并返回被级联删除的成绩条数（删除前用 COUNT 统计）。
  Future<int> deleteExam(int id) async {
    return db.transaction((txn) async {
      final count = await _countScores(
        txn,
        where: 'exam_id = ?',
        whereArgs: [id],
      );
      await txn.delete('exams', where: 'id = ?', whereArgs: [id]);
      return count;
    });
  }

  Future<int> _countScores(
    DatabaseExecutor txn, {
    required String where,
    required List<Object?> whereArgs,
  }) async {
    final rows = await txn.rawQuery(
      'SELECT COUNT(*) FROM scores WHERE $where',
      whereArgs,
    );
    if (rows.isEmpty) return 0;
    return (rows.first.values.first as num?)?.toInt() ?? 0;
  }

  // ---------------------------------------------------------------------------
  // 班级注册表
  // ---------------------------------------------------------------------------

  /// 新增班级；名称重复时抛出 [DuplicateNameException]。
  Future<int> insertClass(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('班级名称不能为空');
    }
    final rows = await db.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 AS next FROM classes',
    );
    final sortOrder = (rows.first['next'] as num?)?.toInt() ?? 0;
    try {
      return await db.insert('classes', {
        'name': trimmed,
        'sort_order': sortOrder,
      });
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) throw DuplicateNameException(trimmed);
      rethrow;
    }
  }

  /// 重命名班级：同时更新班级注册表与所有学生的 class_name。
  Future<void> renameClass(String oldName, String newName) async {
    final next = newName.trim();
    final current = oldName.trim();
    if (next.isEmpty) {
      throw const FormatException('班级名称不能为空');
    }
    if (next == current) return;
    await db.transaction((txn) async {
      try {
        await txn.update(
          'classes',
          {'name': next},
          where: 'name = ?',
          whereArgs: [current],
        );
        await txn.update(
          'students',
          {'class_name': next},
          where: 'class_name = ?',
          whereArgs: [current],
        );
      } on DatabaseException catch (e) {
        if (e.isUniqueConstraintError()) throw DuplicateNameException(next);
        rethrow;
      }
    });
  }

  /// 删除空班级；仍有学生时抛出 [ClassNotEmptyException]。
  Future<void> deleteClass(String name) async {
    final trimmed = name.trim();
    final countRows = await db.rawQuery(
      'SELECT COUNT(*) FROM students WHERE class_name = ?',
      [trimmed],
    );
    final count = (countRows.first.values.first as num?)?.toInt() ?? 0;
    if (count > 0) {
      throw ClassNotEmptyException(trimmed, count);
    }
    await db.delete('classes', where: 'name = ?', whereArgs: [trimmed]);
  }

  /// 把指定学生批量转到目标班级；只改 class_name，不动成绩。
  ///
  /// 目标班级必须已存在。全部更新在一个事务中完成，返回实际迁移人数。
  Future<int> moveStudentsToClass({
    required List<int> studentIds,
    required String targetClassName,
  }) async {
    final target = targetClassName.trim();
    if (target.isEmpty) {
      throw const FormatException('目标班级不能为空');
    }
    if (studentIds.isEmpty) return 0;
    final classRows = await db.query(
      'classes',
      columns: ['name'],
      where: 'name = ?',
      whereArgs: [target],
      limit: 1,
    );
    if (classRows.isEmpty) {
      throw FormatException('目标班级「$target」不存在');
    }
    final ids = studentIds.toSet().toList(growable: false);
    final placeholders = List.filled(ids.length, '?').join(',');
    return db.transaction((txn) {
      return txn.update(
        'students',
        {'class_name': target},
        where: 'id IN ($placeholders)',
        whereArgs: ids,
      );
    });
  }

  /// 批量保存成绩网格：[cells] 为空值表示“不录入 / 删除该条”。
  ///
  /// 全部写入在一个事务中完成，使用 INSERT OR REPLACE 保证
  /// (student_id, course_id, exam_id) 唯一约束下可重复保存。
  /// 返回实际写入的成绩条数（不含删除项）。
  Future<int> saveScoreGrid({
    required int examId,
    required Map<ScoreCell, double?> cells,
  }) async {
    if (cells.isEmpty) return 0;
    return db.transaction((txn) async {
      final batch = txn.batch();
      var written = 0;
      cells.forEach((cell, score) {
        if (score == null) {
          batch.delete(
            'scores',
            where: 'student_id = ? AND course_id = ? AND exam_id = ?',
            whereArgs: [cell.studentId, cell.courseId, examId],
          );
        } else {
          batch.insert('scores', {
            'student_id': cell.studentId,
            'course_id': cell.courseId,
            'exam_id': examId,
            'score': score,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
          written++;
        }
      });
      await batch.commit(noResult: true);
      return written;
    });
  }

  /// 恢复一条被删除的学生记录及其全部历史成绩，返回新主键。
  Future<int> restoreStudent({
    required Student student,
    required Map<int, Map<int, double>> scoresByExam,
  }) {
    return db.transaction((txn) async {
      await _ensureClassRegistered(txn, student.className);
      final id = await txn.insert('students', student.toMap()..remove('id'));
      final batch = txn.batch();
      for (final exam in scoresByExam.entries) {
        for (final course in exam.value.entries) {
          batch.insert('scores', {
            'student_id': id,
            'course_id': course.key,
            'exam_id': exam.key,
            'score': course.value,
          });
        }
      }
      await batch.commit(noResult: true);
      return id;
    });
  }

  /// 从 CSV 导入行批量写入成绩。
  ///
  /// [overwrite] 为 true 时覆盖已存在学号的姓名/年龄/班级与本次考试成绩；
  /// 为 false 时跳过已存在的学号。全部操作在同一个事务中完成。
  Future<({int inserted, int updated, int skipped})> importRows({
    required List<
      ({
        String studentNo,
        String name,
        int age,
        String className,
        Map<int, double> scores,
      })
    >
    rows,
    required int examId,
    required bool overwrite,
  }) async {
    return db.transaction((txn) async {
      var inserted = 0;
      var updated = 0;
      var skipped = 0;
      for (final row in rows) {
        await _ensureClassRegistered(txn, row.className);
        final existing = await txn.query(
          'students',
          columns: ['id'],
          where: 'student_no = ?',
          whereArgs: [row.studentNo],
          limit: 1,
        );
        int studentId;
        if (existing.isEmpty) {
          studentId = await txn.insert('students', {
            'student_no': row.studentNo,
            'name': row.name,
            'age': row.age,
            'class_name': row.className,
            'created_at': '2026-12-01 08:00:00',
          });
          inserted++;
        } else if (overwrite) {
          studentId = existing.first['id'] as int;
          await txn.update(
            'students',
            {'name': row.name, 'age': row.age, 'class_name': row.className},
            where: 'id = ?',
            whereArgs: [studentId],
          );
          await txn.delete(
            'scores',
            where: 'student_id = ? AND exam_id = ?',
            whereArgs: [studentId, examId],
          );
          updated++;
        } else {
          skipped++;
          continue;
        }
        final batch = txn.batch();
        row.scores.forEach((courseId, score) {
          batch.insert('scores', {
            'student_id': studentId,
            'course_id': courseId,
            'exam_id': examId,
            'score': score,
          });
        });
        await batch.commit(noResult: true);
      }
      return (inserted: inserted, updated: updated, skipped: skipped);
    });
  }

  Future<void> clearAll() async {
    await db.transaction((txn) async {
      await txn.delete('scores');
      await txn.delete('students');
    });
  }

  Future<void> resetDemoData() async {
    await db.transaction((txn) async {
      await seedDemoData(txn, clear: true);
    });
  }

  // ---------------------------------------------------------------------------
  // 备份与恢复（JSON）
  // ---------------------------------------------------------------------------

  Future<String> exportJson() async {
    final snapshot = await loadSnapshot();
    final data = <String, Object?>{
      'app': AppInfo.appName,
      'version': AppInfo.version,
      'formatVersion': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'students': snapshot.students.map((e) => e.toMap()).toList(),
      'classes': snapshot.classes.map((e) => e.toMap()).toList(),
      'courses': snapshot.courses.map((e) => e.toMap()).toList(),
      'exams': snapshot.exams.map((e) => e.toMap()).toList(),
      'scores': snapshot.scores.entries.expand((student) {
        return student.value.entries.expand((exam) {
          return exam.value.entries.map(
            (course) => {
              'studentId': student.key,
              'examId': exam.key,
              'courseId': course.key,
              'score': course.value,
            },
          );
        });
      }).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  /// 从 JSON 备份恢复全部数据。
  ///
  /// 所有行先完成类型、唯一性、值域与外键引用校验，再开启覆盖事务。
  /// 任一行不合法都会在触碰数据库之前失败；事务内的异常也会整体回滚。
  Future<void> importJson(String content) async {
    final backup = _validateBackup(content);
    await db.transaction((txn) async {
      await txn.delete('scores');
      await txn.delete('students');
      await txn.delete('courses');
      await txn.delete('exams');
      await txn.delete('classes');
      await txn.delete(
        'app_meta',
        where: 'key = ?',
        whereArgs: [_demoMarkerKey],
      );
      final batch = txn.batch();
      for (final row in backup.classes) {
        batch.insert('classes', row);
      }
      for (final row in backup.courses) {
        batch.insert('courses', row);
      }
      for (final row in backup.exams) {
        batch.insert('exams', row);
      }
      for (final row in backup.students) {
        batch.insert('students', row);
      }
      for (final row in backup.scores) {
        batch.insert('scores', row);
      }
      await batch.commit(noResult: true);
    });
  }

  _ValidatedBackup _validateBackup(String content) {
    final Object? decoded;
    try {
      decoded = jsonDecode(content);
    } on FormatException {
      throw const FormatException('备份不是有效的 JSON 文件，原数据未修改');
    }
    if (decoded is! Map) {
      throw const FormatException('备份顶层必须是 JSON 对象，原数据未修改');
    }
    final data = _rowMap(decoded, '备份');
    if (data['app'] != AppInfo.appName) {
      throw const FormatException('这不是本系统生成的备份文件，原数据未修改');
    }
    if (data['version'] is! String ||
        (data['version'] as String).trim().isEmpty) {
      throw const FormatException('备份缺少有效的版本标识，原数据未修改');
    }
    final formatVersion = data['formatVersion'];
    if (formatVersion != null && formatVersion != 1) {
      throw const FormatException('备份格式版本不受支持，原数据未修改');
    }

    final students = <Map<String, Object?>>[];
    final classes = <Map<String, Object?>>[];
    final courses = <Map<String, Object?>>[];
    final exams = <Map<String, Object?>>[];
    final scores = <Map<String, Object?>>[];
    final studentIds = <int>{};
    final classIds = <int>{};
    final classNames = <String>{};
    final courseIds = <int>{};
    final examIds = <int>{};
    final studentNumbers = <String>{};
    final courseNames = <String>{};
    final examNames = <String>{};

    for (final entry in _tableRows(data, 'students').indexed) {
      final where = '学生表第 ${entry.$1 + 1} 行';
      final row = entry.$2;
      final id = _integer(row, 'id', where, min: 1);
      final studentNo = _text(row, 'student_no', where, maxLength: 64);
      final age = _integer(row, 'age', where, min: 15, max: 60);
      if (!studentIds.add(id)) {
        throw FormatException('$where：学生 ID $id 重复，原数据未修改');
      }
      if (!studentNumbers.add(studentNo)) {
        throw FormatException('$where：学号 $studentNo 重复，原数据未修改');
      }
      students.add({
        'id': id,
        'student_no': studentNo,
        'name': _text(row, 'name', where, maxLength: 128),
        'age': age,
        'class_name': _text(row, 'class_name', where, maxLength: 128),
        'created_at': _text(
          row,
          'created_at',
          where,
          allowEmpty: true,
          maxLength: 64,
        ),
      });
    }

    if (data['classes'] != null) {
      for (final entry in _tableRows(data, 'classes').indexed) {
        final where = '班级表第 ${entry.$1 + 1} 行';
        final row = entry.$2;
        final id = _integer(row, 'id', where, min: 1);
        final name = _text(row, 'name', where, maxLength: 128);
        if (!classIds.add(id)) {
          throw FormatException('$where：班级 ID $id 重复，原数据未修改');
        }
        if (!classNames.add(name)) {
          throw FormatException('$where：班级名称 $name 重复，原数据未修改');
        }
        classes.add({
          'id': id,
          'name': name,
          'sort_order': _integer(
            row,
            'sort_order',
            where,
            min: 0,
            max: 1000000,
          ),
        });
      }
    }

    // 兼容 v1/v2 旧备份：没有 classes 字段时，从学生班级反填。
    if (classes.isEmpty) {
      final names = <String>[];
      for (final row in students) {
        final name = (row['class_name'] as String?)?.trim() ?? '';
        if (name.isEmpty || names.contains(name)) continue;
        names.add(name);
      }
      for (var i = 0; i < names.length; i++) {
        classes.add({'id': i + 1, 'name': names[i], 'sort_order': i});
      }
    }

    for (final entry in _tableRows(data, 'courses').indexed) {
      final where = '课程表第 ${entry.$1 + 1} 行';
      final row = entry.$2;
      final id = _integer(row, 'id', where, min: 1);
      final name = _text(row, 'name', where, maxLength: 128);
      final credit = _number(row, 'credit', where, min: 0, max: 100);
      if (!courseIds.add(id)) {
        throw FormatException('$where：课程 ID $id 重复，原数据未修改');
      }
      if (!courseNames.add(name)) {
        throw FormatException('$where：课程名称 $name 重复，原数据未修改');
      }
      courses.add({
        'id': id,
        'name': name,
        'credit': credit,
        'sort_order': _integer(row, 'sort_order', where, min: 0, max: 1000000),
      });
    }

    for (final entry in _tableRows(data, 'exams').indexed) {
      final where = '考试表第 ${entry.$1 + 1} 行';
      final row = entry.$2;
      final id = _integer(row, 'id', where, min: 1);
      final name = _text(row, 'name', where, maxLength: 128);
      if (!examIds.add(id)) {
        throw FormatException('$where：考试 ID $id 重复，原数据未修改');
      }
      if (!examNames.add(name)) {
        throw FormatException('$where：考试名称 $name 重复，原数据未修改');
      }
      exams.add({
        'id': id,
        'name': name,
        'exam_date': _text(
          row,
          'exam_date',
          where,
          allowEmpty: true,
          maxLength: 32,
        ),
        'seq': _integer(row, 'seq', where, min: 0, max: 1000000),
      });
    }

    final scoreKeys = <String>{};
    for (final entry in _tableRows(data, 'scores').indexed) {
      final where = '成绩表第 ${entry.$1 + 1} 行';
      final row = entry.$2;
      final studentId = _integer(row, 'studentId', where, min: 1);
      final courseId = _integer(row, 'courseId', where, min: 1);
      final examId = _integer(row, 'examId', where, min: 1);
      if (!studentIds.contains(studentId) ||
          !courseIds.contains(courseId) ||
          !examIds.contains(examId)) {
        throw FormatException('$where：学生、课程或考试引用不存在，原数据未修改');
      }
      if (!scoreKeys.add('$studentId:$examId:$courseId')) {
        throw FormatException('$where：同一学生、课程与考试的成绩重复，原数据未修改');
      }
      scores.add({
        'student_id': studentId,
        'course_id': courseId,
        'exam_id': examId,
        'score': _number(row, 'score', where, min: 0, max: 100),
      });
    }
    return _ValidatedBackup(
      students: students,
      classes: classes,
      courses: courses,
      exams: exams,
      scores: scores,
    );
  }

  static List<Map<String, Object?>> _tableRows(
    Map<String, Object?> data,
    String table,
  ) {
    final value = data[table];
    if (value is! List) {
      throw FormatException('备份的 $table 必须是数组，原数据未修改');
    }
    return [
      for (var i = 0; i < value.length; i++)
        _rowMap(value[i], '$table 第 ${i + 1} 行'),
    ];
  }

  static Map<String, Object?> _rowMap(Object? value, String where) {
    if (value is! Map) {
      throw FormatException('$where 必须是对象，原数据未修改');
    }
    final result = <String, Object?>{};
    for (final entry in value.entries) {
      final key = entry.key;
      if (key is! String) {
        throw FormatException('$where 包含非文本字段名，原数据未修改');
      }
      result[key] = entry.value;
    }
    return result;
  }

  static int _integer(
    Map<String, Object?> row,
    String key,
    String where, {
    required int min,
    int? max,
  }) {
    final value = row[key];
    if (value is! int || value < min || (max != null && value > max)) {
      final range = max == null ? '不小于 $min' : '在 $min～$max 之间';
      throw FormatException('$where 的 $key 必须为$range的整数，原数据未修改');
    }
    return value;
  }

  static double _number(
    Map<String, Object?> row,
    String key,
    String where, {
    required double min,
    required double max,
  }) {
    final value = row[key];
    if (value is! num || !value.isFinite || value < min || value > max) {
      throw FormatException('$where 的 $key 必须为 $min～$max 的有效数值，原数据未修改');
    }
    return value.toDouble();
  }

  static String _text(
    Map<String, Object?> row,
    String key,
    String where, {
    bool allowEmpty = false,
    required int maxLength,
  }) {
    final value = row[key];
    if (value is! String ||
        (!allowEmpty && value.trim().isEmpty) ||
        value.length > maxLength) {
      throw FormatException('$where 的 $key 文本不合法，原数据未修改');
    }
    return value;
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}

class _ValidatedBackup {
  const _ValidatedBackup({
    required this.students,
    required this.classes,
    required this.courses,
    required this.exams,
    required this.scores,
  });

  final List<Map<String, Object?>> students;
  final List<Map<String, Object?>> classes;
  final List<Map<String, Object?>> courses;
  final List<Map<String, Object?>> exams;
  final List<Map<String, Object?>> scores;
}
