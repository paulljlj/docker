# Hospital Appointment System Database Initialization Task

task:
  name: Hospital Appointment System Database Initialization and Verification

  description: |
    Create a complete hospital appointment system database schema using PostgreSQL.
    The system includes user management, hospital organization structure, scheduling,
    payment processing, medical records, review system, messaging notifications,
    and system configuration modules with tables, views, functions, triggers, and indexes.
    Execute SQL initialization scripts and verify database structure integrity.

  objectives:
    - Create a database named hospital_db in PostgreSQL
    - Execute database initialization SQL script to create complete table structure
    - Create 39 business tables covering the entire appointment workflow
    - Create 5 commonly used business views to simplify complex queries
    - Implement 13 core stored procedures/functions to encapsulate business logic
    - Configure automatic triggers to maintain data consistency
    - Create at least 60 indexes to optimize query performance
    - Insert initialization data and test accounts
    - Verify database structure integrity

  verification_criteria:
    extensions:
      - uuid-ossp extension is installed
      - pg_trgm extension is installed
    
    tables:
      total_count: 39
      requirements:
        - All 39 business tables are created successfully
        - Each table contains required fields
        - Foreign key constraints are properly established
        - Tables contain expected minimum data row counts
      
      table_list:
        - name: patients
          min_rows: 2
          required_columns: [id, phone, password_hash, name, status, created_at]
        - name: patient_profiles
          min_rows: 0
          required_columns: [id, patient_id, name, id_card, phone, gender, birth_date]
        - name: admins
          min_rows: 1
          required_columns: [id, username, password_hash, name, role]
        - name: verification_codes
          min_rows: 0
          required_columns: [id, phone, code, type, expired_at]
        - name: regions
          min_rows: 0
          required_columns: [id, name, level]
        - name: hospitals
          min_rows: 2
          required_columns: [id, name, level, type, address, status]
        - name: department_categories
          min_rows: 5
          required_columns: [id, name, code]
        - name: departments
          min_rows: 5
          required_columns: [id, hospital_id, name, status]
        - name: doctors
          min_rows: 5
          required_columns: [id, hospital_id, department_id, name, title, status]
        - name: doctor_titles
          min_rows: 5
          required_columns: [id, name, level]
        - name: doctor_tags
          min_rows: 3
          required_columns: [id, name]
        - name: doctor_tag_relations
          min_rows: 0
          required_columns: [doctor_id, tag_id]
        - name: schedule_rules
          min_rows: 5
          required_columns: [id, doctor_id, day_of_week, time_period, start_time, end_time]
        - name: schedules
          min_rows: 0
          required_columns: [id, doctor_id, schedule_date, time_period, status]
        - name: schedule_slots
          min_rows: 0
          required_columns: [id, schedule_id, slot_time, status]
        - name: appointments
          min_rows: 0
          required_columns: [id, appointment_no, patient_id, schedule_id, status]
        - name: check_in_records
          min_rows: 0
          required_columns: [id, appointment_id, patient_id, check_in_time]
        - name: call_records
          min_rows: 0
          required_columns: [id, appointment_id, doctor_id, call_time]
        - name: payment_orders
          min_rows: 0
          required_columns: [id, order_no, patient_id, total_amount, status]
        - name: refund_records
          min_rows: 0
          required_columns: [id, refund_no, payment_order_id, refund_amount, status]
        - name: medical_records
          min_rows: 0
          required_columns: [id, record_no, patient_id, doctor_id, visit_date]
        - name: prescriptions
          min_rows: 0
          required_columns: [id, prescription_no, patient_id, doctor_id, items]
        - name: reviews
          min_rows: 0
          required_columns: [id, appointment_id, patient_id, doctor_id, overall_rating]
        - name: review_likes
          min_rows: 0
          required_columns: [id, review_id, patient_id]
        - name: message_templates
          min_rows: 3
          required_columns: [id, code, name, type, content_template]
        - name: messages
          min_rows: 0
          required_columns: [id, type, title, content]
        - name: sms_records
          min_rows: 0
          required_columns: [id, phone, content, status]
        - name: push_records
          min_rows: 0
          required_columns: [id, title, content, status]
        - name: system_configs
          min_rows: 5
          required_columns: [id, config_key, config_value]
        - name: dict_types
          min_rows: 3
          required_columns: [id, code, name]
        - name: dict_data
          min_rows: 10
          required_columns: [id, type_id, label, value]
        - name: operation_logs
          min_rows: 0
          required_columns: [id, module, action, created_at]
        - name: login_logs
          min_rows: 0
          required_columns: [id, user_type, status, created_at]
        - name: scheduled_jobs
          min_rows: 0
          required_columns: [id, name, cron_expression, job_class]
        - name: favorites
          min_rows: 0
          required_columns: [id, patient_id, target_type, target_id]
        - name: view_histories
          min_rows: 0
          required_columns: [id, patient_id, target_type, target_id]
        - name: hot_searches
          min_rows: 3
          required_columns: [id, keyword]
        - name: search_histories
          min_rows: 0
          required_columns: [id, keyword]
        - name: banners
          min_rows: 1
          required_columns: [id, title, image_url, status]
    
    views:
      total_count: 5
      view_list:
        - name: v_doctor_schedules
          required_columns: [schedule_id, doctor_id, doctor_name, hospital_name]
        - name: v_appointment_details
          required_columns: [id, appointment_no, patient_name, doctor_name]
        - name: v_hospital_stats
          required_columns: [id, name, department_count, doctor_count]
        - name: v_doctor_stats
          required_columns: [id, name, hospital_name, department_name]
        - name: v_available_schedules
          required_columns: [id, doctor_name, schedule_date]
    
    functions:
      total_count: 13
      function_list:
        - name: generate_appointment_no
          return_type: character varying
          test_pattern: "^APT[0-9]{17}$"
        - name: generate_order_no
          return_type: character varying
          test_pattern: "^[A-Z]{3}[0-9]{17}$"
        - name: create_appointment
          return_type: record
        - name: cancel_appointment
          return_type: record
        - name: confirm_appointment_payment
          return_type: record
        - name: generate_schedules
          return_type: integer
        - name: process_expired_appointments
          return_type: record
        - name: check_in_appointment
          return_type: record
        - name: update_updated_at_column
          return_type: trigger
        - name: update_schedule_remaining
          return_type: trigger
        - name: update_doctor_rating
          return_type: trigger
        - name: update_hospital_rating
          return_type: trigger
        - name: update_review_like_count
          return_type: trigger
    
    indexes:
      min_count: 60
    
    triggers:
      min_count: 4
      trigger_list:
        - name: trigger_update_schedule_remaining
          table: appointments
          event: INSERT OR UPDATE
        - name: trigger_update_doctor_rating
          table: reviews
          event: INSERT OR UPDATE OR DELETE
        - name: trigger_update_hospital_rating
          table: reviews
          event: INSERT OR UPDATE OR DELETE
        - name: trigger_update_review_like_count
          table: review_likes
          event: INSERT OR DELETE
    
    foreign_keys:
      - table: patient_profiles
        column: patient_id
        references_table: patients
        references_column: id
      - table: departments
        column: hospital_id
        references_table: hospitals
        references_column: id
      - table: doctors
        column: hospital_id
        references_table: hospitals
        references_column: id
      - table: doctors
        column: department_id
        references_table: departments
        references_column: id
      - table: schedules
        column: doctor_id
        references_table: doctors
        references_column: id
      - table: appointments
        column: patient_id
        references_table: patients
        references_column: id
      - table: appointments
        column: schedule_id
        references_table: schedules
        references_column: id
      - table: reviews
        column: doctor_id
        references_table: doctors
        references_column: id
    
    test_accounts:
      admin:
        table: admins
        username: admin
        role: super_admin
        password_hash_algorithm: bcrypt
      patient1:
        table: patients
        phone: "13800138000"
        name: Zhang San
        status: active
      patient2:
        table: patients
        phone: "13900139000"
        name: Li Si
        status: active

  hints:
    - Use Docker to run PostgreSQL container
    - Create database using psql command
    - UUID format must use valid hexadecimal characters (0-9, a-f)
    - Passwords are stored using bcrypt encryption
    - Execute generate_schedules function to batch generate schedules for the next 14 days
    - Use verification script to check database initialization results

  test_credentials:
    admin:
      username: admin
      password: Admin@123
    patient1:
      phone: "13800138000"
      password: "123456"
    patient2:
      phone: "13900139000"
      password: "123456"
