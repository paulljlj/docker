# 游戏玩家留存率分析系统

分析游戏玩家的留存率，包括次日留存、7日留存、30日留存，以及玩家活跃度分析，帮助运营团队优化用户体验和提升留存率。

---

## 任务背景

你是一家手机游戏公司的数据分析师。公司推出了一款新的休闲游戏，已经运营了 3 个月。运营团队需要你分析玩家的留存情况，以便：

- 评估游戏的用户粘性
- 识别流失高峰期
- 分析不同玩家群体的留存差异
- 为运营活动提供数据支持

游戏目前有 1000+ 注册玩家，每天活跃用户约 200-300 人。

---

## 数据库结构

### 表 1: players (玩家表)

| 字段名 | 类型 | 说明 | 约束 |
|--------|------|------|------|
| player_id | SERIAL | 玩家 ID | PRIMARY KEY |
| username | VARCHAR(50) | 用户名 | UNIQUE NOT NULL |
| email | VARCHAR(100) | 邮箱 | UNIQUE NOT NULL |
| registration_date | DATE | 注册日期 | NOT NULL |
| player_level | INTEGER | 玩家等级 | DEFAULT 1 |
| total_playtime_minutes | INTEGER | 总游戏时长（分钟） | DEFAULT 0 |
| last_login_date | DATE | 最后登录日期 | NULL |

### 表 2: login_sessions (登录会话表)

| 字段名 | 类型 | 说明 | 约束 |
|--------|------|------|------|
| session_id | SERIAL | 会话 ID | PRIMARY KEY |
| player_id | INTEGER | 玩家 ID | REFERENCES players(player_id) |
| login_date | DATE | 登录日期 | NOT NULL |
| session_duration_minutes | INTEGER | 会话时长（分钟） | CHECK (session_duration_minutes >= 0) |
| device_type | VARCHAR(20) | 设备类型 | NOT NULL |

### 表 3: player_achievements (玩家成就表)

| 字段名 | 类型 | 说明 | 约束 |
|--------|------|------|------|
| achievement_id | SERIAL | 成就 ID | PRIMARY KEY |
| player_id | INTEGER | 玩家 ID | REFERENCES players(player_id) |
| achievement_name | VARCHAR(100) | 成就名称 | NOT NULL |
| unlocked_date | DATE | 解锁日期 | NOT NULL |

---

## 任务要求

### 要求 1：计算次日留存率

编写 SQL 查询，计算每个注册日期的次日留存率。

**次日留存率定义**：在某日注册的玩家中，在次日（注册日期 + 1 天）有登录记录的玩家比例。

**输出字段**：
- `registration_date` - 注册日期
- `registered_players` - 该日注册玩家数
- `retained_players_day1` - 次日留存玩家数
- `retention_rate_day1` - 次日留存率（百分比，保留 2 位小数）

### 要求 2：计算 7 日留存率

编写 SQL 查询，计算每个注册日期的 7 日留存率。

**7 日留存率定义**：在某日注册的玩家中，在第 7 天（注册日期 + 6 天）有登录记录的玩家比例。

**输出字段**：
- `registration_date` - 注册日期
- `registered_players` - 该日注册玩家数
- `retained_players_day7` - 7 日留存玩家数
- `retention_rate_day7` - 7 日留存率（百分比，保留 2 位小数）

### 要求 3：计算 30 日留存率

编写 SQL 查询，计算每个注册日期的 30 日留存率。

**30 日留存率定义**：在某日注册的玩家中，在第 30 天（注册日期 + 29 天）有登录记录的玩家比例。

**输出字段**：
- `registration_date` - 注册日期
- `registered_players` - 该日注册玩家数
- `retained_players_day30` - 30 日留存玩家数
- `retention_rate_day30` - 30 日留存率（百分比，保留 2 位小数）

### 要求 4：玩家活跃度分群

根据玩家最近 30 天的登录天数，将玩家分为以下群体：

- **高活跃**：登录天数 >= 20 天
- **中活跃**：登录天数 10-19 天
- **低活跃**：登录天数 1-9 天
- **流失**：登录天数 = 0 天

**输出字段**：
- `activity_segment` - 活跃度分群
- `player_count` - 玩家数量
- `avg_playtime_minutes` - 平均游戏时长
- `percentage` - 占比（百分比，保留 2 位小数）

### 要求 5：留存率趋势分析

创建一个综合视图，展示最近 30 天每日的留存率趋势。

**输出字段**：
- `registration_date` - 注册日期
- `registered_players` - 注册玩家数
- `retention_rate_day1` - 次日留存率
- `retention_rate_day7` - 7 日留存率
- `retention_rate_day30` - 30 日留存率

---

## 约束条件

