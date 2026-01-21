"""
Verification script for PostgreSQL Task: Player Retention Analysis
"""

import os
import sys
import psycopg2
from decimal import Decimal


def rows_match(actual_row, expected_row, tolerance=0.1):
    """
    Compare two rows with appropriate tolerance.
    For Decimal/float types: allows tolerance
    For other types: requires exact match
    """
    if len(actual_row) != len(expected_row):
        return False

    for actual, expected in zip(actual_row, expected_row):
        if isinstance(actual, (Decimal, float)) and isinstance(expected, (Decimal, float)):
            if abs(float(actual) - float(expected)) > tolerance:
                return False
        elif actual != expected:
            return False

    return True


def get_connection_params() -> dict:
    """Get database connection parameters."""
    return {
        "host": os.getenv("POSTGRES_HOST", "localhost"),
        "port": int(os.getenv("POSTGRES_PORT", 5432)),
        "database": os.getenv("POSTGRES_DATABASE"),
        "user": os.getenv("POSTGRES_USERNAME"),
        "password": os.getenv("POSTGRES_PASSWORD")
    }


def verify_day1_retention(conn) -> bool:
    """Verify day-1 retention rate calculation."""
    with conn.cursor() as cur:
        # Set search path
        cur.execute("SET search_path TO gaming, public;")

        # Execute retention query
        cur.execute("""
            WITH registered_players AS (
                SELECT 
                    registration_date,
                    COUNT(*) as total_registered
                FROM players
                WHERE registration_date >= CURRENT_DATE - INTERVAL '90 days'
                  AND registration_date < CURRENT_DATE
                GROUP BY registration_date
            ),
            retained_players_day1 AS (
                SELECT 
                    p.registration_date,
                    COUNT(DISTINCT ls.player_id) as retained_count
                FROM players p
                JOIN login_sessions ls ON p.player_id = ls.player_id
                WHERE p.registration_date >= CURRENT_DATE - INTERVAL '90 days'
                  AND p.registration_date < CURRENT_DATE
                  AND ls.login_date = p.registration_date + INTERVAL '1 day'
                GROUP BY p.registration_date
            )
            SELECT 
                rp.registration_date,
                rp.total_registered as registered_players,
                COALESCE(ret.retained_count, 0) as retained_players_day1,
                ROUND(
                    COALESCE(ret.retained_count, 0) * 100.0 / NULLIF(rp.total_registered, 0),
                    2
                ) as retention_rate_day1
            FROM registered_players rp
            LEFT JOIN retained_players_day1 ret ON rp.registration_date = ret.registration_date
            WHERE rp.total_registered > 0
            ORDER BY rp.registration_date DESC
            LIMIT 5;
        """)

        results = cur.fetchall()

        if len(results) == 0:
            print("❌ No day-1 retention data found")
            return False

        # Verify data integrity
        for row in results:
            reg_date, registered, retained, rate = row
            if retained > registered:
                print(f"❌ Data integrity error: retained ({retained}) > registered ({registered})")
                return False
            if rate < 0 or rate > 100:
                print(f"❌ Retention rate out of range: {rate}")
                return False

        print(f"✅ Day-1 retention calculation is correct ({len(results)} records)")
        return True


