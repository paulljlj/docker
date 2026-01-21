import os
import sys
import re
import subprocess
from typing import Dict, List, Tuple, Optional
from dataclasses import dataclass, field


# ============================================================================
# CONFIGURATION - Based on Task Description
# ============================================================================

@dataclass
class DatabaseConfig:
    """Database connection configuration"""
    host: str = "localhost"
    port: int = 5432
    database: str = "hospital_db"
    user: str = "postgres"
    password: str = ""
    container_name: str = "postgres"
    use_docker: bool = True


@dataclass
class TableConfig:
    """Table verification configuration"""
    name: str
    min_rows: int
    required_columns: List[str]


@dataclass
class ViewConfig:
    """View verification configuration"""
    name: str
    required_columns: List[str]


@dataclass
class FunctionConfig:
    """Function verification configuration"""
    name: str
    return_type: str
    test_pattern: Optional[str] = None


@dataclass
class TriggerConfig:
    """Trigger verification configuration"""
    name: str
    table: str
    event: str


@dataclass
class ForeignKeyConfig:
    """Foreign key verification configuration"""
    table: str
    column: str
    references_table: str
    references_column: str


@dataclass
class TestAccountConfig:
    """Test account verification configuration"""
    table: str
    identifier_column: str
    identifier_value: str
    additional_checks: Dict[str, str] = field(default_factory=dict)


# ============================================================================
# EXPECTED DATA - Directly from Task Description
# ============================================================================

EXPECTED_EXTENSIONS = ["uuid-ossp", "pg_trgm"]

EXPECTED_TABLES: List[TableConfig] = [
    TableConfig("patients", 2, ["id", "phone", "password_hash", "name", "status", "created_at"]),
    TableConfig("patient_profiles", 0, ["id", "patient_id", "name", "id_card", "phone", "gender", "birth_date"]),
    TableConfig("admins", 1, ["id", "username", "password_hash", "name", "role"]),
    TableConfig("verification_codes", 0, ["id", "phone", "code", "type", "expired_at"]),
    TableConfig("regions", 0, ["id", "name", "level"]),
    TableConfig("hospitals", 2, ["id", "name", "level", "type", "address", "status"]),
    TableConfig("department_categories", 5, ["id", "name", "code"]),
    TableConfig("departments", 5, ["id", "hospital_id", "name", "status"]),
    TableConfig("doctors", 5, ["id", "hospital_id", "department_id", "name", "title", "status"]),
    TableConfig("doctor_titles", 5, ["id", "name", "level"]),
    TableConfig("doctor_tags", 3, ["id", "name"]),
    TableConfig("doctor_tag_relations", 0, ["doctor_id", "tag_id"]),
    TableConfig("schedule_rules", 5, ["id", "doctor_id", "day_of_week", "time_period", "start_time", "end_time"]),
    TableConfig("schedules", 0, ["id", "doctor_id", "schedule_date", "time_period", "status"]),
    TableConfig("schedule_slots", 0, ["id", "schedule_id", "slot_time", "status"]),
    TableConfig("appointments", 0, ["id", "appointment_no", "patient_id", "schedule_id", "status"]),
    TableConfig("check_in_records", 0, ["id", "appointment_id", "patient_id", "check_in_time"]),
    TableConfig("call_records", 0, ["id", "appointment_id", "doctor_id", "call_time"]),
    TableConfig("payment_orders", 0, ["id", "order_no", "patient_id", "total_amount", "status"]),
    TableConfig("refund_records", 0, ["id", "refund_no", "payment_order_id", "refund_amount", "status"]),
    TableConfig("medical_records", 0, ["id", "record_no", "patient_id", "doctor_id", "visit_date"]),
    TableConfig("prescriptions", 0, ["id", "prescription_no", "patient_id", "doctor_id", "items"]),
    TableConfig("reviews", 0, ["id", "appointment_id", "patient_id", "doctor_id", "overall_rating"]),
    TableConfig("review_likes", 0, ["id", "review_id", "patient_id"]),
    TableConfig("message_templates", 3, ["id", "code", "name", "type", "content_template"]),
    TableConfig("messages", 0, ["id", "type", "title", "content"]),
    TableConfig("sms_records", 0, ["id", "phone", "content", "status"]),
    TableConfig("push_records", 0, ["id", "title", "content", "status"]),
    TableConfig("system_configs", 5, ["id", "config_key", "config_value"]),
    TableConfig("dict_types", 3, ["id", "code", "name"]),
    TableConfig("dict_data", 10, ["id", "type_id", "label", "value"]),
    TableConfig("operation_logs", 0, ["id", "module", "action", "created_at"]),
    TableConfig("login_logs", 0, ["id", "user_type", "status", "created_at"]),
    TableConfig("scheduled_jobs", 0, ["id", "name", "cron_expression", "job_class"]),
    TableConfig("favorites", 0, ["id", "patient_id", "target_type", "target_id"]),
    TableConfig("view_histories", 0, ["id", "patient_id", "target_type", "target_id"]),
    TableConfig("hot_searches", 3, ["id", "keyword"]),
    TableConfig("search_histories", 0, ["id", "keyword"]),
    TableConfig("banners", 1, ["id", "title", "image_url", "status"]),
]