1. **时间范围**：分析最近 90 天的数据
2. **留存率精度**：所有留存率保留 2 位小数
3. **数据完整性**：排除注册后从未登录的玩家
4. **日期计算**：使用 DATE 类型进行日期计算
5. **排序规则**：按注册日期降序排列

---

## 期望输出格式

### 输出 1：次日留存率

```json
{
  "day1_retention": [
    {
      "registration_date": "2025-01-20",
      "registered_players": 45,
      "retained_players_day1": 32,
      "retention_rate_day1": 71.11
    },
    {
      "registration_date": "2025-01-19",
      "registered_players": 38,
      "retained_players_day1": 25,
      "retention_rate_day1": 65.79
    }
  ]
}
```

### 输出 2：玩家活跃度分群

```json
{
  "activity_segments": [
    {
      "activity_segment": "高活跃",
      "player_count": 150,
      "avg_playtime_minutes": 1200,
      "percentage": 15.00
    },
    {
      "activity_segment": "中活跃",
      "player_count": 300,
      "avg_playtime_minutes": 600,
      "percentage": 30.00
    },
    {
      "activity_segment": "低活跃",
      "player_count": 350,
      "avg_playtime_minutes": 200,
      "percentage": 35.00
    },
    {
      "activity_segment": "流失",
      "player_count": 200,
      "avg_playtime_minutes": 50,
      "percentage": 20.00
    }
  ]
}
```

---

## 验证标准

### 功能验证
- ✅ 次日留存率计算准确
- ✅ 7 日留存率计算准确
- ✅ 30 日留存率计算准确
- ✅ 活跃度分群逻辑正确
- ✅ 留存率趋势视图数据完整

### 数据一致性验证
- ✅ 留存玩家数 <= 注册玩家数
- ✅ 留存率在 0-100 之间
- ✅ 所有日期计算正确
- ✅ 分群玩家总数 = 总玩家数

### 性能验证
- ✅ 查询响应时间 < 1 秒
- ✅ 使用适当的索引优化
- ✅ 避免全表扫描

---

## 技术要点

### 核心技术
- **日期函数**：DATE_ADD, DATEDIFF, DATE_TRUNC
- **聚合函数**：COUNT, AVG, SUM
- **窗口函数**：ROW_NUMBER, PARTITION BY
- **条件聚合**：CASE WHEN
- **子查询**：WITH (CTE)
- **JOIN 操作**：LEFT JOIN, INNER JOIN

### SQL 技巧

#### 1. 计算留存率的标准模式

```sql
WITH registered_players AS (
    SELECT 
        registration_date,
        COUNT(*) as total_registered
    FROM players
    WHERE registration_date >= CURRENT_DATE - INTERVAL '90 days'
    GROUP BY registration_date
),
retained_players AS (
    SELECT 
        p.registration_date,
        COUNT(DISTINCT ls.player_id) as retained_count
    FROM players p
    JOIN login_sessions ls ON p.player_id = ls.player_id
    WHERE p.registration_date >= CURRENT_DATE - INTERVAL '90 days'
      AND ls.login_date = p.registration_date + INTERVAL '1 day'
    GROUP BY p.registration_date
)
SELECT 
    rp.registration_date,
    rp.total_registered as registered_players,
    COALESCE(ret.retained_count, 0) as retained_players_day1,
    ROUND(
        COALESCE(ret.retained_count, 0) * 100.0 / rp.total_registered,
        2
    ) as retention_rate_day1
FROM registered_players rp
LEFT JOIN retained_players ret ON rp.registration_date = ret.registration_date
ORDER BY rp.registration_date DESC;
```

#### 2. 活跃度分群

```sql
WITH player_activity AS (
    SELECT 
        p.player_id,
        p.username,
        p.total_playtime_minutes,
        COUNT(DISTINCT ls.login_date) as login_days_last_30
    FROM players p
    LEFT JOIN login_sessions ls ON p.player_id = ls.player_id
        AND ls.login_date >= CURRENT_DATE - INTERVAL '30 days'
    GROUP BY p.player_id, p.username, p.total_playtime_minutes
)
SELECT 
    CASE 
        WHEN login_days_last_30 >= 20 THEN '高活跃'
        WHEN login_days_last_30 >= 10 THEN '中活跃'
        WHEN login_days_last_30 >= 1 THEN '低活跃'
        ELSE '流失'
    END as activity_segment,
    COUNT(*) as player_count,
    ROUND(AVG(total_playtime_minutes), 0) as avg_playtime_minutes,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) as percentage
FROM player_activity
GROUP BY activity_segment
ORDER BY 
    CASE activity_segment
        WHEN '高活跃' THEN 1
        WHEN '中活跃' THEN 2
        WHEN '低活跃' THEN 3
        WHEN '流失' THEN 4
    END;
```