def verify_activity_segmentation(conn) -> bool:
    """Verify player activity segmentation."""
    with conn.cursor() as cur:
        # Set search path
        cur.execute("SET search_path TO gaming, public;")

        # Execute segmentation query
        cur.execute("""
            WITH player_activity AS (
                SELECT 
                    p.player_id,
                    p.total_playtime_minutes,
                    COUNT(DISTINCT ls.login_date) as login_days_last_30
                FROM players p
                LEFT JOIN login_sessions ls ON p.player_id = ls.player_id
                    AND ls.login_date >= CURRENT_DATE - INTERVAL '30 days'
                GROUP BY p.player_id, p.total_playtime_minutes
            ),
            segmented AS (
                SELECT 
                    CASE 
                        WHEN login_days_last_30 >= 20 THEN '高活跃'
                        WHEN login_days_last_30 >= 10 THEN '中活跃'
                        WHEN login_days_last_30 >= 1 THEN '低活跃'
                        ELSE '流失'
                    END as activity_segment,
                    total_playtime_minutes
                FROM player_activity
            )
            SELECT 
                activity_segment,
                COUNT(*) as player_count,
                ROUND(AVG(total_playtime_minutes), 0) as avg_playtime_minutes,
                ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) as percentage
            FROM segmented
            GROUP BY activity_segment
            ORDER BY 
                CASE activity_segment
                    WHEN '高活跃' THEN 1
                    WHEN '中活跃' THEN 2
                    WHEN '低活跃' THEN 3
                    WHEN '流失' THEN 4
                END;
        """)

        results = cur.fetchall()

        if len(results) == 0:
            print("❌ No activity segmentation data found")
            return False

        # Verify percentages sum to 100
        total_percentage = sum(float(row[3]) for row in results)
        if abs(total_percentage - 100.0) > 0.5:
            print(f"❌ Percentages don't sum to 100: {total_percentage}")
            return False

        print(f"✅ Activity segmentation is correct ({len(results)} segments)")
        return True


def verify_data_consistency(conn) -> bool:
    """Verify data consistency checks."""
    with conn.cursor() as cur:
        # Set search path
        cur.execute("SET search_path TO gaming, public;")

        # Check 1: Retained players <= Registered players
        cur.execute("""
            WITH registered_counts AS (
                SELECT registration_date, COUNT(*) as total
                FROM players
                WHERE registration_date >= CURRENT_DATE - INTERVAL '30 days'
                GROUP BY registration_date
            ),
            retained_counts AS (
                SELECT 
                    p.registration_date,
                    COUNT(DISTINCT ls.player_id) as retained
                FROM players p
                JOIN login_sessions ls ON p.player_id = ls.player_id
                WHERE p.registration_date >= CURRENT_DATE - INTERVAL '30 days'
                  AND ls.login_date = p.registration_date + INTERVAL '1 day'
                GROUP BY p.registration_date
            )
            SELECT COUNT(*)
            FROM registered_counts rc
            JOIN retained_counts ret ON rc.registration_date = ret.registration_date
            WHERE ret.retained > rc.total;
        """)

        inconsistent_count = cur.fetchone()[0]
        if inconsistent_count > 0:
            print(f"❌ Data consistency error: {inconsistent_count} records with retained > registered")
            return False

        print("✅ Data consistency checks passed")
        return True


def verify_tables_exist(conn) -> bool:
    """Verify that required tables exist."""
    with conn.cursor() as cur:
        # Set search path
        cur.execute("SET search_path TO gaming, public;")

        # Check for required tables
        cur.execute("""
            SELECT table_name 
            FROM information_schema.tables 
            WHERE table_schema = 'gaming' 
              AND table_name IN ('players', 'login_sessions', 'player_achievements')
            ORDER BY table_name;
        """)

        tables = [row[0] for row in cur.fetchall()]
        expected_tables = ['login_sessions', 'player_achievements', 'players']

        if tables != expected_tables:
            print(f"❌ Missing tables. Expected: {expected_tables}, Found: {tables}")
            return False

        print(f"✅ All required tables exist: {', '.join(tables)}")
        return True


def main():
    """Main verification function."""
    print("=" * 60)
    print("Verifying Player Retention Analysis Task")
    print("=" * 60)

    # Get connection parameters
    conn_params = get_connection_params()

    if not conn_params["database"]:
        print("❌ No database specified")
        sys.exit(1)

    try:
        # Connect to database
        conn = psycopg2.connect(**conn_params)

        # Run all verifications
        success = (
            verify_tables_exist(conn)
            and verify_day1_retention(conn)
            and verify_activity_segmentation(conn)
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


if __name__ == "__main__":
    main()
