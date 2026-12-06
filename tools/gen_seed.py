# -*- coding: utf-8 -*-
"""生成 6 个班 × 24 人的演示数据（144 人 / 2160 条成绩）。"""
import random

random.seed(20261204)

CLASSES = [
    ("23人工智能1班", 80.5, 6.5, 0.8),
    ("23人工智能2班", 82.0, 7.0, 0.6),
    ("23软件工程1班", 78.5, 7.0, 0.4),
    ("23软件工程2班", 77.0, 7.5, 0.1),
    ("23大数据1班", 75.0, 8.0, -0.3),
    ("23大数据2班", 72.5, 8.5, -0.6),
]

OLD_AI2 = [
    "陈嘉怡", "林致远", "王雨桐", "张浩然", "李思远", "赵一鸣",
    "周子涵", "吴梓涵", "徐嘉豪", "孙悦", "马晨曦", "郑可欣",
]

SURNAMES = list("王李张刘陈杨黄赵吴周徐孙马朱胡郭何高林罗郑梁谢宋唐许韩冯邓曹彭曾肖田董袁潘于蒋蔡余杜叶程苏魏吕丁任沈姚卢姜崔钟谭陆汪范金石廖贾夏韦付方白邹孟熊秦邱江尹薛闫段雷侯龙史陶黎贺顾毛郝龚邵万钱严")
GIVEN = [
    "思远", "雨桐", "浩然", "子涵", "梓涵", "嘉豪", "晨曦", "可欣",
    "俊杰", "欣怡", "子轩", "雨萱", "宇航", "若曦", "佳琪", "明轩",
    "梦瑶", "天宇", "雅婷", "子豪", "思雨", "高远", "欣妍", "家乐",
    "子墨", "诗涵", "一诺", "浩然", "梓轩", "雨泽", "嘉怡", "俊熙",
    "欣悦", "子辰", "雨欣", "浩宇", "思琪", "梓豪", "佳怡", "明宇",
    "雪婷", "文博", "晨曦", "雨嘉", "子涵", "俊豪", "欣怡", "宇航",
    "梦琪", "天佑", "雅雯", "子杰", "思远", "雨桐", "嘉豪", "欣妍",
    "子墨", "诗琪", "一鸣", "浩然", "梓涵", "雨泽", "嘉怡", "俊杰",
]

used = set(OLD_AI2)
names = []


def unique_name():
    while True:
        name = random.choice(SURNAMES) + random.choice(GIVEN)
        if name not in used:
            used.add(name)
            return name


for class_name, mean, std, trend in CLASSES:
    if class_name == "23人工智能2班":
        cls_names = list(OLD_AI2)
        while len(cls_names) < 24:
            cls_names.append(unique_name())
    else:
        cls_names = [unique_name() for _ in range(24)]
    names.append(cls_names)

# 学号：2023030943 + 班级序号(2位) + 班内序号(2位)
# 人工智能2班沿用旧学号段 03，其余班使用 01/05/06/07/08
class_codes = ["01", "03", "05", "06", "07", "08"]
existing_ai2 = [
    "20230309430301", "20230309430302", "20230309430303", "20230309430304",
    "20230309430305", "20230309430306", "20230309430307", "20230309430308",
    "20230309430309", "20230309430310", "20230309430311", "20230309430312",
]

students = []
scores = []
for ci, (class_name, mean, std, trend) in enumerate(CLASSES):
    for si, name in enumerate(names[ci]):
        if class_name == "23人工智能2班":
            if si < 12:
                no = existing_ai2[si]
            else:
                no = f"202303094302{si + 1:02d}"
        else:
            no = f"2023030943{class_codes[ci]}{si + 1:02d}"
        age = 19 + (si % 3)
        students.append((name, no, age, class_name))

        base = max(45, min(98, random.gauss(mean, std)))
        if si >= 21:
            base -= 7
        if si == 23:
            base -= 5
        base += 5.0
        exams = []
        for e in range(3):
            row = []
            for off in [-3, 2, 1, -1, 1, -1.5, -2.5, -0.5]:
                v = base + off + trend * e + random.gauss(0, 2.2)
                row.append(round(max(35, min(100, v)), 1))
            exams.append(row)
        scores.append(exams)

lines = []
lines.append("// 由 tools/gen_seed.py 生成的演示数据（固定随机种子，结果可复现）。")
lines.append("// 6 个班级 × 24 人 × 5 门课程 × 3 次考试 = 2160 条成绩记录。")
lines.append("")
lines.append("/// 演示班级清单（按此顺序显示；默认选中 AppInfo.className）。")
lines.append("const List<String> kSeedClasses = [")
for c in CLASSES:
    lines.append(f'  "{c[0]}",')
lines.append("];")
lines.append("")
lines.append("/// 课程定义：(课程名, 学分)")
lines.append("const List<({String name, double credit})> kSeedCourses = [")
for name, credit in [("高等数学", 4.0), ("大学英语", 3.0), ("程序设计基础", 4.0), ("数据结构", 3.0), ("人工智能导论", 2.0), ("数据库原理", 3.0), ("操作系统", 3.0), ("计算机网络", 3.0)]:
    lines.append(f'  (name: "{name}", credit: {credit}),')
lines.append("];")
lines.append("")
lines.append("/// 考试定义：(考试名称, 考试日期)")
lines.append("const List<({String name, String date})> kSeedExams = [")
for name, date in [("第一次月考", "2026-09-25"), ("期中考试", "2026-10-30"), ("期末考试", "2026-11-27")]:
    lines.append(f'  (name: "{name}", date: "{date}"),')
lines.append("];")
lines.append("")
lines.append("/// 学生定义：(姓名, 学号, 年龄, 班级)")
lines.append("const List<({String name, String no, int age, String className})>")
lines.append("kSeedStudents = [")
current = None
for name, no, age, cls in students:
    if cls != current:
        current = cls
        lines.append(f"  // {cls}")
    lines.append(f'  (name: "{name}", no: "{no}", age: {age}, className: "{cls}"),')
lines.append("];")
lines.append("")
lines.append("/// 成绩矩阵：第 i 名学生第 j 次考试第 k 门课程的成绩（与 kSeed* 顺序一致）。")
lines.append("const List<List<List<double>>> kSeedScores = [")
for ci, cls in enumerate(CLASSES):
    lines.append(f"  // {cls[0]}")
    for si in range(24):
        idx = ci * 24 + si
        lines.append("  [")
        for row in scores[idx]:
            lines.append("    [" + ", ".join(f"{v:.1f}" for v in row) + "],")
        lines.append("  ],")
lines.append("];")
lines.append("")

path = "lib/data/seed_data.dart"
with open(path, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(lines))
print("students", len(students), "scores", len(scores), "classes", len(CLASSES))
