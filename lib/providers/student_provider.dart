import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/app_info.dart';
import '../data/database_service.dart';
import '../models/analysis.dart';
import '../models/entities.dart';
import '../services/analytics_service.dart';
import '../services/csv_import_service.dart';
import '../services/export_service.dart';
import '../services/settings_store.dart';

/// 业务异常：直接携带面向用户的中文提示。
class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 学生列表筛选条件。
enum StudentFilter { all, excellent, pass, fail, risk }

extension StudentFilterLabel on StudentFilter {
  String get label {
    switch (this) {
      case StudentFilter.all:
        return '全部';
      case StudentFilter.excellent:
        return '优秀';
      case StudentFilter.pass:
        return '及格';
      case StudentFilter.fail:
        return '不及格';
      case StudentFilter.risk:
        return '需关注';
    }
  }
}

/// 学生列表排序方式。
enum SortMode { rankAsc, averageDesc, averageAsc, nameAsc, studentNoAsc }

extension SortModeLabel on SortMode {
  String get label {
    switch (this) {
      case SortMode.rankAsc:
        return '按排名';
      case SortMode.averageDesc:
        return '平均分从高到低';
      case SortMode.averageAsc:
        return '平均分从低到高';
      case SortMode.nameAsc:
        return '按姓名';
      case SortMode.studentNoAsc:
        return '按学号';
    }
  }
}

/// 全局业务状态：负责加载数据、计算分析结果、维护筛选条件并对外暴露业务方法。
///
/// 界面层只读取本 Provider 的状态、调用其方法，不直接访问数据库，
/// 从而保证“数据库写入成功 → 更新内存 → notifyListeners”的单向数据流。
class StudentProvider extends ChangeNotifier {
  StudentProvider({DatabaseService? database})
    : _database = database ?? DatabaseService.instance;

  static const String _passingLineKey = 'passing_line';
  static const String _selectedClassKey = 'selected_class';

  final DatabaseService _database;

  List<Student> _students = const [];
  List<SchoolClass> _classes = const [];
  String _selectedClassName = AppInfo.className;
  List<Course> _courses = const [];
  List<Exam> _exams = const [];
  Map<int, Map<int, Map<int, double>>> _scores = const {};
  List<StudentAnalysis> _analyses = const [];
  ClassStats _stats = ClassStats.empty();
  Map<String, ClassStats> _classStats = const {};
  List<CourseStat> _courseStats = const [];
  RiskSummary _riskSummary = const RiskSummary(high: 0, middle: 0, low: 0);

  double _passingLine = AppInfo.defaultPassingLine;
  int? _currentExamId;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;
  String _query = '';
  StudentFilter _filter = StudentFilter.all;
  SortMode _sort = SortMode.rankAsc;
  _DeletedRecord? _lastDeleted;

  // 列表/筛选是高频读取的派生数据；按“数据版本 + 查询条件”缓存，
  // 避免每次 build 都重新过滤、排序 48 名学生。
  List<Student>? _selectedStudentsCache;
  List<StudentAnalysis>? _visibleCache;
  Map<StudentFilter, int>? _countCache;

  void _invalidateViewCaches() {
    _visibleCache = null;
    _countCache = null;
  }

  // ---------------------------------------------------------------------------
  // 只读状态
  // ---------------------------------------------------------------------------

  List<Student> get students => _selectedStudentsCache ??= _students
      .where((student) => student.className == _selectedClassName)
      .toList(growable: false);

  /// 全部班级的学生（备份、班级人数统计等场景使用）。
  List<Student> get allStudents => _students;

  List<SchoolClass> get classes => _classes;

  String get selectedClassName => _selectedClassName;

  List<String> get classNames =>
      _classes.map((item) => item.name).toList(growable: false);

  int studentCountOfClass(String className) =>
      _students.where((student) => student.className == className).length;

  int get selectedClassStudentCount => studentCountOfClass(_selectedClassName);

  List<Course> get courses => _courses;
  List<Exam> get exams => _exams;
  List<StudentAnalysis> get analyses => _analyses;
  ClassStats get stats => _stats;

  /// 每个班一份汇总，用于概览的“班级对比”卡；键为班级名。
  Map<String, ClassStats> get classStatsByName => _classStats;
  List<CourseStat> get courseStats => _courseStats;
  RiskSummary get riskSummary => _riskSummary;
  double get passingLine => _passingLine;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  String get query => _query;
  StudentFilter get filter => _filter;
  SortMode get sort => _sort;
  String get dataPath => _database.databasePath;
  bool get hasUndo => _isUndoStillValid;

