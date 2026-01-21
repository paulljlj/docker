-- ============================================
-- PostgreSQL 数据库构建脚本
-- 任务名称: 在线教育平台学生活跃与课程完成率分析
-- 创建日期: 2026-01-21
-- ============================================

-- 创建 education schema
CREATE SCHEMA IF NOT EXISTS education;
SET search_path TO education, public;

-- 清理旧表
DROP TABLE IF EXISTS course_completions CASCADE;
DROP TABLE IF EXISTS study_sessions CASCADE;
DROP TABLE IF EXISTS students CASCADE;

-- 创建学员表
CREATE TABLE IF NOT EXISTS students (
    student_id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    registration_date DATE NOT NULL,
    student_level INTEGER DEFAULT 1 CHECK (student_level >= 1),
    total_study_minutes INTEGER DEFAULT 0 CHECK (total_study_minutes >= 0),
    last_activity_date DATE
);

-- 创建学习会话表
CREATE TABLE IF NOT EXISTS study_sessions (
    session_id SERIAL PRIMARY KEY,
    student_id INTEGER NOT NULL REFERENCES students(student_id) ON DELETE CASCADE,
    study_date DATE NOT NULL,
    session_minutes INTEGER NOT NULL CHECK (session_minutes >= 0),
    platform VARCHAR(20) NOT NULL CHECK (platform IN ('Web','iOS','Android'))
);

-- 创建课程完成表
CREATE TABLE IF NOT EXISTS course_completions (
    completion_id SERIAL PRIMARY KEY,
    student_id INTEGER NOT NULL REFERENCES students(student_id) ON DELETE CASCADE,
    course_name VARCHAR(150) NOT NULL,
    completed_date DATE NOT NULL
);

-- 索引
CREATE INDEX idx_students_registration_date ON students(registration_date);
CREATE INDEX idx_students_last_activity ON students(last_activity_date);
CREATE INDEX idx_study_sessions_student_date ON study_sessions(student_id, study_date);
CREATE INDEX idx_study_sessions_date ON study_sessions(study_date);
CREATE INDEX idx_course_completions_date ON course_completions(completed_date);

-- 插入测试数据（约 120 名学员，分布在最近 90 天）
INSERT INTO students (username, email, registration_date, student_level, total_study_minutes, last_activity_date)
SELECT
    'student_' || i,
    'student' || i || '@edu.com',
    CURRENT_DATE - (random() * 90)::INTEGER,
    (random() * 6 + 1)::INTEGER,
    (random() * 8000)::INTEGER,
    CASE WHEN random() < 0.8 THEN CURRENT_DATE - (random() * 15)::INTEGER ELSE NULL END
FROM generate_series(1, 120) as s(i);

-- 为每名学生生成若干学习会话（随机分布），确保注册当天有会话
INSERT INTO study_sessions (student_id, study_date, session_minutes, platform)
SELECT
    p.student_id,
    p.registration_date + (random() * (CURRENT_DATE - p.registration_date))::INTEGER,
    (random() * 120 + 5)::INTEGER,
    CASE WHEN random() < 0.5 THEN 'Web' WHEN random() < 0.8 THEN 'Android' ELSE 'iOS' END
FROM students p
CROSS JOIN generate_series(1, (random() * 25 + 1)::INTEGER) as gs;

-- 确保注册当天有至少一条会话
INSERT INTO study_sessions (student_id, study_date, session_minutes, platform)
SELECT student_id, registration_date, (random() * 60 + 10)::INTEGER,
    CASE WHEN random() < 0.5 THEN 'Web' WHEN random() < 0.8 THEN 'Android' ELSE 'iOS' END
FROM students
WHERE registration_date < CURRENT_DATE
ON CONFLICT DO NOTHING;

-- 模拟次日留存（约 60%-75%）
INSERT INTO study_sessions (student_id, study_date, session_minutes, platform)
SELECT student_id, registration_date + INTERVAL '1 day', (random() * 90 + 10)::INTEGER,
    CASE WHEN random() < 0.5 THEN 'Web' WHEN random() < 0.8 THEN 'Android' ELSE 'iOS' END
FROM students
WHERE registration_date < CURRENT_DATE - INTERVAL '1 day' AND random() < 0.7
ON CONFLICT DO NOTHING;

-- 模拟第 7 天留存（约 40%-55%）
INSERT INTO study_sessions (student_id, study_date, session_minutes, platform)
SELECT student_id, registration_date + INTERVAL '6 days', (random() * 80 + 10)::INTEGER,
    CASE WHEN random() < 0.5 THEN 'Web' WHEN random() < 0.8 THEN 'Android' ELSE 'iOS' END
FROM students
WHERE registration_date < CURRENT_DATE - INTERVAL '6 days' AND random() < 0.5
ON CONFLICT DO NOTHING;

-- 模拟第 30 天留存（约 20%-35%）
INSERT INTO study_sessions (student_id, study_date, session_minutes, platform)
SELECT student_id, registration_date + INTERVAL '29 days', (random() * 70 + 10)::INTEGER,
    CASE WHEN random() < 0.5 THEN 'Web' WHEN random() < 0.8 THEN 'Android' ELSE 'iOS' END
FROM students
WHERE registration_date < CURRENT_DATE - INTERVAL '29 days' AND random() < 0.3
ON CONFLICT DO NOTHING;

-- 插入课程完成记录（部分学员会在注册后 0-40 天内完成课程）
INSERT INTO course_completions (student_id, course_name, completed_date)
SELECT p.student_id,
    CASE (random() * 6)::INTEGER
        WHEN 0 THEN 'Python 入门'
        WHEN 1 THEN '数据分析基础'
        WHEN 2 THEN 'SQL 实战'
        WHEN 3 THEN '机器学习入门'
        WHEN 4 THEN '产品思维'
        ELSE '算法入门'
    END,
    p.registration_date + (random() * 40)::INTEGER
FROM students p
CROSS JOIN generate_series(1, (random() * 3 + 1)::INTEGER) as g
WHERE p.registration_date < CURRENT_DATE - INTERVAL '7 days';

-- 更新最后活动日期与总学习时长
UPDATE students s SET last_activity_date = (
    SELECT MAX(study_date) FROM study_sessions ss WHERE ss.student_id = s.student_id
);

UPDATE students s SET total_study_minutes = (
    SELECT COALESCE(SUM(session_minutes),0) FROM study_sessions ss WHERE ss.student_id = s.student_id
);

-- 验证性查询（可在部署后运行查看数据分布）
SELECT 'students' as table_name, COUNT(*) as row_count FROM students
UNION ALL
SELECT 'study_sessions', COUNT(*) FROM study_sessions
UNION ALL
SELECT 'course_completions', COUNT(*) FROM course_completions;

-- 完成
SELECT '✅ 教育类数据库构造完成' as status;