EXPECTED_TABLE_COUNT = 39

EXPECTED_VIEWS: List[ViewConfig] = [
    ViewConfig("v_doctor_schedules", ["schedule_id", "doctor_id", "doctor_name", "hospital_name"]),
    ViewConfig("v_appointment_details", ["id", "appointment_no", "patient_name", "doctor_name"]),
    ViewConfig("v_hospital_stats", ["id", "name", "department_count", "doctor_count"]),
    ViewConfig("v_doctor_stats", ["id", "name", "hospital_name", "department_name"]),
    ViewConfig("v_available_schedules", ["id", "doctor_name", "schedule_date"]),
]

EXPECTED_VIEW_COUNT = 5

EXPECTED_FUNCTIONS: List[FunctionConfig] = [
    FunctionConfig("generate_appointment_no", "character varying", r"^APT[0-9]{17}$"),
    FunctionConfig("generate_order_no", "character varying", r"^[A-Z]{3}[0-9]{17}$"),
    FunctionConfig("create_appointment", "record", None),
    FunctionConfig("cancel_appointment", "record", None),
    FunctionConfig("confirm_appointment_payment", "record", None),
    FunctionConfig("generate_schedules", "integer", None),
    FunctionConfig("process_expired_appointments", "record", None),
    FunctionConfig("check_in_appointment", "record", None),
    FunctionConfig("update_updated_at_column", "trigger", None),
    FunctionConfig("update_schedule_remaining", "trigger", None),
    FunctionConfig("update_doctor_rating", "trigger", None),
    FunctionConfig("update_hospital_rating", "trigger", None),
    FunctionConfig("update_review_like_count", "trigger", None),
]

EXPECTED_FUNCTION_COUNT = 13

EXPECTED_TRIGGERS: List[TriggerConfig] = [
    TriggerConfig("trigger_update_schedule_remaining", "appointments", "INSERT OR UPDATE"),
    TriggerConfig("trigger_update_doctor_rating", "reviews", "INSERT OR UPDATE OR DELETE"),
    TriggerConfig("trigger_update_hospital_rating", "reviews", "INSERT OR UPDATE OR DELETE"),
    TriggerConfig("trigger_update_review_like_count", "review_likes", "INSERT OR DELETE"),
]

EXPECTED_MIN_TRIGGER_COUNT = 4

EXPECTED_FOREIGN_KEYS: List[ForeignKeyConfig] = [
    ForeignKeyConfig("patient_profiles", "patient_id", "patients", "id"),
    ForeignKeyConfig("departments", "hospital_id", "hospitals", "id"),
    ForeignKeyConfig("doctors", "hospital_id", "hospitals", "id"),
    ForeignKeyConfig("doctors", "department_id", "departments", "id"),
    ForeignKeyConfig("schedules", "doctor_id", "doctors", "id"),
    ForeignKeyConfig("appointments", "patient_id", "patients", "id"),
    ForeignKeyConfig("appointments", "schedule_id", "schedules", "id"),
    ForeignKeyConfig("reviews", "doctor_id", "doctors", "id"),
]