  /// 撤销目标考试（删除记录时所在的考试），用于提示文案。
  String? get undoExamName {
    final record = _lastDeleted;
    if (record == null) return null;
    for (final exam in _exams) {
      if (exam.id == record.examId) return exam.name;
    }
    return null;
  }

  bool get _isUndoStillValid {
    final record = _lastDeleted;
    if (record == null) return false;
    final examExists = _exams.any((exam) => exam.id == record.examId);
    final studentAbsent = !_students.any(
      (s) => s.studentNo == record.student.studentNo,
    );
    if (!examExists || !studentAbsent) return false;
    final examIds = _exams.map((exam) => exam.id).toSet();
    final courseIds = _courses.map((course) => course.id).toSet();
    return record.scoresByExam.entries.every(
      (byExam) =>
          examIds.contains(byExam.key) &&
          byExam.value.keys.every(courseIds.contains),
    );
  }

  Exam? get currentExam {
    if (_exams.isEmpty) return null;
    return _exams.firstWhere(
      (e) => e.id == _currentExamId,
      orElse: () => _exams.last,
    );
  }

  List<Exam> get sortedExams =>
      [..._exams]..sort((a, b) => a.seq.compareTo(b.seq));

  /// 班级历次考试平均分与对应考试（只到当前考试为止），用于趋势图。
  List<({Exam exam, double average})> get classExamHistory =>
      AnalyticsService.classExamHistory(
        _analyses,
        _exams,
        currentExamId: _currentExamId,
      );

  /// 班级历次考试平均分（兼容只关心数值的调用方）。
  List<double> get classExamAverages => AnalyticsService.classExamAverages(
    _analyses,
    _exams,
    currentExamId: _currentExamId,
  );

  /// 当前筛选 + 搜索 + 排序后的展示集合。
  List<StudentAnalysis> get visibleAnalyses {
    final cached = _visibleCache;
    if (cached != null) return cached;
    final keyword = _query.trim().toLowerCase();
    final result = _analyses.where((item) {
      if (keyword.isNotEmpty) {
        final hit =
            item.student.name.toLowerCase().contains(keyword) ||
            item.student.studentNo.toLowerCase().contains(keyword) ||
            item.student.className.toLowerCase().contains(keyword);
        if (!hit) return false;
      }
      switch (_filter) {
        case StudentFilter.all:
          return true;
        case StudentFilter.excellent:
          return item.grade == 'A';
        case StudentFilter.pass:
          return item.passed;
        case StudentFilter.fail:
          return !item.passed;
        case StudentFilter.risk:
          return item.risk.level >= 1;
      }
    }).toList();

    switch (_sort) {
      case SortMode.rankAsc:
        result.sort((a, b) => a.rank.compareTo(b.rank));
        break;
      case SortMode.averageDesc:
        result.sort((a, b) => b.average.compareTo(a.average));
        break;
      case SortMode.averageAsc:
        result.sort((a, b) => a.average.compareTo(b.average));
        break;
      case SortMode.nameAsc:
        result.sort((a, b) => a.student.name.compareTo(b.student.name));
        break;
      case SortMode.studentNoAsc:
        result.sort(
          (a, b) => a.student.studentNo.compareTo(b.student.studentNo),
        );
        break;
    }
    return _visibleCache = result;
  }

  /// 各筛选条件下的人数，用于标签角标。
  int countOf(StudentFilter filter) {
    final cached = _countCache;
    if (cached != null) return cached[filter] ?? 0;
    final counts = <StudentFilter, int>{
      for (final item in StudentFilter.values)
        item: switch (item) {
          StudentFilter.all => _analyses.length,
          StudentFilter.excellent =>
            _analyses.where((a) => a.grade == 'A').length,
          StudentFilter.pass => _analyses.where((a) => a.passed).length,
          StudentFilter.fail => _analyses.where((a) => !a.passed).length,
          StudentFilter.risk =>
            _analyses.where((a) => a.risk.level >= 1).length,
        },
    };
    _countCache = counts;
    return counts[filter] ?? 0;
  }

  /// 按学号查找学生分析结果。
  StudentAnalysis? byStudentNo(String studentNo) {
    for (final item in _analyses) {
      if (item.student.studentNo == studentNo) return item;
    }
    return null;
  }

