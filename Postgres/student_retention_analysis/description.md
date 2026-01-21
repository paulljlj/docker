# 在线教育平台学生活跃与课程完成率分析

分析在线教育平台中学员的活跃度与课程完成率，包括次日留存、7 日留存、30 日留存，以及学员活跃分群与课程完成趋势，帮助教学和产品团队优化课程设计与学习路径。

---

## 任务背景

你是一家在线教育平台的数据分析师。平台已经运行数月，现需分析学员在不同注册日期的留存情况与近 30 天的学习活跃度，同时统计课程完成率与热门课程，以便：

- 评估用户粘性与学习路径效果
- 识别流失高峰并提出改进建议
- 检查不同学员群体的完成率差异
- 为运营活动和课程优化提供数据支撑

平台目前有数百名学员，每日活跃学员约 50-200 人。

---

## 数据库结构

### 表 1: students（学员表）

| 字段名 | 类型 | 说明 | 约束 |
|--------|------|------|------|
| student_id | SERIAL | 学员 ID | PRIMARY KEY |
| username | VARCHAR(50) | 用户名 | UNIQUE NOT NULL |
| email | VARCHAR(100) | 邮箱 | UNIQUE NOT NULL |
| registration_date | DATE | 注册日期 | NOT NULL |
| student_level | INTEGER | 学员等级/阶段 | DEFAULT 1 |
| total_study_minutes | INTEGER | 总学习时长（分钟） | DEFAULT 0 |
| last_activity_date | DATE | 最后学习日期 | NULL |

### 表 2: study_sessions（学习会话表）

| 字段名 | 类型 | 说明 | 约束 |
|--------|------|------|------|
| session_id | SERIAL | 会话 ID | PRIMARY KEY |
| student_id | INTEGER | 学员 ID | REFERENCES students(student_id) |
| study_date | DATE | 学习日期 | NOT NULL |
| session_minutes | INTEGER | 会话时长（分钟） | CHECK (session_minutes >= 0) |
| platform | VARCHAR(20) | 平台 | NOT NULL |

### 表 3: course_completions（课程完成表）

| 字段名 | 类型 | 说明 | 约束 |
|--------|------|------|------|
| completion_id | SERIAL | 完成记录 ID | PRIMARY KEY |
| student_id | INTEGER | 学员 ID | REFERENCES students(student_id) |
| course_name | VARCHAR(150) | 课程名称 | NOT NULL |
| completed_date | DATE | 完成日期 | NOT NULL |

---

## 任务要求

（1）计算次日留存率

- 定义：在某日注册的学员中，在次日（注册日期 + 1 天）有学习会话记录的学员比例。
- 输出字段：`registration_date`, `registered_students`, `retained_students_day1`, `retention_rate_day1`

（2）计算 7 日留存率

- 定义：在某日注册的学员中，在第 7 天（注册日期 + 6 天）有学习会话记录的学员比例。
- 输出字段：`registration_date`, `registered_students`, `retained_students_day7`, `retention_rate_day7`

（3）计算 30 日留存率

- 定义：在某日注册的学员中，在第 30 天（注册日期 + 29 天）有学习会话记录的学员比例。
- 输出字段：`registration_date`, `registered_students`, `retained_students_day30`, `retention_rate_day30`

（4）学员活跃度分群（近 30 天登录天数）

- 高活跃：登录天数 >= 20
- 中活跃：登录天数 10-19
- 低活跃：登录天数 1-9
- 流失：登录天数 = 0

输出字段：`activity_segment`, `student_count`, `avg_study_minutes`, `percentage`

（5）课程完成率与热门课程

- 计算每个注册日期 cohort 的课程完成率（近 30 天内完成至少一门课程的学员比例）。
- 输出字段：`registration_date`, `registered_students`, `completed_students_30d`, `completion_rate_30d`

（6）留存率趋势视图

- 创建一个综合视图或查询，展示最近 30 天每日的次日/7日/30日留存率。
- 输出字段：`registration_date`, `registered_students`, `retention_rate_day1`, `retention_rate_day7`, `retention_rate_day30`

---

## 约束条件

1. 时间范围：分析最近 90 天的数据
2. 留存率精度：所有留存率保留 2 位小数
3. 数据完整性：排除注册后从未有过学习会话的学员
4. 日期计算：使用 DATE 类型进行日期计算
5. 排序规则：按 `registration_date` 降序排列

---

## 期望输出示例

请参考 `day1_retention` 和 `activity_segments` 的 JSON 示例（同示例文件风格），字段与精度要求一致。

---

## 验证标准

- 次日/7日/30日留存率计算准确
- 活跃度分群统计正确，且分组总人数等于学员总数
- 完成率在 0-100% 之间
- 所有日期计算正确
- 查询尽量使用索引，避免全表扫描（提醒模型合理使用 WHERE 条件）

---

## 任务设计说明（给评测者）

此任务在示例的基础上换成“在线教育”主题，并增加“课程完成率”作为额外验证点，以考察模型对 JOIN、子查询、窗口函数与 cohort 分析的理解。验证脚本将包含多个查询检查点，真实数据由备份脚本生成，包含合理变动，不会刻意制造错误。
