-- ============================================
-- PostgreSQL 任务数据库构造脚本
-- 任务名称: 游戏玩家留存率分析系统
-- 作者: SolitaryJune
-- 创建日期: 2025-01-21
-- 难度: L3
-- ============================================

-- ============================================
-- 设置 schema
-- ============================================

-- 创建 gaming schema（如果不存在）
CREATE SCHEMA IF NOT EXISTS gaming;

-- 设置搜索路径
SET search_path TO gaming, public;

-- 清理旧数据（如果存在）
DROP TABLE IF EXISTS player_achievements CASCADE;
DROP TABLE IF EXISTS login_sessions CASCADE;
DROP TABLE IF EXISTS players CASCADE;

-- ============================================
-- 授予权限（如果需要）
-- ============================================

-- 尝试授予 public schema 的使用权限
DO $$
BEGIN
    EXECUTE 'GRANT USAGE, CREATE ON SCHEMA public TO ' || current_user;
EXCEPTION WHEN OTHERS THEN
    -- 忽略权限错误
    NULL;
END $$;

-- ============================================
-- 创建表结构
-- ============================================

-- 玩家表
CREATE TABLE IF NOT EXISTS players (
    player_id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    registration_date DATE NOT NULL,
    player_level INTEGER DEFAULT 1 CHECK (player_level >= 1),
    total_playtime_minutes INTEGER DEFAULT 0 CHECK (total_playtime_minutes >= 0),
    last_login_date DATE
);

-- 登录会话表
CREATE TABLE IF NOT EXISTS login_sessions (
    session_id SERIAL PRIMARY KEY,
    player_id INTEGER NOT NULL REFERENCES players(player_id) ON DELETE CASCADE,
    login_date DATE NOT NULL,
    session_duration_minutes INTEGER NOT NULL CHECK (session_duration_minutes >= 0),
    device_type VARCHAR(20) NOT NULL CHECK (device_type IN ('iOS', 'Android', 'Web'))
);

-- 玩家成就表
CREATE TABLE IF NOT EXISTS player_achievements (
    achievement_id SERIAL PRIMARY KEY,
    player_id INTEGER NOT NULL REFERENCES players(player_id) ON DELETE CASCADE,
    achievement_name VARCHAR(100) NOT NULL,
    unlocked_date DATE NOT NULL
);

-- ============================================
-- 创建索引
-- ============================================

-- 玩家表索引
CREATE INDEX idx_players_registration_date ON players(registration_date);
CREATE INDEX idx_players_last_login_date ON players(last_login_date);

-- 登录会话表索引
CREATE INDEX idx_login_sessions_player_id ON login_sessions(player_id);
CREATE INDEX idx_login_sessions_login_date ON login_sessions(login_date);
CREATE INDEX idx_login_sessions_player_date ON login_sessions(player_id, login_date);

-- 成就表索引
CREATE INDEX idx_achievements_player_id ON player_achievements(player_id);
CREATE INDEX idx_achievements_unlocked_date ON player_achievements(unlocked_date);

-- ============================================
-- 插入测试数据
-- ============================================

-- 插入玩家数据（100 个玩家，注册时间分布在最近 90 天）
INSERT INTO players (username, email, registration_date, player_level, total_playtime_minutes, last_login_date)
SELECT 
    'player_' || i,
    'player' || i || '@game.com',
    CURRENT_DATE - (random() * 90)::INTEGER,
    (random() * 30 + 1)::INTEGER,
    (random() * 5000)::INTEGER,
    CASE 
        WHEN random() < 0.7 THEN CURRENT_DATE - (random() * 7)::INTEGER
        ELSE NULL
    END
FROM generate_series(1, 100) as i;

-- 插入登录会话数据
-- 为每个玩家生成多个登录会话
INSERT INTO login_sessions (player_id, login_date, session_duration_minutes, device_type)
SELECT 
    p.player_id,
    p.registration_date + (random() * (CURRENT_DATE - p.registration_date))::INTEGER,
    (random() * 180 + 10)::INTEGER,
    CASE 
        WHEN random() < 0.5 THEN 'iOS'
        WHEN random() < 0.8 THEN 'Android'
        ELSE 'Web'
    END
FROM players p
CROSS JOIN generate_series(1, (random() * 30 + 1)::INTEGER) as session_num
WHERE p.registration_date < CURRENT_DATE;

-- 确保每个玩家在注册当天有登录记录
INSERT INTO login_sessions (player_id, login_date, session_duration_minutes, device_type)
SELECT 
    player_id,
    registration_date,
    (random() * 120 + 30)::INTEGER,
    CASE 
        WHEN random() < 0.5 THEN 'iOS'
        WHEN random() < 0.8 THEN 'Android'
        ELSE 'Web'
    END