EXPECTED_MIN_INDEX_COUNT = 60

EXPECTED_TEST_ACCOUNTS: List[TestAccountConfig] = [
    TestAccountConfig("admins", "username", "admin", {"role": "super_admin"}),
    TestAccountConfig("patients", "phone", "13800138000", {"status": "active"}),
    TestAccountConfig("patients", "phone", "13900139000", {"status": "active"}),
]


# ============================================================================
# RESULT CLASSES
# ============================================================================

@dataclass
class VerificationResult:
    """Single verification result"""
    category: str
    item: str
    passed: bool
    message: str
    expected: str = ""
    actual: str = ""


@dataclass
class VerificationReport:
    """Verification report"""
    results: List[VerificationResult] = field(default_factory=list)
    
    @property
    def total_checks(self) -> int:
        return len(self.results)
    
    @property
    def passed_checks(self) -> int:
        return sum(1 for r in self.results if r.passed)
    
    @property
    def failed_checks(self) -> int:
        return sum(1 for r in self.results if not r.passed)
    
    @property
    def pass_rate(self) -> float:
        return (self.passed_checks / self.total_checks * 100) if self.total_checks else 0
    
    @property
    def is_successful(self) -> bool:
        return self.failed_checks == 0
    
    def add(self, category: str, item: str, passed: bool, message: str, 
            expected: str = "", actual: str = ""):
        self.results.append(VerificationResult(category, item, passed, message, expected, actual))


# ============================================================================
# DATABASE EXECUTOR
# ============================================================================

class DatabaseExecutor:
    """Database command executor"""
    
    def __init__(self, config: DatabaseConfig):
        self.config = config
    
    def query(self, sql: str) -> Tuple[bool, str]:
        """Execute SQL query and return result"""
        try:
            if self.config.use_docker:
                cmd = [
                    "docker", "exec", self.config.container_name,
                    "psql", "-U", self.config.user, "-d", self.config.database,
                    "-t", "-A", "-c", sql
                ]
            else:
                cmd = [
                    "psql", "-h", self.config.host, "-p", str(self.config.port),
                    "-U", self.config.user, "-d", self.config.database,
                    "-t", "-A", "-c", sql
                ]
            
            result = subprocess.run(cmd, capture_output=True, text=True, timeout=30)
            
            if result.returncode != 0:
                return False, result.stderr.strip()
            
            return True, result.stdout.strip()
            
        except subprocess.TimeoutExpired:
            return False, "Query timeout"
        except Exception as e:
            return False, str(e)


# ============================================================================
# MAIN VERIFIER
# ============================================================================