  /// 预警学生（按风险分降序）。
  List<StudentAnalysis> get riskyStudents {
    final list = _analyses.where((a) => a.risk.level >= 1).toList()
      ..sort((a, b) => b.risk.score.compareTo(a.risk.score));
    return list;
  }

  /// 进步最快的学生（按趋势斜率降序）。
  List<StudentAnalysis> get fastestRising {
    final list = [..._analyses]
      ..sort((a, b) => b.trend.slope.compareTo(a.trend.slope));
    return list.take(3).toList();
  }

  // ---------------------------------------------------------------------------
  // 生命周期
  // ---------------------------------------------------------------------------

  /// 初始化：读取配置、打开数据库、加载数据并完成首次分析。
  Future<void> initialize() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _passingLine =
          await SettingsStore.get<double>(_passingLineKey) ??
          AppInfo.defaultPassingLine;
      _selectedClassName =
          await SettingsStore.get<String>(_selectedClassKey) ??
          AppInfo.className;
      await _database.init();
      final snapshot = await _database.loadSnapshot();
      _applySnapshot(snapshot);
      _isLoading = false;
    } catch (e) {
      _error = '数据加载失败：$e';
      _isLoading = false;
    }
    notifyListeners();
  }

  /// 手动刷新（重新读取数据库）。
  Future<void> refresh() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final snapshot = await _database.loadSnapshot();
      _applySnapshot(snapshot);
      _isLoading = false;
    } catch (e) {
      _error = '刷新失败：$e';
      _isLoading = false;
    }
    notifyListeners();
  }

  void _applySnapshot(DatabaseSnapshot snapshot) {
    _students = snapshot.students;
    _classes = snapshot.classes;
    _courses = snapshot.courses;
    _exams = snapshot.exams;
    _scores = snapshot.scores;
    _resolveSelectedClass();
    final ids = _exams.map((e) => e.id).toSet();
    if (_currentExamId == null || !ids.contains(_currentExamId)) {
      _currentExamId = _exams.isEmpty ? null : _exams.last.id;
    }
    _recompute();
  }

  /// 当前选中班级失效时，优先回到默认演示班级，否则选第一个班级。
  void _resolveSelectedClass() {
    final names = _classes.map((item) => item.name).toList(growable: false);
    if (names.contains(_selectedClassName)) return;
    if (names.contains(AppInfo.className)) {
      _selectedClassName = AppInfo.className;
    } else if (names.isNotEmpty) {
      _selectedClassName = names.first;
    } else {
      _selectedClassName = AppInfo.className;
    }
  }

  void _recompute() {
    _selectedStudentsCache = null;
    _invalidateViewCaches();
    final scopedStudents = _students
        .where((student) => student.className == _selectedClassName)
        .toList(growable: false);
    _analyses = AnalyticsService.analyze(
      students: scopedStudents,
      courses: _courses,
      exams: _exams,
      scores: _scores,
      passingLine: _passingLine,
      currentExamId: _currentExamId,
    );
    // 一次算好 6 个班的汇总，供概览“班级对比”卡使用；数据量很小。
    final classStats = <String, ClassStats>{};
    for (final item in _classes) {
      final students = _students
          .where((student) => student.className == item.name)
          .toList(growable: false);
      final analyses = AnalyticsService.analyze(
        students: students,
        courses: _courses,
        exams: _exams,
        scores: _scores,
        passingLine: _passingLine,
        currentExamId: _currentExamId,
      );
      classStats[item.name] = AnalyticsService.classStats(
        analyses,
        _passingLine,
      );
    }
    _classStats = classStats;
    _stats = classStats[_selectedClassName] ?? ClassStats.empty();
    _courseStats = AnalyticsService.courseStats(
      _analyses,
      _courses,
      _passingLine,
    );
    _riskSummary = AnalyticsService.riskSummary(_analyses);
  }

  Future<void> _reload() async {
    final snapshot = await _database.loadSnapshot();
    _applySnapshot(snapshot);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // 筛选与设置
  // ---------------------------------------------------------------------------

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    _invalidateViewCaches();
    notifyListeners();
  }

  void setFilter(StudentFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    _invalidateViewCaches();
    notifyListeners();
  }

  void setSort(SortMode sort) {
    if (_sort == sort) return;
    _sort = sort;
    _invalidateViewCaches();
    notifyListeners();
  }

  void selectExam(int examId) {
    if (_currentExamId == examId) return;
    _currentExamId = examId;
    _recompute();
    notifyListeners();
  }

  /// 切换当前班级；所有页面立即只显示该班学生与统计结果。
  Future<void> selectClass(String className) async {
    final name = className.trim();
    if (name == _selectedClassName) return;
    if (!_classes.any((item) => item.name == name)) return;
    _selectedClassName = name;
    _recompute();
    notifyListeners();
    await SettingsStore.set(_selectedClassKey, name);
  }

  /// 新增空班级，创建后自动切换过去，方便直接录入该班学生。
  Future<void> addClass(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw const AppException('班级名称不能为空');
    if (_classes.any((item) => item.name == trimmed)) {
      throw AppException('班级「$trimmed」已存在');
    }
    try {
      await _database.insertClass(trimmed);
      await _reload();
      await selectClass(trimmed);
    } on DuplicateNameException {
      throw AppException('班级「$trimmed」已存在');
    } catch (e) {
      throw AppException('新增班级失败：$e');
    }
  }

  /// 重命名班级，并同步迁移该班全部学生。
  Future<void> renameClass(String oldName, String newName) async {
    final current = oldName.trim();
    final next = newName.trim();
    if (next.isEmpty) throw const AppException('班级名称不能为空');
    if (next == current) return;
    if (_classes.any((item) => item.name == next)) {
      throw AppException('班级「$next」已存在');
    }
    try {
      await _database.renameClass(current, next);
      if (_selectedClassName == current) _selectedClassName = next;
      await _reload();
      await SettingsStore.set(_selectedClassKey, _selectedClassName);
    } on DuplicateNameException {
      throw AppException('班级「$next」已存在');
    } catch (e) {
      throw AppException('重命名班级失败：$e');
    }
  }

  /// 删除空班级；仍有学生时拒绝并提示先转出学生。
  Future<void> deleteClass(String name) async {
    final trimmed = name.trim();
    final count = studentCountOfClass(trimmed);
    if (count > 0) {
      throw AppException('该班还有 $count 名学生，请先转出或删除学生后再删班级');
    }
    try {
      await _database.deleteClass(trimmed);
      if (_selectedClassName == trimmed) {
        _selectedClassName = _classes
            .firstWhere(
              (item) => item.name != trimmed,
              orElse: () => const SchoolClass(name: AppInfo.className),
            )
            .name;
      }
      await _reload();
      await SettingsStore.set(_selectedClassKey, _selectedClassName);
    } on ClassNotEmptyException catch (e) {
      throw AppException('该班还有 ${e.studentCount} 名学生，请先转出学生');
    } catch (e) {
      throw AppException('删除班级失败：$e');
    }
  }

  /// 批量把学生转到目标班级；只改所属班级，保留全部成绩。
  ///
  /// 默认允许勾选源班的一部分学生。若源班被转空且当前正查看源班，
  /// 自动切到目标班，方便直接查看转入结果。
  Future<int> moveStudentsToClass({
    required String sourceClassName,
    required List<int> studentIds,
    required String targetClassName,
  }) async {
    final source = sourceClassName.trim();
    final target = targetClassName.trim();
    if (target.isEmpty) throw const AppException('请选择目标班级');
    if (target == source) throw const AppException('目标班级不能与源班级相同');
    if (!_classes.any((item) => item.name == target)) {
      throw AppException('目标班级「$target」不存在');
    }
    final validIds = _students
        .where(
          (student) =>
              student.className == source &&
              student.id != null &&
              studentIds.contains(student.id),
        )
        .map((student) => student.id!)
        .toSet()
        .toList(growable: false);
    if (validIds.isEmpty) {
      throw const AppException('请至少选择一名要转出的学生');
    }
    try {
      final moved = await _database.moveStudentsToClass(
        studentIds: validIds,
        targetClassName: target,
      );
      await _reload();
      if (_selectedClassName == source && studentCountOfClass(source) == 0) {
        await selectClass(target);
      }
      return moved;
    } catch (e) {
      throw AppException('批量转班失败：$e');
    }
  }

  /// 修改及格线，立即重算等级、及格率与预警结果，并持久化。
  Future<void> setPassingLine(double value) async {
    final line = value.clamp(50.0, 70.0).toDouble();
    if ((line - _passingLine).abs() < 0.01) return;
    _passingLine = line;
    _recompute();
    notifyListeners();
    await SettingsStore.set(_passingLineKey, line);
  }

  // ---------------------------------------------------------------------------
  // 增删改
  // ---------------------------------------------------------------------------

  /// 新增学生及其本次考试的各科成绩。
  Future<void> addStudent({
    required Student student,
    required Map<int, double> scores,
  }) async {
    final exam = currentExam;
    if (exam == null) throw const AppException('缺少考试场次，无法保存成绩');
    final target = student.className.trim().isEmpty
        ? student.copyWith(className: _selectedClassName)
        : student;
    _isSaving = true;
    notifyListeners();
    try {
      if (await _database.studentNoExists(target.studentNo)) {
        throw AppException('学号 ${target.studentNo} 已存在，请检查后重新录入');
      }
      await _database.insertStudent(
        student: target,
        scores: scores,
        examId: exam.id,
      );
      await _reload();
      if (target.className != _selectedClassName) {
        await selectClass(target.className);
      }
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException('保存失败：$e');
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// 修改学生信息与本次考试成绩。
  Future<void> updateStudent({
    required Student student,
    required Map<int, double> scores,
  }) async {
    final exam = currentExam;
    if (exam == null || student.id == null) {
      throw const AppException('记录缺少主键，无法更新');
    }
    final target = student.className.trim().isEmpty
        ? student.copyWith(className: _selectedClassName)
        : student;
    _isSaving = true;
    notifyListeners();
    try {
      if (await _database.studentNoExists(
        target.studentNo,
        excludeId: target.id,
      )) {
        throw AppException('学号 ${target.studentNo} 已被其他学生占用');
      }
      await _database.updateStudent(
        student: target,
        scores: scores,
        examId: exam.id,
      );
      await _reload();
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException('更新失败：$e');
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// 删除学生，并深拷贝其所有考试的成绩供“撤销”完整恢复。
  Future<void> deleteStudent(StudentAnalysis item) async {
    final id = item.student.id;
    final exam = currentExam;
    if (id == null || exam == null) return;
    final allScores = _scores[id] ?? const <int, Map<int, double>>{};
    _lastDeleted = _DeletedRecord(
      student: item.student,
      scoresByExam: <int, Map<int, double>>{
        for (final entry in allScores.entries)
          entry.key: Map<int, double>.from(entry.value),
      },
      examId: exam.id,
    );
    try {
      await _database.deleteStudent(id);
      await _reload();
    } catch (e) {
      _lastDeleted = null;
      throw AppException('删除失败：$e');
    }
  }

  /// 撤销上一次删除：逐场恢复全部历史成绩，不受当前所选考试影响。
  Future<void> undoDelete() async {
    final record = _lastDeleted;
    if (record == null) return;
    if (!_isUndoStillValid) {
      _lastDeleted = null;
      throw const AppException('撤销已失效：原考试或课程已被删除，或该学号已被重新录入');
    }

    try {
      await _database.restoreStudent(
        student: record.student,
        scoresByExam: record.scoresByExam,
      );
      _lastDeleted = null;
      await _reload();
      if (record.student.className != _selectedClassName) {
        await selectClass(record.student.className);
      }
    } catch (e) {
      throw AppException('撤销失败：$e');
    }
  }

  void clearUndo() => _lastDeleted = null;

  // ---------------------------------------------------------------------------
  // 课程与考试管理
  // ---------------------------------------------------------------------------

  /// 当前考试各学生的成绩：studentId -> courseId -> 分数。
  ///
  /// 与 [StudentAnalysis.currentScores] 不同，这里直接来自内存快照，
  /// 因此包含“当前考试暂无成绩”的学生（批量录入需要展示全部学生）。
  Map<int, Map<int, double>> get currentExamScores {
    final examId = _currentExamId;
    if (examId == null) return const {};
    final result = <int, Map<int, double>>{};
    _scores.forEach((studentId, byExam) {
      final row = byExam[examId];
      if (row != null && row.isNotEmpty) {
        result[studentId] = Map<int, double>.from(row);
      }
    });
    return result;
  }

  /// 某门课程的全部成绩条数（用于删除前提示级联影响）。
  int scoreCountOfCourse(int courseId) {
    final ids = students.map((student) => student.id).whereType<int>().toSet();
    var count = 0;
    for (final entry in _scores.entries) {
      if (!ids.contains(entry.key)) continue;
      for (final row in entry.value.values) {
        if (row.containsKey(courseId)) count++;
      }
    }
    return count;
  }

  /// 某门课程的参考人数（有任何一次考试成绩的学生数）。
  int studentCountOfCourse(int courseId) {
    final ids = students.map((student) => student.id).whereType<int>().toSet();
    var count = 0;
    for (final entry in _scores.entries) {
      if (!ids.contains(entry.key)) continue;
      var hit = false;
      for (final row in entry.value.values) {
        if (row.containsKey(courseId)) {
          hit = true;
          break;
        }
      }
      if (hit) count++;
    }
    return count;
  }

  /// 某场考试的全部成绩条数（当前班级，用于列表展示）。
  int scoreCountOfExam(int examId) {
    final ids = students.map((student) => student.id).whereType<int>().toSet();
    var count = 0;
    for (final entry in _scores.entries) {
      if (!ids.contains(entry.key)) continue;
      final row = entry.value[examId];
      if (row != null) count += row.length;
    }
    return count;
  }

  /// 所有班级中某门课程的成绩条数（删除课程前的真实影响范围）。
  int totalScoreCountOfCourse(int courseId) {
    var count = 0;
    for (final byExam in _scores.values) {
      for (final row in byExam.values) {
        if (row.containsKey(courseId)) count++;
      }
    }
    return count;
  }

  /// 所有班级中某场考试的成绩条数（删除考试前的真实影响范围）。
  int totalScoreCountOfExam(int examId) {
    var count = 0;
    for (final byExam in _scores.values) {
      final row = byExam[examId];
      if (row != null) count += row.length;
    }
    return count;
  }

  /// 新增课程并刷新全部分析结果。
  Future<int> addCourse({
    required String name,
    required double credit,
    required int sortOrder,
  }) async {
    try {
      final id = await _database.insertCourse(
        name: name,
        credit: credit,
        sortOrder: sortOrder,
      );
      await _reload();
      return id;
    } on DuplicateNameException {
      throw const AppException('名称已存在');
    } catch (e) {
      throw AppException('新增课程失败：$e');
    }
  }

  /// 修改课程（名称 / 学分 / 排序）。
  Future<void> updateCourse(Course course) async {
    try {
      await _database.updateCourse(
        id: course.id,
        name: course.name,
        credit: course.credit,
        sortOrder: course.sortOrder,
      );
      await _reload();
    } on DuplicateNameException {
      throw const AppException('名称已存在');
    } catch (e) {
      throw AppException('保存课程失败：$e');
    }
  }

  /// 删除课程，返回被级联删除的成绩条数。
  Future<int> deleteCourse(Course course) async {
    try {
      final affected = await _database.deleteCourse(course.id);
      await _reload();
      return affected;
    } catch (e) {
      throw AppException('删除课程失败：$e');
    }
  }

  /// 新增考试场次并刷新分析结果。
  Future<int> addExam({
    required String name,
    required String date,
    required int seq,
  }) async {
    try {
      final id = await _database.insertExam(name: name, date: date, seq: seq);
      await _reload();
      return id;
    } on DuplicateNameException {
      throw const AppException('名称已存在');
    } catch (e) {
      throw AppException('新增考试失败：$e');
    }
  }

  /// 修改考试场次（名称 / 日期 / 次序）。
  Future<void> updateExam(Exam exam) async {
    try {
      await _database.updateExam(
        id: exam.id,
        name: exam.name,
        date: exam.date,
        seq: exam.seq,
      );
      await _reload();
    } on DuplicateNameException {
      throw const AppException('名称已存在');
    } catch (e) {
      throw AppException('保存考试失败：$e');
    }
  }

  /// 删除考试场次，返回被级联删除的成绩条数。
  ///
  /// 若删除的是当前选中的考试，[_applySnapshot] 会自动切到剩余场次中
  /// 次序最大的一场；全部删除后 [currentExam] 为空，界面显示空态。
  Future<int> deleteExam(Exam exam) async {
    try {
      final affected = await _database.deleteExam(exam.id);
      if (_currentExamId == exam.id) _currentExamId = null;
      await _reload();
      return affected;
    } catch (e) {
      throw AppException('删除考试失败：$e');
    }
  }

  /// 批量保存成绩网格：空值表示“不录入 / 删除该条”。
  ///
  /// 只提交发生变化的格子（由界面层计算），全部写入在同一个事务中完成，
  /// 返回实际写入的成绩条数。
  Future<int> saveScoreGrid(Map<ScoreCell, double?> cells) async {
    final exam = currentExam;
    if (exam == null) throw const AppException('缺少考试场次，无法保存成绩');
    if (cells.isEmpty) return 0;
    _isSaving = true;
    notifyListeners();
    try {
      final written = await _database.saveScoreGrid(
        examId: exam.id,
        cells: cells,
      );
      await _reload();
      return written;
    } catch (e) {
      throw AppException('保存成绩失败：$e');
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // 数据导入导出与维护
  // ---------------------------------------------------------------------------

  Future<String> exportXlsx() {
    return ExportService.exportXlsx(
      analyses: _analyses,
      courses: _courses,
      exams: _exams,
      currentExam: currentExam,
      className: _selectedClassName,
    );
  }

  Future<String> exportCsv() {
    return ExportService.exportCsv(
      analyses: _analyses,
      courses: _courses,
      exams: _exams,
      currentExam: currentExam,
      className: _selectedClassName,
    );
  }

  /// 从 CSV 文本导入成绩。
  ///
  /// [overwrite] 为 true 时覆盖已存在学号的姓名/年龄/班级与本次考试成绩，
  /// 为 false 时跳过已存在的学号。全部写入在一个事务中完成。
  Future<CsvImportResult> importCsv({
    required String content,
    required bool overwrite,
  }) async {
    final exam = currentExam;
    if (exam == null) throw const AppException('缺少考试场次，无法导入成绩');
    final parsed = CsvImportService.parse(content, _courses);
    if (parsed.rows.isEmpty) {
      final reason = parsed.errors.isEmpty
          ? ''
          : '：${parsed.errors.first.message}';
      throw AppException('没有可导入的有效数据$reason');
    }
    _isSaving = true;
    notifyListeners();
    try {
      final result = await _database.importRows(
        rows: parsed.rows
            .map(
              (row) => (
                studentNo: row.studentNo,
                name: row.name,
                age: row.age,
                className: row.className,
                scores: row.scores,
              ),
            )
            .toList(growable: false),
        examId: exam.id,
        overwrite: overwrite,
      );
      await _reload();
      return CsvImportResult(
        inserted: result.inserted,
        updated: result.updated,
        skipped: result.skipped,
        failed: parsed.errors.length,
      );
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<String> createBackup() async {
    final content = await _database.exportJson();
    return ExportService.saveBackup(content);
  }

  /// 在执行安全备份之前固定恢复来源，避免备份顺序改变“最近备份”的含义。
  Future<String?> latestBackupPath() async =>
      (await ExportService.latestBackup())?.path;

  /// 备份中心：列出导出目录中的 JSON 备份及元数据。
  Future<List<BackupFileInfo>> listBackups() => ExportService.listBackupFiles();

  /// 读取单个备份的元数据，用于恢复前预览（不修改数据库）。
  Future<BackupFileInfo> inspectBackup(String path) =>
      ExportService.inspectBackup(path);

  /// 从最近一次备份恢复，返回备份文件路径；没有备份时返回 null。
  ///
  /// 界面执行危险操作时应先调用 [latestBackupPath]，生成安全备份后再恢复。
  Future<String?> restoreLatestBackup() async {
    final file = await ExportService.latestBackup();
    if (file == null) return null;
    return restoreBackupFromPath(file.path);
  }

  /// 从指定 JSON 备份文件恢复，返回备份文件路径。
  ///
  /// 与 [restoreLatestBackup] 共用同一套事务恢复逻辑；区别只在于文件来源，
  /// 便于 Android 通过系统文件选择器导入其他设备/网盘中的备份。
  Future<String> restoreBackupFromPath(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw const AppException('备份文件不存在或已被移动');
    }
    final content = await file.readAsString();
    await _database.importJson(content);
    await _reload();
    return file.path;
  }

  Future<void> resetDemoData() async {
    await _database.resetDemoData();
    await _reload();
  }

  Future<void> clearAllData() async {
    await _database.clearAll();
    await _reload();
  }

  /// 导出目录（用于界面提示）。
  String get exportDirectory => ExportService.outputDirectory().path;
}

class _DeletedRecord {
  _DeletedRecord({
    required this.student,
    required this.scoresByExam,
    required this.examId,
  });

  final Student student;

  /// examId -> courseId -> 分数，覆盖删除前保存的全部考试场次。
  final Map<int, Map<int, double>> scoresByExam;

  /// 删除时所选考试，仅用于撤销有效性检查与提示文案。
  final int examId;
}
