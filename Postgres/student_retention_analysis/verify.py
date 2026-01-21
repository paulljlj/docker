"""
Verification script for PostgreSQL Task: Student Retention & Course Completion Analysis
"""

import os
import sys
import psycopg2
from decimal import Decimal


def get_connection_params() -> dict:
    return {
        "host": os.getenv("POSTGRES_HOST", "localhost"),
        "port": int(os.getenv("POSTGRES_PORT", 5432)),
        "database": os.getenv("POSTGRES_DATABASE"),
        "user": os.getenv("POSTGRES_USERNAME"),
        "password": os.getenv("POSTGRES_PASSWORD")
    }


def verify_tables_exist(conn) -> bool:
    with conn.cursor() as cur:
        cur.execute("SET search_path TO education, public;")
        cur.execute("""
            SELECT table_name FROM information_schema.tables
            WHERE table_schema = 'education' AND table_name IN ('students','study_sessions','course_completions')
            ORDER BY table_name;
        """)
        tables = [r[0] for r in cur.fetchall()]
        expected = ['course_completions','study_sessions','students']
        if tables != expected:
            print(f"❌ Missing or unexpected tables. Expected: {expected}, Found: {tables}")
            return False
        print("✅ Required tables exist: " + ", ".join(tables))
        return True


def verify_day1_retention(conn) -> bool:
    with conn.cursor() as cur:
        cur.execute("SET search_path TO education, public;")
        cur.execute("""
            WITH registered AS (
                SELECT registration_date, COUNT(*) AS total_registered
                FROM students
                WHERE registration_date >= CURRENT_DATE - INTERVAL '90 days'
                  AND registration_date < CURRENT_DATE
                GROUP BY registration_date
            ),
            retained_day1 AS (
                SELECT p.registration_date, COUNT(DISTINCT ss.student_id) AS retained
                FROM students p
                JOIN study_sessions ss ON p.student_id = ss.student_id
                WHERE p.registration_date >= CURRENT_DATE - INTERVAL '90 days'
                  AND p.registration_date < CURRENT_DATE
                  AND ss.study_date = p.registration_date + INTERVAL '1 day'
                GROUP BY p.registration_date
            )
            SELECT r.registration_date, r.total_registered, COALESCE(rd.retained,0) AS retained, 
                   ROUND(COALESCE(rd.retained,0) * 100.0 / NULLIF(r.total_registered,0), 2) AS retention_rate
            FROM registered r
            LEFT JOIN retained_day1 rd ON r.registration_date = rd.registration_date
            WHERE r.total_registered > 0
            ORDER BY r.registration_date DESC
            LIMIT 5;
        """)
        rows = cur.fetchall()
        if not rows:
            print("❌ No day-1 retention rows returned")
            return False
        for reg_date, total, retained, rate in rows:
            if retained > total:
                print(f"❌ retained > total on {reg_date}: {retained} > {total}")
                return False
            if rate < 0 or rate > 100:
                print(f"❌ retention rate out of bounds on {reg_date}: {rate}")
                return False
        print(f"✅ Day-1 retention OK ({len(rows)} rows sampled)")
        return True


def verify_activity_segmentation(conn) -> bool:
    with conn.cursor() as cur:
        cur.execute("SET search_path TO education, public;")
        cur.execute("""
            WITH activity AS (
                SELECT p.student_id, p.total_study_minutes, COUNT(DISTINCT ss.study_date) AS login_days_last_30
                FROM students p
                LEFT JOIN study_sessions ss ON p.student_id = ss.student_id AND ss.study_date >= CURRENT_DATE - INTERVAL '30 days'
                GROUP BY p.student_id, p.total_study_minutes
            ), segmented AS (
                SELECT CASE
                    WHEN login_days_last_30 >= 20 THEN '高活跃'
                    WHEN login_days_last_30 >= 10 THEN '中活跃'
                    WHEN login_days_last_30 >= 1 THEN '低活跃'
                    ELSE '流失' END AS activity_segment,
                    total_study_minutes
                FROM activity
            )
            SELECT activity_segment, COUNT(*) AS student_count, ROUND(AVG(total_study_minutes),0) AS avg_study_minutes,
                   ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS percentage
            FROM segmented
            GROUP BY activity_segment
            ORDER BY CASE activity_segment WHEN '高活跃' THEN 1 WHEN '中活跃' THEN 2 WHEN '低活跃' THEN 3 ELSE 4 END;
        """)
        rows = cur.fetchall()
        if not rows:
            print("❌ No activity segmentation rows")
            return False
        total_pct = sum(float(r[3]) for r in rows)
        if abs(total_pct - 100.0) > 1.0:
            print(f"❌ Percentages do not sum to ~100: {total_pct}")
            return False
        print("✅ Activity segmentation OK")
        return True