FROM players
WHERE registration_date < CURRENT_DATE
ON CONFLICT DO NOTHING;

-- 为部分玩家添加次日登录记录（模拟次日留存）
INSERT INTO login_sessions (player_id, login_date, session_duration_minutes, device_type)
SELECT 
    player_id,
    registration_date + INTERVAL '1 day',
    (random() * 120 + 20)::INTEGER,
    CASE 
        WHEN random() < 0.5 THEN 'iOS'
        WHEN random() < 0.8 THEN 'Android'
        ELSE 'Web'
    END
FROM players
WHERE registration_date < CURRENT_DATE - INTERVAL '1 day'
  AND random() < 0.65  -- 65% 次日留存率
ON CONFLICT DO NOTHING;

-- 为部分玩家添加第 7 天登录记录（模拟 7 日留存）
INSERT INTO login_sessions (player_id, login_date, session_duration_minutes, device_type)
SELECT 
    player_id,
    registration_date + INTERVAL '6 days',
    (random() * 100 + 15)::INTEGER,
    CASE 
        WHEN random() < 0.5 THEN 'iOS'
        WHEN random() < 0.8 THEN 'Android'
        ELSE 'Web'
    END
FROM players
WHERE registration_date < CURRENT_DATE - INTERVAL '6 days'
  AND random() < 0.45  -- 45% 7日留存率
ON CONFLICT DO NOTHING;

-- 为部分玩家添加第 30 天登录记录（模拟 30 日留存）
INSERT INTO login_sessions (player_id, login_date, session_duration_minutes, device_type)
SELECT 
    player_id,
    registration_date + INTERVAL '29 days',
    (random() * 90 + 10)::INTEGER,
    CASE 
        WHEN random() < 0.5 THEN 'iOS'
        WHEN random() < 0.8 THEN 'Android'
        ELSE 'Web'
    END
FROM players
WHERE registration_date < CURRENT_DATE - INTERVAL '29 days'
  AND random() < 0.25  -- 25% 30日留存率
ON CONFLICT DO NOTHING;

-- 插入成就数据
INSERT INTO player_achievements (player_id, achievement_name, unlocked_date)
SELECT 
    p.player_id,
    CASE (random() * 5)::INTEGER
        WHEN 0 THEN '新手上路'
        WHEN 1 THEN '连续登录7天'
        WHEN 2 THEN '达到10级'
        WHEN 3 THEN '完成首次充值'
        ELSE '邀请好友'
    END,
    p.registration_date + (random() * 30)::INTEGER
FROM players p
CROSS JOIN generate_series(1, (random() * 5 + 1)::INTEGER) as achievement_num
WHERE p.registration_date < CURRENT_DATE - INTERVAL '7 days';

-- 更新玩家的最后登录日期
UPDATE players p
SET last_login_date = (
    SELECT MAX(login_date)
    FROM login_sessions ls
    WHERE ls.player_id = p.player_id
);

-- 更新玩家的总游戏时长
UPDATE players p
SET total_playtime_minutes = (
    SELECT COALESCE(SUM(session_duration_minutes), 0)
    FROM login_sessions ls
    WHERE ls.player_id = p.player_id
);

-- ============================================
-- 验证数据插入
-- ============================================

SELECT 'players' as table_name, COUNT(*) as row_count FROM players
UNION ALL
SELECT 'login_sessions', COUNT(*) FROM login_sessions
UNION ALL
SELECT 'player_achievements', COUNT(*) FROM player_achievements;

-- 显示数据分布统计
SELECT 
    '玩家注册日期范围' as metric,
    MIN(registration_date)::TEXT || ' 至 ' || MAX(registration_date)::TEXT as value
FROM players
UNION ALL
SELECT 
    '登录会话日期范围',
    MIN(login_date)::TEXT || ' 至 ' || MAX(login_date)::TEXT
FROM login_sessions
UNION ALL
SELECT 
    '平均每玩家登录次数',
    ROUND(AVG(session_count), 2)::TEXT
FROM (
    SELECT player_id, COUNT(*) as session_count
    FROM login_sessions
    GROUP BY player_id
) subquery;

-- ============================================
-- 数据库构造完成
-- ============================================

SELECT '✅ 数据库构造完成！' as status;
SELECT '📊 玩家数量: ' || COUNT(*) as info FROM players;
SELECT '📊 登录会话数量: ' || COUNT(*) as info FROM login_sessions;
SELECT '📊 成就记录数量: ' || COUNT(*) as info FROM player_achievements;
