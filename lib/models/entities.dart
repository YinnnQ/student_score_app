/// 领域实体：学生、课程、考试、成绩记录。
///
/// 实体类均设计为不可变对象（immutable），修改通过 [copyWith] 生成新实例，
/// 避免 Provider 中的状态被意外就地修改，便于状态回滚与单元测试。
library;

/// 学生基本信息，对应数据库 students 表。
class Student {
  const Student({
    this.id,
    required this.studentNo,
    required this.name,
    required this.age,
    required this.className,
    this.createdAt = '',
  });

  final int? id;
  final String studentNo;
  final String name;
  final int age;
  final String className;
  final String createdAt;

  Student copyWith({
    int? id,
    String? studentNo,
    String? name,
    int? age,
    String? className,
    String? createdAt,
  }) {
    return Student(
      id: id ?? this.id,
      studentNo: studentNo ?? this.studentNo,
      name: name ?? this.name,
      age: age ?? this.age,
      className: className ?? this.className,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
    if (id != null) 'id': id,
    'student_no': studentNo,
    'name': name,
    'age': age,
    'class_name': className,
    'created_at': createdAt,
  };

  factory Student.fromMap(Map<String, Object?> map) => Student(
    id: map['id'] as int?,
    studentNo: map['student_no'] as String,
    name: map['name'] as String,
    age: map['age'] as int,
    className: (map['class_name'] as String?) ?? '',
    createdAt: (map['created_at'] as String?) ?? '',
  );

  @override
  String toString() => 'Student($studentNo, $name)';
}

/// 课程，对应数据库 courses 表。credit 为学分，用于学分加权平均分。
class Course {
  const Course({
    required this.id,
    required this.name,
    required this.credit,
    this.sortOrder = 0,
  });

  final int id;
  final String name;
  final double credit;
  final int sortOrder;

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'name': name,
    'credit': credit,
    'sort_order': sortOrder,
  };

  factory Course.fromMap(Map<String, Object?> map) => Course(
    id: map['id'] as int,
    name: map['name'] as String,
    credit: (map['credit'] as num).toDouble(),
    sortOrder: (map['sort_order'] as int?) ?? 0,
  );
}

/// 考试场次，对应数据库 exams 表。seq 用于确定考试先后顺序。
class Exam {
  const Exam({
    required this.id,
    required this.name,
    required this.date,
    required this.seq,
  });

  final int id;
  final String name;
  final String date;
  final int seq;

  Map<String, Object?> toMap() => <String, Object?>{
    'id': id,
    'name': name,
    'exam_date': date,
    'seq': seq,
  };

  factory Exam.fromMap(Map<String, Object?> map) => Exam(
    id: map['id'] as int,
    name: map['name'] as String,
    date: (map['exam_date'] as String?) ?? '',
    seq: (map['seq'] as int?) ?? 0,
  );
}

/// 一条成绩记录，对应数据库 scores 表（学生 × 课程 × 考试 三表关联）。
class ScoreRecord {
  const ScoreRecord({
    this.id,
    required this.studentId,
    required this.courseId,
    required this.examId,
    required this.score,
  });

  final int? id;
  final int studentId;
  final int courseId;
  final int examId;
  final double score;

  Map<String, Object?> toMap() => <String, Object?>{
    if (id != null) 'id': id,
    'student_id': studentId,
    'course_id': courseId,
    'exam_id': examId,
    'score': score,
  };

  factory ScoreRecord.fromMap(Map<String, Object?> map) => ScoreRecord(
    id: map['id'] as int?,
    studentId: map['student_id'] as int,
    courseId: map['course_id'] as int,
    examId: map['exam_id'] as int,
    score: (map['score'] as num).toDouble(),
  );
}

/// 班级注册表，对应数据库 classes 表。
///
/// 学生自身仍以 [Student.className] 作为班级归属（字符串，便于导入导出）；
/// classes 表负责保存“可被选择的班级清单”，因此允许存在暂时没有学生的空班级。
class SchoolClass {
  const SchoolClass({this.id, required this.name, this.sortOrder = 0});

  final int? id;
  final String name;
  final int sortOrder;

  Map<String, Object?> toMap() => <String, Object?>{
    if (id != null) 'id': id,
    'name': name,
    'sort_order': sortOrder,
  };

  factory SchoolClass.fromMap(Map<String, Object?> map) => SchoolClass(
    id: map['id'] as int?,
    name: map['name'] as String,
    sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
  );

  @override
  String toString() => 'SchoolClass($name)';
}