def verify_completion_rate(conn) -> bool:
    with conn.cursor() as cur:
        cur.execute("SET search_path TO education, public;")
        cur.execute("""
            WITH cohorts AS (
                SELECT registration_date, COUNT(*) AS registered
                FROM students
                WHERE registration_date >= CURRENT_DATE - INTERVAL '90 days' AND registration_date < CURRENT_DATE
                GROUP BY registration_date
            ), completions AS (
                SELECT p.registration_date, COUNT(DISTINCT cc.student_id) AS completed_30d
                FROM students p
                LEFT JOIN course_completions cc ON p.student_id = cc.student_id
                    AND cc.completed_date BETWEEN p.registration_date AND p.registration_date + INTERVAL '29 days'
                WHERE p.registration_date >= CURRENT_DATE - INTERVAL '90 days' AND p.registration_date < CURRENT_DATE
                GROUP BY p.registration_date
            )
            SELECT c.registration_date, c.registered, COALESCE(cm.completed_30d,0) AS completed_30d,
                   ROUND(COALESCE(cm.completed_30d,0) * 100.0 / NULLIF(c.registered,0), 2) AS completion_rate_30d
            FROM cohorts c
            LEFT JOIN completions cm ON c.registration_date = cm.registration_date
            ORDER BY c.registration_date DESC
            LIMIT 5;
        """)
        rows = cur.fetchall()
        if not rows:
            print("❌ No completion rate rows")
            return False
        for reg_date, registered, completed, rate in rows:
            if completed > registered:
                print(f"❌ Completed > registered on {reg_date}: {completed} > {registered}")
                return False
            if rate < 0 or rate > 100:
                print(f"❌ Completion rate out of bounds on {reg_date}: {rate}")
                return False
        print("✅ Completion rate checks OK")
        return True


def verify_data_consistency(conn) -> bool:
    with conn.cursor() as cur:
        cur.execute("SET search_path TO education, public;")
        cur.execute("""
            WITH reg AS (
                SELECT registration_date, COUNT(*) AS tot
                FROM students
                WHERE registration_date >= CURRENT_DATE - INTERVAL '30 days' AND registration_date < CURRENT_DATE
                GROUP BY registration_date
            ), ret AS (
                SELECT p.registration_date, COUNT(DISTINCT ss.student_id) AS retained
                FROM students p
                JOIN study_sessions ss ON p.student_id = ss.student_id
                WHERE p.registration_date >= CURRENT_DATE - INTERVAL '30 days' AND ss.study_date = p.registration_date + INTERVAL '1 day'
                GROUP BY p.registration_date
            )
            SELECT COUNT(*) FROM reg r JOIN ret t ON r.registration_date = t.registration_date WHERE t.retained > r.tot;
        """)
        cnt = cur.fetchone()[0]
        if cnt > 0:
            print(f"❌ Data inconsistency: {cnt} cohorts where retained > registered")
            return False
        print("✅ Data consistency checks passed")
        return True


def main():
    print("="*60)
    print("Verifying Student Retention & Completion Task")
    print("="*60)

    params = get_connection_params()
    if not params['database']:
        print("❌ No POSTGRES_DATABASE provided")
        sys.exit(1)

    try:
        conn = psycopg2.connect(**params)
        success = (
            verify_tables_exist(conn)
            and verify_day1_retention(conn)
            and verify_activity_segmentation(conn)
            and verify_completion_rate(conn)
            and verify_data_consistency(conn)
        )
        conn.close()
        if success:
            print("\n🎉 Task verification: PASS")
            sys.exit(0)
        else:
            print("\n❌ Task verification: FAIL")
            sys.exit(1)

    except psycopg2.Error as e:
        print(f"❌ Database error: {e}")
        sys.exit(1)
    except Exception as e:
        print(f"❌ Verification error: {e}")
        import traceback
        traceback.print_exc()
        sys.exit(1)

if __name__ == '__main__':
    main()