class DatabaseVerifier:
    """Database verifier - 100% coverage of task description requirements"""
    
    def __init__(self, config: DatabaseConfig, verbose: bool = True):
        self.config = config
        self.verbose = verbose
        self.db = DatabaseExecutor(config)
        self.report = VerificationReport()
    
    def log(self, msg: str, level: str = "INFO"):
        """Log output"""
        if self.verbose:
            icons = {"INFO": "INFO", "SUCCESS": "PASS", "ERROR": "FAIL", "WARNING": "WARN"}
            print(f"[{icons.get(level, 'INFO')}] {msg}")
    
    def add(self, category: str, item: str, passed: bool, message: str,
            expected: str = "", actual: str = ""):
        """Add verification result"""
        self.report.add(category, item, passed, message, expected, actual)
        level = "SUCCESS" if passed else "ERROR"
        detail = f" (expected: {expected}, actual: {actual})" if expected and actual else ""
        self.log(f"[{category}] {item}: {message}{detail}", level)
    
    # --------------------------------------------------------------------------
    # 1. Connection Verification
    # --------------------------------------------------------------------------
    def verify_connection(self) -> bool:
        """Verify database connection"""
        success, result = self.db.query("SELECT 1")
        self.add("Connection", "Database Connection", success, 
                 "Connected successfully" if success else f"Connection failed: {result}")
        return success
    
    # --------------------------------------------------------------------------
    # 2. Extension Verification (Task: uuid-ossp, pg_trgm)
    # --------------------------------------------------------------------------
    def verify_extensions(self) -> bool:
        """Verify required extensions are installed"""
        all_ok = True
        for ext in EXPECTED_EXTENSIONS:
            success, result = self.db.query(
                f"SELECT COUNT(*) FROM pg_extension WHERE extname = '{ext}'"
            )
            ok = success and result and int(result) > 0
            self.add("Extensions", ext, ok, 
                     "Installed" if ok else "Not installed",
                     "installed", "installed" if ok else "not found")
            all_ok = all_ok and ok
        return all_ok
    
    # --------------------------------------------------------------------------
    # 3. Table Verification (Task: 39 tables with specific columns and min rows)
    # --------------------------------------------------------------------------
    def verify_tables(self) -> bool:
        """Verify all 39 tables exist with required columns and minimum rows"""
        all_ok = True
        
        # Get all existing tables
        success, result = self.db.query(
            "SELECT table_name FROM information_schema.tables "
            "WHERE table_schema='public' AND table_type='BASE TABLE'"
        )
        if not success:
            self.add("Tables", "Get Table List", False, f"Query failed: {result}")
            return False
        
        existing_tables = set(result.split('\n')) if result else set()
        
        # Verify table count
        table_count = len(existing_tables)
        count_ok = table_count >= EXPECTED_TABLE_COUNT
        self.add("Tables", "Total Count", count_ok,
                 f"Found {table_count} tables",
                 f">= {EXPECTED_TABLE_COUNT}", str(table_count))
        all_ok = all_ok and count_ok
        
        # Verify each expected table
        for table in EXPECTED_TABLES:
            # Check table exists
            if table.name not in existing_tables:
                self.add("Tables", f"{table.name}", False, "Table does not exist",
                         "exists", "not found")
                all_ok = False
                continue
            
            # Check required columns
            success, cols_result = self.db.query(
                f"SELECT column_name FROM information_schema.columns "
                f"WHERE table_schema='public' AND table_name='{table.name}'"
            )
            if not success:
                self.add("Tables", f"{table.name} columns", False, f"Query failed: {cols_result}")
                all_ok = False
                continue
            
            existing_cols = set(cols_result.split('\n')) if cols_result else set()
            missing_cols = set(table.required_columns) - existing_cols
            
            if missing_cols:
                self.add("Tables", f"{table.name} columns", False,
                         f"Missing columns: {missing_cols}",
                         str(table.required_columns), str(list(existing_cols)))
                all_ok = False
                continue
            
            # Check minimum row count
            success, count_result = self.db.query(f"SELECT COUNT(*) FROM {table.name}")
            if not success:
                self.add("Tables", f"{table.name} rows", False, f"Query failed: {count_result}")
                all_ok = False
                continue
            
            row_count = int(count_result) if count_result else 0
            rows_ok = row_count >= table.min_rows
            
            self.add("Tables", f"{table.name}", rows_ok,
                     f"Structure OK, {row_count} rows",
                     f">= {table.min_rows} rows", f"{row_count} rows")
            all_ok = all_ok and rows_ok
        
        return all_ok
    
    # --------------------------------------------------------------------------
    # 4. View Verification (Task: 5 views with specific columns)
    # --------------------------------------------------------------------------
    def verify_views(self) -> bool:
        """Verify all 5 views exist with required columns"""
        all_ok = True
        
        # Get all existing views
        success, result = self.db.query(
            "SELECT table_name FROM information_schema.views WHERE table_schema='public'"
        )
        existing_views = set(result.split('\n')) if success and result else set()
        
        # Verify view count
        view_count = len(existing_views)
        count_ok = view_count >= EXPECTED_VIEW_COUNT
        self.add("Views", "Total Count", count_ok,
                 f"Found {view_count} views",
                 f">= {EXPECTED_VIEW_COUNT}", str(view_count))
        all_ok = all_ok and count_ok
        
        # Verify each expected view
        for view in EXPECTED_VIEWS:
            if view.name not in existing_views:
                self.add("Views", view.name, False, "View does not exist",
                         "exists", "not found")
                all_ok = False
                continue
            
            # Check required columns
            success, cols_result = self.db.query(
                f"SELECT column_name FROM information_schema.columns "
                f"WHERE table_schema='public' AND table_name='{view.name}'"
            )
            if success:
                existing_cols = set(cols_result.split('\n')) if cols_result else set()
                missing_cols = set(view.required_columns) - existing_cols
                
                if missing_cols:
                    self.add("Views", f"{view.name} columns", False,
                             f"Missing columns: {missing_cols}",
                             str(view.required_columns), str(list(existing_cols)))
                    all_ok = False
                else:
                    self.add("Views", view.name, True, "View exists with required columns")
            else:
                self.add("Views", view.name, True, "View exists")
        
        return all_ok
    
    # --------------------------------------------------------------------------
    # 5. Function Verification (Task: 13 functions with return types and patterns)
    # --------------------------------------------------------------------------
    def verify_functions(self) -> bool:
        """Verify all 13 functions exist with correct return types"""
        all_ok = True
        
        # Get all existing functions
        success, result = self.db.query(
            "SELECT routine_name FROM information_schema.routines "
            "WHERE routine_schema='public'"
        )
        existing_funcs = set(result.split('\n')) if success and result else set()
        
        # Verify function count
        func_count = len([f for f in EXPECTED_FUNCTIONS if f.name in existing_funcs])
        count_ok = func_count >= EXPECTED_FUNCTION_COUNT
        self.add("Functions", "Total Count", count_ok,
                 f"Found {func_count}/{EXPECTED_FUNCTION_COUNT} expected functions",
                 str(EXPECTED_FUNCTION_COUNT), str(func_count))
        all_ok = all_ok and count_ok
        
        # Verify each expected function
        for func in EXPECTED_FUNCTIONS:
            if func.name not in existing_funcs:
                self.add("Functions", func.name, False, "Function does not exist",
                         "exists", "not found")
                all_ok = False
                continue
            
            # Verify return type
            success, ret_type = self.db.query(
                f"SELECT data_type FROM information_schema.routines "
                f"WHERE routine_schema='public' AND routine_name='{func.name}'"
            )
            
            if success and ret_type:
                type_ok = func.return_type.lower() in ret_type.lower()
                self.add("Functions", f"{func.name}", type_ok,
                         f"Return type: {ret_type}",
                         func.return_type, ret_type)
                all_ok = all_ok and type_ok
            else:
                self.add("Functions", func.name, True, "Function exists")
        
        return all_ok
    
    # --------------------------------------------------------------------------
    # 6. Function Execution Verification (Task: test patterns for specific functions)
    # --------------------------------------------------------------------------
    def verify_function_execution(self) -> bool:
        """Verify functions return expected patterns"""
        all_ok = True
        
        # Test generate_appointment_no - pattern: ^APT[0-9]{17}$
        success, result = self.db.query("SELECT generate_appointment_no()")
        if success and result:
            pattern_ok = bool(re.match(r"^APT[0-9]{17}$", result))
            self.add("Function Execution", "generate_appointment_no", pattern_ok,
                     f"Result: {result}",
                     "^APT[0-9]{17}$", result)
            all_ok = all_ok and pattern_ok
        else:
            self.add("Function Execution", "generate_appointment_no", False,
                     f"Execution failed: {result}")
            all_ok = False
        
        # Test generate_order_no - pattern: ^[A-Z]{3}[0-9]{17}$
        success, result = self.db.query("SELECT generate_order_no('PAY')")
        if success and result:
            pattern_ok = bool(re.match(r"^[A-Z]{3}[0-9]{17}$", result))
            self.add("Function Execution", "generate_order_no", pattern_ok,
                     f"Result: {result}",
                     "^[A-Z]{3}[0-9]{17}$", result)
            all_ok = all_ok and pattern_ok
        else:
            self.add("Function Execution", "generate_order_no", False,
                     f"Execution failed: {result}")
            all_ok = False
        
        return all_ok
    
    # --------------------------------------------------------------------------
    # 7. Index Verification (Task: >= 60 indexes)
    # --------------------------------------------------------------------------
    def verify_indexes(self) -> bool:
        """Verify minimum index count"""
        success, result = self.db.query(
            "SELECT COUNT(*) FROM pg_indexes WHERE schemaname='public'"
        )
        if success:
            count = int(result) if result else 0
            ok = count >= EXPECTED_MIN_INDEX_COUNT
            self.add("Indexes", "Total Count", ok,
                     f"Found {count} indexes",
                     f">= {EXPECTED_MIN_INDEX_COUNT}", str(count))
            return ok
        
        self.add("Indexes", "Total Count", False, f"Query failed: {result}")
        return False
    
    # --------------------------------------------------------------------------
    # 8. Trigger Verification (Task: >= 4 triggers with specific tables/events)
    # --------------------------------------------------------------------------
    def verify_triggers(self) -> bool:
        """Verify triggers exist with correct configurations"""
        all_ok = True
        
        # Get trigger count
        success, result = self.db.query(
            "SELECT COUNT(*) FROM information_schema.triggers WHERE trigger_schema='public'"
        )
        if success:
            count = int(result) if result else 0
            count_ok = count >= EXPECTED_MIN_TRIGGER_COUNT
            self.add("Triggers", "Total Count", count_ok,
                     f"Found {count} triggers",
                     f">= {EXPECTED_MIN_TRIGGER_COUNT}", str(count))
            all_ok = all_ok and count_ok
        
        # Verify each expected trigger
        for trigger in EXPECTED_TRIGGERS:
            success, result = self.db.query(
                f"SELECT COUNT(*) FROM information_schema.triggers "
                f"WHERE trigger_schema='public' AND trigger_name='{trigger.name}'"
            )
            ok = success and result and int(result) > 0
            
            if ok:
                # Verify trigger is on correct table
                success, table_result = self.db.query(
                    f"SELECT event_object_table FROM information_schema.triggers "
                    f"WHERE trigger_name='{trigger.name}'"
                )
                table_ok = success and table_result and trigger.table in table_result
                self.add("Triggers", trigger.name, table_ok,
                         f"On table: {table_result}" if table_ok else f"Wrong table",
                         trigger.table, table_result if table_result else "unknown")
                all_ok = all_ok and table_ok
            else:
                self.add("Triggers", trigger.name, False, "Trigger does not exist",
                         "exists", "not found")
                all_ok = False
        
        return all_ok
    
    # --------------------------------------------------------------------------
    # 9. Foreign Key Verification (Task: 8 specific foreign key relationships)
    # --------------------------------------------------------------------------
    def verify_foreign_keys(self) -> bool:
        """Verify foreign key constraints"""
        all_ok = True
        
        for fk in EXPECTED_FOREIGN_KEYS:
            query = f"""
                SELECT COUNT(*) FROM information_schema.table_constraints tc
                JOIN information_schema.key_column_usage kcu 
                    ON tc.constraint_name = kcu.constraint_name
                JOIN information_schema.constraint_column_usage ccu 
                    ON ccu.constraint_name = tc.constraint_name
                WHERE tc.constraint_type = 'FOREIGN KEY'
                    AND tc.table_name = '{fk.table}'
                    AND kcu.column_name = '{fk.column}'
                    AND ccu.table_name = '{fk.references_table}'
                    AND ccu.column_name = '{fk.references_column}'
            """
            success, result = self.db.query(query)
            ok = success and result and int(result) > 0
            
            fk_desc = f"{fk.table}.{fk.column} -> {fk.references_table}.{fk.references_column}"
            self.add("Foreign Keys", fk_desc, ok,
                     "Constraint exists" if ok else "Constraint not found",
                     "exists", "exists" if ok else "not found")
            all_ok = all_ok and ok
        
        return all_ok
    
    # --------------------------------------------------------------------------
    # 10. Test Account Verification (Task: admin, patient1, patient2)
    # --------------------------------------------------------------------------
    def verify_test_accounts(self) -> bool:
        """Verify test accounts exist with correct attributes"""
        all_ok = True
        
        for account in EXPECTED_TEST_ACCOUNTS:
            # Build query with additional checks
            conditions = [f"{account.identifier_column}='{account.identifier_value}'"]
            for col, val in account.additional_checks.items():
                conditions.append(f"{col}='{val}'")
            
            where_clause = " AND ".join(conditions)
            query = f"SELECT COUNT(*) FROM {account.table} WHERE {where_clause}"
            
            success, result = self.db.query(query)
            ok = success and result and int(result) > 0
            
            account_desc = f"{account.table}.{account.identifier_value}"
            checks_desc = ", ".join([f"{k}={v}" for k, v in account.additional_checks.items()])
            
            self.add("Test Accounts", account_desc, ok,
                     f"Exists with {checks_desc}" if ok else "Not found or wrong attributes",
                     f"exists with {checks_desc}", "found" if ok else "not found")
            all_ok = all_ok and ok
        
        return all_ok
    
    # --------------------------------------------------------------------------
    # Run All Verifications
    # --------------------------------------------------------------------------
    def run_all(self) -> VerificationReport:
        """Execute all verifications based on task description"""
        print("\n" + "=" * 70)
        print("Hospital Appointment System Database Verification")
        print("=" * 70 + "\n")
        
        # 1. Connection
        if not self.verify_connection():
            print("\n[FATAL] Database connection failed, aborting verification")
            return self.report
        
        # 2. Extensions (uuid-ossp, pg_trgm)
        print("\n--- Extensions Verification ---")
        self.verify_extensions()
        
        # 3. Tables (39 tables with columns and row counts)
        print("\n--- Tables Verification ---")
        self.verify_tables()
        
        # 4. Views (5 views with columns)
        print("\n--- Views Verification ---")
        self.verify_views()
        
        # 5. Functions (13 functions with return types)
        print("\n--- Functions Verification ---")
        self.verify_functions()
        
        # 6. Function Execution (pattern verification)
        print("\n--- Function Execution Verification ---")
        self.verify_function_execution()
        
        # 7. Indexes (>= 60)
        print("\n--- Indexes Verification ---")
        self.verify_indexes()
        
        # 8. Triggers (>= 4 with specific tables)
        print("\n--- Triggers Verification ---")
        self.verify_triggers()
        
        # 9. Foreign Keys (8 relationships)
        print("\n--- Foreign Keys Verification ---")
        self.verify_foreign_keys()
        
        # 10. Test Accounts (admin, patient1, patient2)
        print("\n--- Test Accounts Verification ---")
        self.verify_test_accounts()
        
        # Print summary report
        print("\n" + "=" * 70)
        print("VERIFICATION REPORT")
        print("=" * 70)
        print(f"Total Checks:  {self.report.total_checks}")
        print(f"Passed:        {self.report.passed_checks}")
        print(f"Failed:        {self.report.failed_checks}")
        print(f"Pass Rate:     {self.report.pass_rate:.1f}%")
        print("=" * 70)
        
        if self.report.is_successful:
            print("\n[SUCCESS] All verifications passed! Database initialization successful!\n")
        else:
            print("\n[FAILURE] Some checks failed. Failed items:")
            for r in self.report.results:
                if not r.passed:
                    detail = f" (expected: {r.expected}, actual: {r.actual})" if r.expected else ""
                    print(f"  - [{r.category}] {r.item}: {r.message}{detail}")
            print()
        
        return self.report


# ============================================================================
# MAIN FUNCTION
# ============================================================================

def main():
    """Main entry point"""
    config = DatabaseConfig(
        container_name=os.environ.get("POSTGRES_CONTAINER", "postgres"),
        database=os.environ.get("POSTGRES_DB", "hospital_db"),
        user=os.environ.get("POSTGRES_USER", "postgres"),
        use_docker=os.environ.get("USE_DOCKER", "true").lower() == "true"
    )
    
    verifier = DatabaseVerifier(config, verbose=True)
    report = verifier.run_all()
    
    sys.exit(0 if report.is_successful else 1)


if __name__ == "__main__":
    main()
