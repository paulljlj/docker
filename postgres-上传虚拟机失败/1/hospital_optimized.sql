-- ========================================
-- 医院预约挂号系统数据库 (优化版)
-- Hospital Appointment System
-- Version: 2.0
-- ========================================

-- 清理并重建（开发环境使用）
-- DROP SCHEMA IF EXISTS public CASCADE;
-- CREATE SCHEMA public;

-- 启用扩展
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";

-- ========================================
-- 1. 用户相关表
-- ========================================

-- 1.1 患者用户表
CREATE TABLE patients (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    phone VARCHAR(11) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    name VARCHAR(50),
    id_card VARCHAR(18) UNIQUE,
    gender VARCHAR(10) DEFAULT '未知' CHECK (gender IN ('男', '女', '未知')),
    birth_date DATE,
    avatar_url VARCHAR(500),
    emergency_contact VARCHAR(50),
    emergency_phone VARCHAR(11),
    address VARCHAR(255),
    is_verified BOOLEAN DEFAULT FALSE,
    is_vip BOOLEAN DEFAULT FALSE,
    vip_expired_at TIMESTAMP,
    points INTEGER DEFAULT 0 CHECK (points >= 0),
    login_count INTEGER DEFAULT 0,
    last_login_at TIMESTAMP,
    last_login_ip VARCHAR(50),
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'disabled', 'deleted')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 1.2 就诊人表
CREATE TABLE patient_profiles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
    name VARCHAR(50) NOT NULL,
    id_card VARCHAR(18) NOT NULL,
    phone VARCHAR(11) NOT NULL,
    gender VARCHAR(10) NOT NULL CHECK (gender IN ('男', '女')),
    birth_date DATE NOT NULL,
    relationship VARCHAR(20) DEFAULT '本人' CHECK (relationship IN ('本人', '父母', '子女', '配偶', '其他')),
    medical_card_no VARCHAR(50),
    medical_insurance_type VARCHAR(50) CHECK (medical_insurance_type IN ('城镇职工', '城乡居民', '商业保险', '自费', '其他')),
    insurance_card_no VARCHAR(50),
    blood_type VARCHAR(10) CHECK (blood_type IN ('A', 'B', 'AB', 'O', '未知')),
    allergy_history TEXT,
    medical_history TEXT,
    is_default BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_patient_profile_idcard UNIQUE(patient_id, id_card)
);

-- 1.3 管理员表
CREATE TABLE admins (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    username VARCHAR(50) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    name VARCHAR(50) NOT NULL,
    phone VARCHAR(11),
    email VARCHAR(100),
    avatar_url VARCHAR(500),
    role VARCHAR(20) DEFAULT 'admin' CHECK (role IN ('super_admin', 'hospital_admin', 'admin', 'operator')),
    hospital_id UUID,
    permissions JSONB DEFAULT '[]'::JSONB,
    is_active BOOLEAN DEFAULT TRUE,
    last_login_at TIMESTAMP,
    last_login_ip VARCHAR(50),
    password_changed_at TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 1.4 验证码记录表
CREATE TABLE verification_codes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    phone VARCHAR(11) NOT NULL,
    code VARCHAR(6) NOT NULL,
    type VARCHAR(20) NOT NULL CHECK (type IN ('login', 'register', 'reset_password', 'bind_phone')),
    is_used BOOLEAN DEFAULT FALSE,
    expired_at TIMESTAMP NOT NULL,
    ip_address VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- 2. 医院组织架构
-- ========================================

-- 2.1 地区表
CREATE TABLE regions (
    id SERIAL PRIMARY KEY,
    parent_id INTEGER REFERENCES regions(id) ON DELETE SET NULL,
    name VARCHAR(50) NOT NULL,
    level INTEGER NOT NULL CHECK (level IN (1, 2, 3)),
    code VARCHAR(20),
    sort_order INTEGER DEFAULT 0
);

-- 2.2 医院表
CREATE TABLE hospitals (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(100) NOT NULL,
    short_name VARCHAR(50),
    code VARCHAR(20) UNIQUE,
    level VARCHAR(20) CHECK (level IN ('三级特等', '三级甲等', '三级乙等', '三级丙等', '二级甲等', '二级乙等', '二级丙等', '一级甲等', '一级乙等', '一级丙等', '未评级')),
    type VARCHAR(50) CHECK (type IN ('综合医院', '专科医院', '中医医院', '中西医结合医院', '民族医院', '社区卫生服务中心', '诊所')),
    nature VARCHAR(20) CHECK (nature IN ('公立', '私立', '合资')),
    province VARCHAR(50),
    city VARCHAR(50),
    district VARCHAR(50),
    address VARCHAR(255),
    postal_code VARCHAR(10),
    phone VARCHAR(50),
    emergency_phone VARCHAR(50),
    website VARCHAR(255),
    email VARCHAR(100),
    introduction TEXT,
    feature TEXT,
    traffic_guide TEXT,
    logo_url VARCHAR(500),
    images JSONB DEFAULT '[]'::JSONB,
    business_hours JSONB DEFAULT '{"weekday": "08:00-17:30", "weekend": "08:00-12:00"}'::JSONB,
    latitude DECIMAL(10, 8),
    longitude DECIMAL(11, 8),
    is_medical_insurance BOOLEAN DEFAULT TRUE,
    insurance_types JSONB DEFAULT '["城镇职工", "城乡居民"]'::JSONB,
    bed_count INTEGER CHECK (bed_count >= 0),
    established_year INTEGER CHECK (established_year >= 1800 AND established_year <= EXTRACT(YEAR FROM CURRENT_DATE)),
    rating DECIMAL(2, 1) DEFAULT 5.0 CHECK (rating >= 0 AND rating <= 5),
    rating_count INTEGER DEFAULT 0 CHECK (rating_count >= 0),
    appointment_count INTEGER DEFAULT 0 CHECK (appointment_count >= 0),
    view_count INTEGER DEFAULT 0 CHECK (view_count >= 0),
    is_recommended BOOLEAN DEFAULT FALSE,
    is_hot BOOLEAN DEFAULT FALSE,
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'pending', 'deleted')),
    sort_order INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2.3 科室分类表
CREATE TABLE department_categories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(50) NOT NULL,
    code VARCHAR(20) UNIQUE,
    description TEXT,
    icon_url VARCHAR(500),
    color VARCHAR(7) DEFAULT '#3B82F6',
    sort_order INTEGER DEFAULT 0,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2.4 科室表
CREATE TABLE departments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    category_id UUID REFERENCES department_categories(id) ON DELETE SET NULL,
    parent_id UUID REFERENCES departments(id) ON DELETE SET NULL,
    name VARCHAR(100) NOT NULL,
    code VARCHAR(20),
    alias VARCHAR(100),
    introduction TEXT,
    feature TEXT,
    location VARCHAR(100),
    floor VARCHAR(20),
    phone VARCHAR(20),
    head_doctor_id UUID,
    is_appointment BOOLEAN DEFAULT TRUE,
    is_hot BOOLEAN DEFAULT FALSE,
    appointment_notice TEXT,
    rating DECIMAL(2, 1) DEFAULT 5.0 CHECK (rating >= 0 AND rating <= 5),
    appointment_count INTEGER DEFAULT 0 CHECK (appointment_count >= 0),
    sort_order INTEGER DEFAULT 0,
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'deleted')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_hospital_dept_code UNIQUE(hospital_id, code)
);

-- 2.5 医生职称表
CREATE TABLE doctor_titles (
    id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL UNIQUE,
    level INTEGER NOT NULL CHECK (level >= 1),
    description TEXT,
    sort_order INTEGER DEFAULT 0
);

-- 2.6 医生表
CREATE TABLE doctors (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    department_id UUID NOT NULL REFERENCES departments(id) ON DELETE CASCADE,
    user_id UUID UNIQUE,
    employee_no VARCHAR(50),
    name VARCHAR(50) NOT NULL,
    gender VARCHAR(10) CHECK (gender IN ('男', '女')),
    birth_date DATE,
    avatar_url VARCHAR(500),
    photos JSONB DEFAULT '[]'::JSONB,
    title_id INTEGER REFERENCES doctor_titles(id) ON DELETE SET NULL,
    title VARCHAR(50),
    sub_title VARCHAR(50),
    specialty TEXT,
    introduction TEXT,
    achievement TEXT,
    education VARCHAR(100),
    degree VARCHAR(50) CHECK (degree IN ('博士', '硕士', '学士', '其他')),
    school VARCHAR(100),
    certificates JSONB DEFAULT '[]'::JSONB,
    experience_years INTEGER CHECK (experience_years >= 0),
    consultation_fee DECIMAL(10, 2) DEFAULT 0 CHECK (consultation_fee >= 0),
    expert_fee DECIMAL(10, 2) CHECK (expert_fee IS NULL OR expert_fee >= 0),
    is_expert BOOLEAN DEFAULT FALSE,
    is_recommended BOOLEAN DEFAULT FALSE,
    is_on_duty BOOLEAN DEFAULT TRUE,
    can_online_consult BOOLEAN DEFAULT FALSE,
    online_consult_fee DECIMAL(10, 2) CHECK (online_consult_fee IS NULL OR online_consult_fee >= 0),
    rating DECIMAL(2, 1) DEFAULT 5.0 CHECK (rating >= 0 AND rating <= 5),
    rating_count INTEGER DEFAULT 0 CHECK (rating_count >= 0),
    appointment_count INTEGER DEFAULT 0 CHECK (appointment_count >= 0),
    view_count INTEGER DEFAULT 0 CHECK (view_count >= 0),
    good_review_rate DECIMAL(5, 2) DEFAULT 100.00 CHECK (good_review_rate >= 0 AND good_review_rate <= 100),
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'vacation', 'deleted')),
    sort_order INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 2.7 医生标签表
CREATE TABLE doctor_tags (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(50) NOT NULL UNIQUE,
    color VARCHAR(7) DEFAULT '#3B82F6',
    sort_order INTEGER DEFAULT 0
);

-- 2.8 医生-标签关联表
CREATE TABLE doctor_tag_relations (
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    tag_id UUID NOT NULL REFERENCES doctor_tags(id) ON DELETE CASCADE,
    PRIMARY KEY (doctor_id, tag_id)
);

-- ========================================
-- 3. 排班与预约
-- ========================================

-- 3.1 排班规则表
CREATE TABLE schedule_rules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    day_of_week INTEGER NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
    time_period VARCHAR(20) NOT NULL CHECK (time_period IN ('morning', 'afternoon', 'evening', 'night')),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    location VARCHAR(100),
    room_number VARCHAR(20),
    max_appointments INTEGER DEFAULT 30 CHECK (max_appointments > 0),
    appointment_duration INTEGER DEFAULT 15 CHECK (appointment_duration > 0),
    consultation_fee DECIMAL(10, 2) CHECK (consultation_fee IS NULL OR consultation_fee >= 0),
    is_expert_clinic BOOLEAN DEFAULT FALSE,
    is_active BOOLEAN DEFAULT TRUE,
    effective_from DATE,
    effective_to DATE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_doctor_schedule_rule UNIQUE(doctor_id, day_of_week, time_period),
    CONSTRAINT ck_schedule_rule_time CHECK (start_time < end_time),
    CONSTRAINT ck_schedule_rule_effective CHECK (effective_from IS NULL OR effective_to IS NULL OR effective_from <= effective_to)
);

-- 3.2 排班表
CREATE TABLE schedules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    department_id UUID NOT NULL REFERENCES departments(id) ON DELETE CASCADE,
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    schedule_date DATE NOT NULL,
    time_period VARCHAR(20) NOT NULL CHECK (time_period IN ('morning', 'afternoon', 'evening', 'night')),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    location VARCHAR(100),
    room_number VARCHAR(20),
    max_appointments INTEGER DEFAULT 30 CHECK (max_appointments > 0),
    current_appointments INTEGER DEFAULT 0 CHECK (current_appointments >= 0),
    remaining_appointments INTEGER DEFAULT 30 CHECK (remaining_appointments >= 0),
    appointment_duration INTEGER DEFAULT 15 CHECK (appointment_duration > 0),
    consultation_fee DECIMAL(10, 2) NOT NULL CHECK (consultation_fee >= 0),
    is_expert_clinic BOOLEAN DEFAULT FALSE,
    status VARCHAR(20) DEFAULT 'available' CHECK (status IN ('available', 'full', 'stopped', 'expired', 'cancelled')),
    stop_reason TEXT,
    source VARCHAR(20) DEFAULT 'rule' CHECK (source IN ('rule', 'manual')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_doctor_schedule UNIQUE(doctor_id, schedule_date, time_period),
    CONSTRAINT ck_schedule_time CHECK (start_time < end_time),
    CONSTRAINT ck_schedule_appointments CHECK (current_appointments <= max_appointments)
);

-- 3.3 号源时段表
CREATE TABLE schedule_slots (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    schedule_id UUID NOT NULL REFERENCES schedules(id) ON DELETE CASCADE,
    slot_time TIME NOT NULL,
    slot_number INTEGER NOT NULL CHECK (slot_number > 0),
    status VARCHAR(20) DEFAULT 'available' CHECK (status IN ('available', 'locked', 'booked', 'cancelled')),
    locked_at TIMESTAMP,
    locked_by UUID,
    booked_at TIMESTAMP,
    appointment_id UUID,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_schedule_slot UNIQUE(schedule_id, slot_number)
);

-- 3.4 预约挂号表
CREATE TABLE appointments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_no VARCHAR(50) NOT NULL UNIQUE,
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
    profile_id UUID NOT NULL REFERENCES patient_profiles(id) ON DELETE RESTRICT,
    schedule_id UUID NOT NULL REFERENCES schedules(id) ON DELETE RESTRICT,
    slot_id UUID REFERENCES schedule_slots(id) ON DELETE SET NULL,
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE RESTRICT,
    department_id UUID NOT NULL REFERENCES departments(id) ON DELETE RESTRICT,
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE RESTRICT,
    
    -- 预约信息
    appointment_date DATE NOT NULL,
    time_period VARCHAR(20) NOT NULL,
    appointment_time TIME,
    queue_number INTEGER NOT NULL CHECK (queue_number > 0),
    estimated_time TIME,
    
    -- 就诊人信息快照
    patient_name VARCHAR(50) NOT NULL,
    patient_phone VARCHAR(11) NOT NULL,
    patient_id_card VARCHAR(18) NOT NULL,
    patient_gender VARCHAR(10),
    patient_age INTEGER CHECK (patient_age IS NULL OR patient_age >= 0),
    medical_card_no VARCHAR(50),
    
    -- 费用信息
    consultation_fee DECIMAL(10, 2) NOT NULL CHECK (consultation_fee >= 0),
    service_fee DECIMAL(10, 2) DEFAULT 0 CHECK (service_fee >= 0),
    total_fee DECIMAL(10, 2) NOT NULL CHECK (total_fee >= 0),
    payment_status VARCHAR(20) DEFAULT 'unpaid' CHECK (payment_status IN ('unpaid', 'paying', 'paid', 'refunding', 'refunded', 'partial_refunded')),
    payment_method VARCHAR(20) CHECK (payment_method IN ('wechat', 'alipay', 'unionpay', 'medical_insurance', 'cash', 'card')),
    payment_time TIMESTAMP,
    payment_order_id UUID,
    
    -- 状态信息
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN (
        'pending', 'confirmed', 'checked_in', 'calling', 'in_progress',
        'completed', 'cancelled', 'missed', 'expired'
    )),
    
    -- 签到信息
    check_in_time TIMESTAMP,
    check_in_method VARCHAR(20) CHECK (check_in_method IN ('qrcode', 'machine', 'window', 'auto')),
    
    -- 叫号信息
    call_time TIMESTAMP,
    call_count INTEGER DEFAULT 0 CHECK (call_count >= 0),
    
    -- 就诊信息
    visit_start_time TIMESTAMP,
    visit_end_time TIMESTAMP,
    
    -- 取消信息
    cancel_time TIMESTAMP,
    cancel_reason TEXT,
    cancel_by VARCHAR(20) CHECK (cancel_by IN ('patient', 'hospital', 'system')),
    
    -- 评价信息
    is_reviewed BOOLEAN DEFAULT FALSE,
    review_id UUID,
    
    -- 其他
    remark TEXT,
    source VARCHAR(20) DEFAULT 'app' CHECK (source IN ('app', 'wechat', 'web', 'phone', 'window')),
    device_info JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 3.5 签到记录表
CREATE TABLE check_in_records (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID NOT NULL REFERENCES appointments(id) ON DELETE CASCADE,
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
    check_in_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    check_in_method VARCHAR(20) NOT NULL,
    location VARCHAR(100),
    device_id VARCHAR(100),
    ip_address VARCHAR(50),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 3.6 叫号记录表
CREATE TABLE call_records (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID NOT NULL REFERENCES appointments(id) ON DELETE CASCADE,
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    call_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    call_number INTEGER NOT NULL CHECK (call_number > 0),
    room_number VARCHAR(20),
    status VARCHAR(20) DEFAULT 'calling' CHECK (status IN ('calling', 'arrived', 'passed', 'recalled')),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- 4. 支付相关
-- ========================================

-- 4.1 支付订单表
CREATE TABLE payment_orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    order_no VARCHAR(64) NOT NULL UNIQUE,
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
    order_type VARCHAR(20) NOT NULL CHECK (order_type IN ('appointment', 'online_consult', 'service', 'recharge')),
    related_id UUID,
    
    -- 金额信息
    total_amount DECIMAL(10, 2) NOT NULL CHECK (total_amount >= 0),
    pay_amount DECIMAL(10, 2) NOT NULL CHECK (pay_amount >= 0),
    discount_amount DECIMAL(10, 2) DEFAULT 0 CHECK (discount_amount >= 0),
    coupon_id UUID,
    coupon_amount DECIMAL(10, 2) DEFAULT 0 CHECK (coupon_amount >= 0),
    points_used INTEGER DEFAULT 0 CHECK (points_used >= 0),
    points_amount DECIMAL(10, 2) DEFAULT 0 CHECK (points_amount >= 0),
    
    -- 支付信息
    payment_method VARCHAR(20),
    payment_channel VARCHAR(50),
    channel_order_no VARCHAR(100),
    channel_response JSONB,
    
    -- 状态
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'success', 'failed', 'closed', 'refunded', 'partial_refunded')),
    paid_at TIMESTAMP,
    expired_at TIMESTAMP,
    closed_at TIMESTAMP,
    close_reason TEXT,
    
    -- 退款信息
    refund_amount DECIMAL(10, 2) DEFAULT 0 CHECK (refund_amount >= 0),
    refund_count INTEGER DEFAULT 0 CHECK (refund_count >= 0),
    
    -- 其他
    client_ip VARCHAR(50),
    device_info JSONB,
    notify_url VARCHAR(500),
    return_url VARCHAR(500),
    remark TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 4.2 退款记录表
CREATE TABLE refund_records (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    refund_no VARCHAR(64) NOT NULL UNIQUE,
    payment_order_id UUID NOT NULL REFERENCES payment_orders(id) ON DELETE RESTRICT,
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
    
    refund_amount DECIMAL(10, 2) NOT NULL CHECK (refund_amount > 0),
    refund_reason TEXT NOT NULL,
    refund_type VARCHAR(20) CHECK (refund_type IN ('full', 'partial')),
    
    channel_refund_no VARCHAR(100),
    channel_response JSONB,
    
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'success', 'failed')),
    refunded_at TIMESTAMP,
    failed_reason TEXT,
    
    operator_id UUID,
    operator_name VARCHAR(50),
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- 5. 就诊记录
-- ========================================

-- 5.1 就诊记录表
CREATE TABLE medical_records (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    record_no VARCHAR(50) NOT NULL UNIQUE,
    appointment_id UUID REFERENCES appointments(id) ON DELETE SET NULL,
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
    profile_id UUID NOT NULL REFERENCES patient_profiles(id) ON DELETE RESTRICT,
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE RESTRICT,
    department_id UUID NOT NULL REFERENCES departments(id) ON DELETE RESTRICT,
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE RESTRICT,
    
    visit_date DATE NOT NULL,
    visit_type VARCHAR(20) CHECK (visit_type IN ('初诊', '复诊', '急诊', '会诊')),
    
    -- 病历内容
    chief_complaint TEXT,
    present_illness TEXT,
    past_history TEXT,
    personal_history TEXT,
    family_history TEXT,
    allergy_history TEXT,
    
    -- 体格检查
    physical_exam JSONB,
    vital_signs JSONB,
    
    -- 诊断
    preliminary_diagnosis TEXT,
    final_diagnosis TEXT,
    diagnosis_codes JSONB,
    
    -- 处置
    treatment_plan TEXT,
    prescription_ids JSONB DEFAULT '[]'::JSONB,
    examination_ids JSONB DEFAULT '[]'::JSONB,
    
    -- 医嘱
    advice TEXT,
    precautions TEXT,
    follow_up_date DATE,
    follow_up_note TEXT,
    
    -- 附件
    attachments JSONB DEFAULT '[]'::JSONB,
    
    status VARCHAR(20) DEFAULT 'draft' CHECK (status IN ('draft', 'completed', 'revised')),
    completed_at TIMESTAMP,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 5.2 处方表
CREATE TABLE prescriptions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    prescription_no VARCHAR(50) NOT NULL UNIQUE,
    medical_record_id UUID REFERENCES medical_records(id) ON DELETE SET NULL,
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE RESTRICT,
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE RESTRICT,
    
    prescription_type VARCHAR(20) CHECK (prescription_type IN ('西药', '中药', '中成药')),
    diagnosis TEXT,
    
    items JSONB NOT NULL,
    total_amount DECIMAL(10, 2) CHECK (total_amount IS NULL OR total_amount >= 0),
    
    usage_note TEXT,
    
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'dispensing', 'completed', 'cancelled')),
    
    valid_days INTEGER DEFAULT 3 CHECK (valid_days > 0),
    expired_at DATE,
    
    dispensed_at TIMESTAMP,
    dispensed_by VARCHAR(50),
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- 6. 评价系统
-- ========================================

-- 6.1 评价表
CREATE TABLE reviews (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID NOT NULL REFERENCES appointments(id) ON DELETE CASCADE UNIQUE,
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
    profile_id UUID NOT NULL REFERENCES patient_profiles(id) ON DELETE CASCADE,
    doctor_id UUID NOT NULL REFERENCES doctors(id) ON DELETE CASCADE,
    department_id UUID NOT NULL REFERENCES departments(id) ON DELETE CASCADE,
    hospital_id UUID NOT NULL REFERENCES hospitals(id) ON DELETE CASCADE,
    
    -- 评分 (1-5)
    overall_rating INTEGER NOT NULL CHECK (overall_rating BETWEEN 1 AND 5),
    attitude_rating INTEGER CHECK (attitude_rating BETWEEN 1 AND 5),
    skill_rating INTEGER CHECK (skill_rating BETWEEN 1 AND 5),
    wait_time_rating INTEGER CHECK (wait_time_rating BETWEEN 1 AND 5),
    environment_rating INTEGER CHECK (environment_rating BETWEEN 1 AND 5),
    
    -- 标签
    tags JSONB DEFAULT '[]'::JSONB,
    
    -- 评价内容
    content TEXT,
    images JSONB DEFAULT '[]'::JSONB,
    
    -- 匿名
    is_anonymous BOOLEAN DEFAULT FALSE,
    display_name VARCHAR(50),
    
    -- 回复
    reply_content TEXT,
    reply_time TIMESTAMP,
    reply_by UUID,
    
    -- 审核
    is_approved BOOLEAN DEFAULT TRUE,
    approved_at TIMESTAMP,
    approved_by UUID,
    reject_reason TEXT,
    
    -- 互动
    like_count INTEGER DEFAULT 0 CHECK (like_count >= 0),
    
    -- 状态
    status VARCHAR(20) DEFAULT 'visible' CHECK (status IN ('visible', 'hidden', 'deleted')),
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 6.2 评价点赞表
CREATE TABLE review_likes (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    review_id UUID NOT NULL REFERENCES reviews(id) ON DELETE CASCADE,
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_review_like UNIQUE(review_id, patient_id)
);

-- ========================================
-- 7. 消息通知
-- ========================================

-- 7.1 消息模板表
CREATE TABLE message_templates (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    type VARCHAR(20) NOT NULL CHECK (type IN ('sms', 'push', 'email', 'wechat')),
    category VARCHAR(50),
    title_template TEXT,
    content_template TEXT NOT NULL,
    variables JSONB,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 7.2 消息表
CREATE TABLE messages (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID REFERENCES patients(id) ON DELETE CASCADE,
    
    type VARCHAR(20) NOT NULL CHECK (type IN ('appointment', 'payment', 'system', 'promotion', 'service')),
    category VARCHAR(50),
    title VARCHAR(100) NOT NULL,
    content TEXT NOT NULL,
    summary VARCHAR(255),
    
    extra_data JSONB,
    link_url VARCHAR(500),
    link_type VARCHAR(20),
    
    is_read BOOLEAN DEFAULT FALSE,
    read_at TIMESTAMP,
    
    sender_type VARCHAR(20) DEFAULT 'system',
    sender_id UUID,
    sender_name VARCHAR(50),
    
    expired_at TIMESTAMP,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 7.3 短信发送记录表
CREATE TABLE sms_records (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    phone VARCHAR(11) NOT NULL,
    template_id UUID REFERENCES message_templates(id) ON DELETE SET NULL,
    template_code VARCHAR(50),
    content TEXT NOT NULL,
    variables JSONB,
    
    channel VARCHAR(50),
    channel_msg_id VARCHAR(100),
    
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'sending', 'success', 'failed')),
    sent_at TIMESTAMP,
    delivered_at TIMESTAMP,
    failed_reason TEXT,
    
    retry_count INTEGER DEFAULT 0 CHECK (retry_count >= 0),
    
    business_type VARCHAR(50),
    business_id UUID,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 7.4 推送记录表
CREATE TABLE push_records (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID REFERENCES patients(id) ON DELETE SET NULL,
    device_token VARCHAR(255),
    platform VARCHAR(20) CHECK (platform IN ('ios', 'android', 'web')),
    
    title VARCHAR(100) NOT NULL,
    content TEXT NOT NULL,
    extra_data JSONB,
    
    channel VARCHAR(50),
    channel_msg_id VARCHAR(100),
    
    status VARCHAR(20) DEFAULT 'pending',
    sent_at TIMESTAMP,
    received_at TIMESTAMP,
    clicked_at TIMESTAMP,
    failed_reason TEXT,
    
    business_type VARCHAR(50),
    business_id UUID,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- 8. 系统配置
-- ========================================

-- 8.1 系统配置表
CREATE TABLE system_configs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    config_key VARCHAR(100) NOT NULL UNIQUE,
    config_value TEXT,
    value_type VARCHAR(20) DEFAULT 'string' CHECK (value_type IN ('string', 'number', 'boolean', 'json')),
    category VARCHAR(50),
    description VARCHAR(255),
    is_public BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 8.2 字典类型表
CREATE TABLE dict_types (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code VARCHAR(50) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    is_system BOOLEAN DEFAULT FALSE,
    status VARCHAR(20) DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 8.3 字典数据表
CREATE TABLE dict_data (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    type_id UUID NOT NULL REFERENCES dict_types(id) ON DELETE CASCADE,
    label VARCHAR(100) NOT NULL,
    value VARCHAR(100) NOT NULL,
    extra_data JSONB,
    sort_order INTEGER DEFAULT 0,
    is_default BOOLEAN DEFAULT FALSE,
    status VARCHAR(20) DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_dict_type_value UNIQUE(type_id, value)
);

-- 8.4 操作日志表
CREATE TABLE operation_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    operator_id UUID,
    operator_type VARCHAR(20) CHECK (operator_type IN ('admin', 'patient', 'doctor', 'system')),
    operator_name VARCHAR(50),
    
    module VARCHAR(50) NOT NULL,
    action VARCHAR(50) NOT NULL,
    method VARCHAR(10),
    path VARCHAR(255),
    
    target_type VARCHAR(50),
    target_id UUID,
    target_name VARCHAR(100),
    
    request_data JSONB,
    response_data JSONB,
    
    status VARCHAR(20),
    error_msg TEXT,
    duration INTEGER CHECK (duration IS NULL OR duration >= 0),
    
    ip_address VARCHAR(50),
    user_agent TEXT,
    device_info JSONB,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 8.5 登录日志表
CREATE TABLE login_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID,
    user_type VARCHAR(20) CHECK (user_type IN ('admin', 'patient', 'doctor')),
    username VARCHAR(100),
    
    login_type VARCHAR(20) CHECK (login_type IN ('password', 'sms', 'wechat', 'alipay', 'face')),
    
    status VARCHAR(20) CHECK (status IN ('success', 'failed')),
    failed_reason TEXT,
    
    ip_address VARCHAR(50),
    location VARCHAR(100),
    user_agent TEXT,
    device_info JSONB,
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 8.6 定时任务表
CREATE TABLE scheduled_jobs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(100) NOT NULL UNIQUE,
    description TEXT,
    cron_expression VARCHAR(50) NOT NULL,
    job_class VARCHAR(255) NOT NULL,
    job_data JSONB,
    
    is_active BOOLEAN DEFAULT TRUE,
    last_run_at TIMESTAMP,
    last_run_status VARCHAR(20),
    last_run_duration INTEGER CHECK (last_run_duration IS NULL OR last_run_duration >= 0),
    last_error TEXT,
    next_run_at TIMESTAMP,
    run_count INTEGER DEFAULT 0 CHECK (run_count >= 0),
    
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- 9. 收藏与关注
-- ========================================

-- 9.1 收藏表
CREATE TABLE favorites (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
    target_type VARCHAR(20) NOT NULL CHECK (target_type IN ('hospital', 'department', 'doctor')),
    target_id UUID NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_patient_favorite UNIQUE(patient_id, target_type, target_id)
);

-- 9.2 浏览历史表
CREATE TABLE view_histories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID NOT NULL REFERENCES patients(id) ON DELETE CASCADE,
    target_type VARCHAR(20) NOT NULL CHECK (target_type IN ('hospital', 'department', 'doctor')),
    target_id UUID NOT NULL,
    view_count INTEGER DEFAULT 1 CHECK (view_count >= 1),
    last_viewed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uk_patient_view_history UNIQUE(patient_id, target_type, target_id)
);

-- ========================================
-- 10. 搜索与推荐
-- ========================================

-- 10.1 热门搜索表
CREATE TABLE hot_searches (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    keyword VARCHAR(100) NOT NULL,
    search_count INTEGER DEFAULT 0 CHECK (search_count >= 0),
    type VARCHAR(20),
    is_recommended BOOLEAN DEFAULT FALSE,
    sort_order INTEGER DEFAULT 0,
    start_time TIMESTAMP,
    end_time TIMESTAMP,
    status VARCHAR(20) DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 10.2 搜索历史表
CREATE TABLE search_histories (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    patient_id UUID REFERENCES patients(id) ON DELETE CASCADE,
    keyword VARCHAR(100) NOT NULL,
    search_type VARCHAR(20),
    result_count INTEGER CHECK (result_count IS NULL OR result_count >= 0),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- 10.3 Banner表
CREATE TABLE banners (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    title VARCHAR(100) NOT NULL,
    image_url VARCHAR(500) NOT NULL,
    link_type VARCHAR(20) CHECK (link_type IN ('none', 'url', 'hospital', 'doctor', 'activity', 'article')),
    link_url VARCHAR(500),
    link_id UUID,
    position VARCHAR(50) DEFAULT 'home',
    sort_order INTEGER DEFAULT 0,
    start_time TIMESTAMP,
    end_time TIMESTAMP,
    click_count INTEGER DEFAULT 0 CHECK (click_count >= 0),
    status VARCHAR(20) DEFAULT 'active',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- 创建索引
-- ========================================

-- 患者相关索引
CREATE INDEX idx_patients_phone ON patients(phone);
CREATE INDEX idx_patients_id_card ON patients(id_card) WHERE id_card IS NOT NULL;
CREATE INDEX idx_patients_status ON patients(status) WHERE status != 'deleted';
CREATE INDEX idx_patients_created_at ON patients(created_at DESC);

CREATE INDEX idx_patient_profiles_patient_id ON patient_profiles(patient_id);
CREATE INDEX idx_patient_profiles_id_card ON patient_profiles(id_card);

CREATE INDEX idx_verification_codes_lookup ON verification_codes(phone, type, is_used, expired_at);
CREATE INDEX idx_verification_codes_cleanup ON verification_codes(expired_at) WHERE is_used = FALSE;

-- 医院相关索引
CREATE INDEX idx_hospitals_city ON hospitals(city);
CREATE INDEX idx_hospitals_level ON hospitals(level);
CREATE INDEX idx_hospitals_status ON hospitals(status) WHERE status = 'active';
CREATE INDEX idx_hospitals_location ON hospitals(latitude, longitude) WHERE latitude IS NOT NULL;
CREATE INDEX idx_hospitals_name_trgm ON hospitals USING gin(name gin_trgm_ops);
CREATE INDEX idx_hospitals_recommended ON hospitals(is_recommended, sort_order) WHERE is_recommended = TRUE;

CREATE INDEX idx_departments_hospital_id ON departments(hospital_id);
CREATE INDEX idx_departments_category_id ON departments(category_id);
CREATE INDEX idx_departments_status ON departments(hospital_id, status) WHERE status = 'active';

CREATE INDEX idx_doctors_hospital_id ON doctors(hospital_id);
CREATE INDEX idx_doctors_department_id ON doctors(department_id);
CREATE INDEX idx_doctors_status ON doctors(status) WHERE status = 'active';
CREATE INDEX idx_doctors_expert ON doctors(hospital_id, is_expert) WHERE is_expert = TRUE AND status = 'active';
CREATE INDEX idx_doctors_name_trgm ON doctors USING gin(name gin_trgm_ops);
CREATE INDEX idx_doctors_rating ON doctors(rating DESC, appointment_count DESC) WHERE status = 'active';

-- 排班相关索引
CREATE INDEX idx_schedule_rules_doctor ON schedule_rules(doctor_id, is_active);
CREATE INDEX idx_schedule_rules_effective ON schedule_rules(effective_from, effective_to) WHERE is_active = TRUE;

CREATE INDEX idx_schedules_doctor_date ON schedules(doctor_id, schedule_date);
CREATE INDEX idx_schedules_date_status ON schedules(schedule_date, status);
CREATE INDEX idx_schedules_hospital_date ON schedules(hospital_id, schedule_date, status);
CREATE INDEX idx_schedules_department_date ON schedules(department_id, schedule_date, status);
CREATE INDEX idx_schedules_available ON schedules(schedule_date, status, remaining_appointments) 
    WHERE status = 'available' AND remaining_appointments > 0;

CREATE INDEX idx_schedule_slots_schedule ON schedule_slots(schedule_id, status);
CREATE INDEX idx_schedule_slots_available ON schedule_slots(schedule_id) WHERE status = 'available';

-- 预约相关索引
CREATE INDEX idx_appointments_patient ON appointments(patient_id, status);
CREATE INDEX idx_appointments_doctor ON appointments(doctor_id, appointment_date);
CREATE INDEX idx_appointments_schedule ON appointments(schedule_id);
CREATE INDEX idx_appointments_date_status ON appointments(appointment_date, status);
CREATE INDEX idx_appointments_no ON appointments(appointment_no);
CREATE INDEX idx_appointments_created ON appointments(created_at DESC);
CREATE INDEX idx_appointments_pending ON appointments(created_at) WHERE status = 'pending';
CREATE INDEX idx_appointments_today ON appointments(appointment_date, status, queue_number) 
    WHERE status IN ('confirmed', 'checked_in', 'calling');

-- 支付相关索引
CREATE INDEX idx_payment_orders_patient ON payment_orders(patient_id, status);
CREATE INDEX idx_payment_orders_order_no ON payment_orders(order_no);
CREATE INDEX idx_payment_orders_status ON payment_orders(status, created_at);
CREATE INDEX idx_payment_orders_related ON payment_orders(order_type, related_id);

CREATE INDEX idx_refund_records_payment ON refund_records(payment_order_id);
CREATE INDEX idx_refund_records_status ON refund_records(status, created_at);

-- 消息相关索引
CREATE INDEX idx_messages_patient ON messages(patient_id, is_read, created_at DESC);
CREATE INDEX idx_messages_unread ON messages(patient_id, created_at DESC) WHERE is_read = FALSE;
CREATE INDEX idx_messages_type ON messages(type, created_at DESC);

CREATE INDEX idx_sms_records_phone ON sms_records(phone, created_at DESC);
CREATE INDEX idx_sms_records_status ON sms_records(status) WHERE status IN ('pending', 'sending');

-- 评价相关索引
CREATE INDEX idx_reviews_doctor ON reviews(doctor_id, status, created_at DESC);
CREATE INDEX idx_reviews_hospital ON reviews(hospital_id, status);
CREATE INDEX idx_reviews_visible ON reviews(doctor_id, overall_rating) WHERE status = 'visible';

-- 日志相关索引
CREATE INDEX idx_operation_logs_operator ON operation_logs(operator_id, operator_type, created_at DESC);
CREATE INDEX idx_operation_logs_module ON operation_logs(module, action, created_at DESC);
CREATE INDEX idx_operation_logs_created ON operation_logs(created_at DESC);

CREATE INDEX idx_login_logs_user ON login_logs(user_id, user_type, created_at DESC);
CREATE INDEX idx_login_logs_created ON login_logs(created_at DESC);

-- 收藏浏览索引
CREATE INDEX idx_favorites_patient ON favorites(patient_id, target_type);
CREATE INDEX idx_favorites_target ON favorites(target_type, target_id);

CREATE INDEX idx_view_histories_patient ON view_histories(patient_id, last_viewed_at DESC);
CREATE INDEX idx_view_histories_target ON view_histories(target_type, target_id);

-- 搜索索引
CREATE INDEX idx_hot_searches_active ON hot_searches(status, sort_order) WHERE status = 'active';
CREATE INDEX idx_search_histories_patient ON search_histories(patient_id, created_at DESC);

-- ========================================
-- 创建触发器函数
-- ========================================

-- 更新 updated_at 时间戳
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 为需要的表创建更新触发器
DO $$
DECLARE
    tbl TEXT;
    tbls TEXT[] := ARRAY[
        'patients', 'patient_profiles', 'admins', 'hospitals', 'departments', 
        'doctors', 'schedule_rules', 'schedules', 'appointments', 'payment_orders',
        'refund_records', 'medical_records', 'prescriptions', 'reviews',
        'message_templates', 'system_configs', 'scheduled_jobs', 'hot_searches', 'banners'
    ];
BEGIN
    FOREACH tbl IN ARRAY tbls LOOP
        EXECUTE format(
            'CREATE TRIGGER update_%s_updated_at 
             BEFORE UPDATE ON %I 
             FOR EACH ROW EXECUTE FUNCTION update_updated_at_column()',
            tbl, tbl
        );
    END LOOP;
END $$;

-- 更新排班剩余数量触发器
CREATE OR REPLACE FUNCTION update_schedule_remaining()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        IF NEW.status NOT IN ('cancelled', 'missed', 'expired') THEN
            UPDATE schedules SET 
                current_appointments = current_appointments + 1,
                remaining_appointments = GREATEST(remaining_appointments - 1, 0),
                status = CASE 
                    WHEN remaining_appointments - 1 <= 0 THEN 'full' 
                    ELSE status 
                END
            WHERE id = NEW.schedule_id;
        END IF;
    ELSIF TG_OP = 'UPDATE' THEN
        -- 从有效状态变为无效状态，释放号源
        IF OLD.status NOT IN ('cancelled', 'missed', 'expired') 
           AND NEW.status IN ('cancelled', 'missed', 'expired') THEN
            UPDATE schedules SET 
                current_appointments = GREATEST(current_appointments - 1, 0),
                remaining_appointments = LEAST(remaining_appointments + 1, max_appointments),
                status = CASE 
                    WHEN status = 'full' AND remaining_appointments + 1 > 0 THEN 'available' 
                    ELSE status 
                END
            WHERE id = NEW.schedule_id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_schedule_remaining
AFTER INSERT OR UPDATE OF status ON appointments
FOR EACH ROW EXECUTE FUNCTION update_schedule_remaining();

-- 更新医生评分触发器
CREATE OR REPLACE FUNCTION update_doctor_rating()
RETURNS TRIGGER AS $$
DECLARE
    v_doctor_id UUID;
    v_avg_rating DECIMAL(2,1);
    v_total_count INTEGER;
    v_good_count INTEGER;
BEGIN
    -- 确定要更新的医生ID
    IF TG_OP = 'DELETE' THEN
        v_doctor_id := OLD.doctor_id;
    ELSE
        v_doctor_id := NEW.doctor_id;
    END IF;
    
    -- 计算统计数据
    SELECT 
        COALESCE(ROUND(AVG(overall_rating)::NUMERIC, 1), 5.0),
        COUNT(*),
        COUNT(*) FILTER (WHERE overall_rating >= 4)
    INTO v_avg_rating, v_total_count, v_good_count
    FROM reviews 
    WHERE doctor_id = v_doctor_id AND status = 'visible';
    
    -- 更新医生信息
    UPDATE doctors SET 
        rating = v_avg_rating,
        rating_count = v_total_count,
        good_review_rate = CASE 
            WHEN v_total_count > 0 THEN ROUND((v_good_count * 100.0 / v_total_count)::NUMERIC, 2) 
            ELSE 100.00 
        END
    WHERE id = v_doctor_id;
    
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_doctor_rating
AFTER INSERT OR UPDATE OF overall_rating, status OR DELETE ON reviews
FOR EACH ROW EXECUTE FUNCTION update_doctor_rating();

-- 更新医院评分触发器
CREATE OR REPLACE FUNCTION update_hospital_rating()
RETURNS TRIGGER AS $$
DECLARE
    v_hospital_id UUID;
    v_avg_rating DECIMAL(2,1);
    v_total_count INTEGER;
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_hospital_id := OLD.hospital_id;
    ELSE
        v_hospital_id := NEW.hospital_id;
    END IF;
    
    SELECT 
        COALESCE(ROUND(AVG(overall_rating)::NUMERIC, 1), 5.0), 
        COUNT(*)
    INTO v_avg_rating, v_total_count
    FROM reviews 
    WHERE hospital_id = v_hospital_id AND status = 'visible';
    
    UPDATE hospitals SET 
        rating = v_avg_rating,
        rating_count = v_total_count
    WHERE id = v_hospital_id;
    
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_hospital_rating
AFTER INSERT OR UPDATE OF overall_rating, status OR DELETE ON reviews
FOR EACH ROW EXECUTE FUNCTION update_hospital_rating();

-- 评价点赞计数触发器
CREATE OR REPLACE FUNCTION update_review_like_count()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE reviews SET like_count = like_count + 1 WHERE id = NEW.review_id;
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE reviews SET like_count = GREATEST(like_count - 1, 0) WHERE id = OLD.review_id;
        RETURN OLD;
    END IF;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_review_like_count
AFTER INSERT OR DELETE ON review_likes
FOR EACH ROW EXECUTE FUNCTION update_review_like_count();

-- ========================================
-- 存储过程
-- ========================================

-- 生成预约单号
CREATE OR REPLACE FUNCTION generate_appointment_no()
RETURNS VARCHAR(50) AS $$
DECLARE
    v_date VARCHAR(8);
    v_seq INTEGER;
BEGIN
    v_date := TO_CHAR(CURRENT_DATE, 'YYYYMMDD');
    
    SELECT COALESCE(MAX(SUBSTRING(appointment_no FROM 12)::INTEGER), 0) + 1
    INTO v_seq
    FROM appointments
    WHERE appointment_no LIKE 'APT' || v_date || '%';
    
    RETURN 'APT' || v_date || LPAD(v_seq::TEXT, 6, '0');
END;
$$ LANGUAGE plpgsql;

-- 生成支付订单号
CREATE OR REPLACE FUNCTION generate_order_no(p_prefix VARCHAR DEFAULT 'PAY')
RETURNS VARCHAR(64) AS $$
DECLARE
    v_timestamp VARCHAR(14);
    v_random VARCHAR(6);
BEGIN
    v_timestamp := TO_CHAR(CURRENT_TIMESTAMP, 'YYYYMMDDHH24MISS');
    v_random := LPAD(FLOOR(RANDOM() * 1000000)::TEXT, 6, '0');
    RETURN p_prefix || v_timestamp || v_random;
END;
$$ LANGUAGE plpgsql;

-- 创建预约存储过程
CREATE OR REPLACE FUNCTION create_appointment(
    p_patient_id UUID,
    p_profile_id UUID,
    p_schedule_id UUID,
    p_remark TEXT DEFAULT NULL
) RETURNS TABLE(
    success BOOLEAN, 
    message TEXT, 
    appointment_id UUID,
    appointment_no VARCHAR(50)
) AS $$
DECLARE
    v_schedule RECORD;
    v_profile RECORD;
    v_appointment_id UUID;
    v_appointment_no VARCHAR(50);
    v_queue_number INTEGER;
    v_patient_age INTEGER;
BEGIN
    -- 参数验证
    IF p_patient_id IS NULL OR p_profile_id IS NULL OR p_schedule_id IS NULL THEN
        RETURN QUERY SELECT FALSE, '参数不能为空'::TEXT, NULL::UUID, NULL::VARCHAR(50);
        RETURN;
    END IF;

    -- 获取排班信息并加锁
    SELECT s.*, d.consultation_fee AS doctor_fee, d.status AS doctor_status
    INTO v_schedule 
    FROM schedules s
    JOIN doctors d ON s.doctor_id = d.id
    WHERE s.id = p_schedule_id 
    FOR UPDATE OF s;
    
    IF v_schedule IS NULL THEN
        RETURN QUERY SELECT FALSE, '排班信息不存在'::TEXT, NULL::UUID, NULL::VARCHAR(50);
        RETURN;
    END IF;
    
    IF v_schedule.doctor_status != 'active' THEN
        RETURN QUERY SELECT FALSE, '医生暂不接诊'::TEXT, NULL::UUID, NULL::VARCHAR(50);
        RETURN;
    END IF;
    
    IF v_schedule.status != 'available' THEN
        RETURN QUERY SELECT FALSE, '该时段暂不可预约'::TEXT, NULL::UUID, NULL::VARCHAR(50);
        RETURN;
    END IF;
    
    IF v_schedule.remaining_appointments <= 0 THEN
        RETURN QUERY SELECT FALSE, '号源已满，请选择其他时段'::TEXT, NULL::UUID, NULL::VARCHAR(50);
        RETURN;
    END IF;
    
    IF v_schedule.schedule_date < CURRENT_DATE THEN
        RETURN QUERY SELECT FALSE, '不能预约过去的日期'::TEXT, NULL::UUID, NULL::VARCHAR(50);
        RETURN;
    END IF;
    
    -- 当天预约需要检查时间
    IF v_schedule.schedule_date = CURRENT_DATE AND v_schedule.end_time <= CURRENT_TIME THEN
        RETURN QUERY SELECT FALSE, '该时段已结束'::TEXT, NULL::UUID, NULL::VARCHAR(50);
        RETURN;
    END IF;
    
    -- 获取就诊人信息
    SELECT * INTO v_profile 
    FROM patient_profiles 
    WHERE id = p_profile_id AND patient_id = p_patient_id;
    
    IF v_profile IS NULL THEN
        RETURN QUERY SELECT FALSE, '就诊人信息不存在'::TEXT, NULL::UUID, NULL::VARCHAR(50);
        RETURN;
    END IF;
    
    -- 检查是否重复预约（同一就诊人、同一排班）
    IF EXISTS (
        SELECT 1 FROM appointments 
        WHERE profile_id = p_profile_id 
        AND schedule_id = p_schedule_id 
        AND status NOT IN ('cancelled', 'missed', 'expired')
    ) THEN
        RETURN QUERY SELECT FALSE, '该就诊人已预约此时段，请勿重复预约'::TEXT, NULL::UUID, NULL::VARCHAR(50);
        RETURN;
    END IF;
    
    -- 检查当天是否已预约同一科室同一医生
    IF EXISTS (
        SELECT 1 FROM appointments 
        WHERE profile_id = p_profile_id 
        AND doctor_id = v_schedule.doctor_id
        AND appointment_date = v_schedule.schedule_date
        AND status NOT IN ('cancelled', 'missed', 'expired')
    ) THEN
        RETURN QUERY SELECT FALSE, '该就诊人当天已预约此医生'::TEXT, NULL::UUID, NULL::VARCHAR(50);
        RETURN;
    END IF;
    
    -- 生成预约单号
    v_appointment_no := generate_appointment_no();
    
    -- 计算排队序号
    SELECT COALESCE(MAX(queue_number), 0) + 1 INTO v_queue_number
    FROM appointments 
    WHERE schedule_id = p_schedule_id 
    AND status NOT IN ('cancelled', 'missed', 'expired');
    
    -- 计算年龄
    v_patient_age := EXTRACT(YEAR FROM AGE(CURRENT_DATE, v_profile.birth_date))::INTEGER;
    
    -- 创建预约记录
    INSERT INTO appointments (
        appointment_no, patient_id, profile_id, schedule_id, doctor_id, department_id, hospital_id,
        appointment_date, time_period, queue_number,
        patient_name, patient_phone, patient_id_card, patient_gender, patient_age, medical_card_no,
        consultation_fee, service_fee, total_fee, status, remark
    ) VALUES (
        v_appointment_no, p_patient_id, p_profile_id, p_schedule_id, v_schedule.doctor_id, 
        v_schedule.department_id, v_schedule.hospital_id,
        v_schedule.schedule_date, v_schedule.time_period, v_queue_number,
        v_profile.name, v_profile.phone, v_profile.id_card, v_profile.gender, v_patient_age, v_profile.medical_card_no,
        v_schedule.consultation_fee, 0, v_schedule.consultation_fee, 'pending', p_remark
    ) RETURNING id INTO v_appointment_id;
    
    -- 更新医生预约数
    UPDATE doctors SET appointment_count = appointment_count + 1 WHERE id = v_schedule.doctor_id;
    
    -- 更新医院预约数
    UPDATE hospitals SET appointment_count = appointment_count + 1 WHERE id = v_schedule.hospital_id;
    
    -- 更新科室预约数
    UPDATE departments SET appointment_count = appointment_count + 1 WHERE id = v_schedule.department_id;
    
    RETURN QUERY SELECT TRUE, '预约成功，请在30分钟内完成支付'::TEXT, v_appointment_id, v_appointment_no;
    
EXCEPTION WHEN OTHERS THEN
    RETURN QUERY SELECT FALSE, ('预约失败: ' || SQLERRM)::TEXT, NULL::UUID, NULL::VARCHAR(50);
END;
$$ LANGUAGE plpgsql;

-- 取消预约存储过程
CREATE OR REPLACE FUNCTION cancel_appointment(
    p_appointment_id UUID,
    p_patient_id UUID,
    p_cancel_reason TEXT DEFAULT NULL
) RETURNS TABLE(success BOOLEAN, message TEXT, need_refund BOOLEAN) AS $$
DECLARE
    v_appointment RECORD;
BEGIN
    -- 参数验证
    IF p_appointment_id IS NULL OR p_patient_id IS NULL THEN
        RETURN QUERY SELECT FALSE, '参数不能为空'::TEXT, FALSE;
        RETURN;
    END IF;

    -- 获取预约信息并加锁
    SELECT * INTO v_appointment 
    FROM appointments 
    WHERE id = p_appointment_id AND patient_id = p_patient_id 
    FOR UPDATE;
    
    IF v_appointment IS NULL THEN
        RETURN QUERY SELECT FALSE, '预约记录不存在'::TEXT, FALSE;
        RETURN;
    END IF;
    
    IF v_appointment.status IN ('cancelled', 'completed', 'missed', 'expired') THEN
        RETURN QUERY SELECT FALSE, '该预约状态不可取消'::TEXT, FALSE;
        RETURN;
    END IF;
    
    -- 检查是否可以取消（已支付的需要检查时间限制）
    IF v_appointment.status = 'confirmed' THEN
        IF v_appointment.appointment_date = CURRENT_DATE 
           AND CURRENT_TIME > (v_appointment.appointment_time - INTERVAL '2 hours')::TIME THEN
            RETURN QUERY SELECT FALSE, '距离就诊时间不足2小时，无法取消'::TEXT, FALSE;
            RETURN;
        END IF;
    END IF;
    
    -- 更新预约状态
    UPDATE appointments SET 
        status = 'cancelled',
        cancel_time = CURRENT_TIMESTAMP,
        cancel_reason = p_cancel_reason,
        cancel_by = 'patient',
        payment_status = CASE 
            WHEN payment_status = 'paid' THEN 'refunding'
            ELSE payment_status 
        END
    WHERE id = p_appointment_id;
    
    -- 返回是否需要退款
    RETURN QUERY SELECT TRUE, '取消成功'::TEXT, (v_appointment.payment_status = 'paid');
    
EXCEPTION WHEN OTHERS THEN
    RETURN QUERY SELECT FALSE, ('取消失败: ' || SQLERRM)::TEXT, FALSE;
END;
$$ LANGUAGE plpgsql;

-- 确认支付存储过程
CREATE OR REPLACE FUNCTION confirm_appointment_payment(
    p_appointment_id UUID,
    p_payment_order_id UUID,
    p_payment_method VARCHAR(20)
) RETURNS TABLE(success BOOLEAN, message TEXT) AS $$
DECLARE
    v_appointment RECORD;
BEGIN
    -- 获取预约信息
    SELECT * INTO v_appointment 
    FROM appointments 
    WHERE id = p_appointment_id 
    FOR UPDATE;
    
    IF v_appointment IS NULL THEN
        RETURN QUERY SELECT FALSE, '预约记录不存在'::TEXT;
        RETURN;
    END IF;
    
    IF v_appointment.status != 'pending' THEN
        RETURN QUERY SELECT FALSE, '预约状态无法支付'::TEXT;
        RETURN;
    END IF;
    
    -- 更新预约状态
    UPDATE appointments SET 
        status = 'confirmed',
        payment_status = 'paid',
        payment_method = p_payment_method,
        payment_time = CURRENT_TIMESTAMP,
        payment_order_id = p_payment_order_id
    WHERE id = p_appointment_id;
    
    RETURN QUERY SELECT TRUE, '支付成功'::TEXT;
    
EXCEPTION WHEN OTHERS THEN
    RETURN QUERY SELECT FALSE, ('支付确认失败: ' || SQLERRM)::TEXT;
END;
$$ LANGUAGE plpgsql;

-- 生成排班存储过程
CREATE OR REPLACE FUNCTION generate_schedules(
    p_start_date DATE,
    p_end_date DATE,
    p_doctor_id UUID DEFAULT NULL
) RETURNS INTEGER AS $$
DECLARE
    v_count INTEGER := 0;
    v_date DATE;
    v_rule RECORD;
    v_day_of_week INTEGER;
BEGIN
    -- 参数验证
    IF p_start_date IS NULL OR p_end_date IS NULL THEN
        RAISE EXCEPTION '日期参数不能为空';
    END IF;
    
    IF p_start_date > p_end_date THEN
        RAISE EXCEPTION '开始日期不能大于结束日期';
    END IF;
    
    v_date := p_start_date;
    
    WHILE v_date <= p_end_date LOOP
        v_day_of_week := EXTRACT(ISODOW FROM v_date)::INTEGER;
        
        FOR v_rule IN 
            SELECT sr.*, d.department_id, d.hospital_id, d.consultation_fee AS default_fee
            FROM schedule_rules sr
            JOIN doctors d ON sr.doctor_id = d.id
            WHERE sr.day_of_week = v_day_of_week
            AND sr.is_active = TRUE
            AND d.status = 'active'
            AND (p_doctor_id IS NULL OR sr.doctor_id = p_doctor_id)
            AND (sr.effective_from IS NULL OR sr.effective_from <= v_date)
            AND (sr.effective_to IS NULL OR sr.effective_to >= v_date)
        LOOP
            -- 检查是否已存在排班（使用 ON CONFLICT 避免并发问题）
            INSERT INTO schedules (
                doctor_id, department_id, hospital_id, schedule_date, time_period,
                start_time, end_time, location, room_number,
                max_appointments, remaining_appointments, appointment_duration,
                consultation_fee, is_expert_clinic, status, source
            ) VALUES (
                v_rule.doctor_id, v_rule.department_id, v_rule.hospital_id, v_date, v_rule.time_period,
                v_rule.start_time, v_rule.end_time, v_rule.location, v_rule.room_number,
                v_rule.max_appointments, v_rule.max_appointments, v_rule.appointment_duration,
                COALESCE(v_rule.consultation_fee, v_rule.default_fee), v_rule.is_expert_clinic, 'available', 'rule'
            )
            ON CONFLICT (doctor_id, schedule_date, time_period) DO NOTHING;
            
            IF FOUND THEN
                v_count := v_count + 1;
            END IF;
        END LOOP;
        
        v_date := v_date + INTERVAL '1 day';
    END LOOP;
    
    RETURN v_count;
END;
$$ LANGUAGE plpgsql;

-- 过期预约处理存储过程
CREATE OR REPLACE FUNCTION process_expired_appointments()
RETURNS TABLE(expired_count INTEGER, missed_count INTEGER) AS $$
DECLARE
    v_expired INTEGER := 0;
    v_missed INTEGER := 0;
BEGIN
    -- 处理未支付超时的预约（30分钟）
    UPDATE appointments SET 
        status = 'expired'
    WHERE status = 'pending' 
    AND created_at < CURRENT_TIMESTAMP - INTERVAL '30 minutes';
    
    GET DIAGNOSTICS v_expired = ROW_COUNT;
    
    -- 处理爽约的预约（已支付但未签到且已过就诊时间1小时）
    UPDATE appointments SET 
        status = 'missed'
    WHERE status = 'confirmed'
    AND (
        appointment_date < CURRENT_DATE
        OR (appointment_date = CURRENT_DATE AND appointment_time IS NOT NULL AND appointment_time < CURRENT_TIME - INTERVAL '1 hour')
    );
    
    GET DIAGNOSTICS v_missed = ROW_COUNT;
    
    -- 更新过期的排班状态
    UPDATE schedules SET status = 'expired'
    WHERE status = 'available' 
    AND schedule_date < CURRENT_DATE;
    
    RETURN QUERY SELECT v_expired, v_missed;
END;
$$ LANGUAGE plpgsql;

-- 患者签到存储过程
CREATE OR REPLACE FUNCTION check_in_appointment(
    p_appointment_id UUID,
    p_patient_id UUID,
    p_check_in_method VARCHAR(20) DEFAULT 'qrcode',
    p_location VARCHAR(100) DEFAULT NULL,
    p_device_id VARCHAR(100) DEFAULT NULL,
    p_ip_address VARCHAR(50) DEFAULT NULL
) RETURNS TABLE(success BOOLEAN, message TEXT, queue_info JSONB) AS $$
DECLARE
    v_appointment RECORD;
    v_queue JSONB;
BEGIN
    -- 获取预约信息
    SELECT a.*, s.start_time, s.end_time 
    INTO v_appointment 
    FROM appointments a
    JOIN schedules s ON a.schedule_id = s.id
    WHERE a.id = p_appointment_id AND a.patient_id = p_patient_id
    FOR UPDATE OF a;
    
    IF v_appointment IS NULL THEN
        RETURN QUERY SELECT FALSE, '预约记录不存在'::TEXT, NULL::JSONB;
        RETURN;
    END IF;
    
    IF v_appointment.status != 'confirmed' THEN
        RETURN QUERY SELECT FALSE, '预约状态不可签到'::TEXT, NULL::JSONB;
        RETURN;
    END IF;
    
    IF v_appointment.appointment_date != CURRENT_DATE THEN
        RETURN QUERY SELECT FALSE, '只能在就诊当天签到'::TEXT, NULL::JSONB;
        RETURN;
    END IF;
    
    -- 检查签到时间（提前60分钟至迟到30分钟）
    IF CURRENT_TIME < (v_appointment.start_time - INTERVAL '60 minutes')::TIME THEN
        RETURN QUERY SELECT FALSE, '签到时间未到，请稍后再试'::TEXT, NULL::JSONB;
        RETURN;
    END IF;
    
    IF CURRENT_TIME > (v_appointment.end_time + INTERVAL '30 minutes')::TIME THEN
        RETURN QUERY SELECT FALSE, '签到时间已过'::TEXT, NULL::JSONB;
        RETURN;
    END IF;
    
    -- 更新预约状态
    UPDATE appointments SET 
        status = 'checked_in',
        check_in_time = CURRENT_TIMESTAMP,
        check_in_method = p_check_in_method
    WHERE id = p_appointment_id;
    
    -- 创建签到记录
    INSERT INTO check_in_records (
        appointment_id, patient_id, check_in_method, location, device_id, ip_address
    ) VALUES (
        p_appointment_id, p_patient_id, p_check_in_method, p_location, p_device_id, p_ip_address
    );
    
    -- 计算前面等待人数
    SELECT jsonb_build_object(
        'queue_number', v_appointment.queue_number,
        'waiting_count', (
            SELECT COUNT(*) FROM appointments 
            WHERE schedule_id = v_appointment.schedule_id 
            AND status = 'checked_in'
            AND queue_number < v_appointment.queue_number
        )
    ) INTO v_queue;
    
    RETURN QUERY SELECT TRUE, '签到成功'::TEXT, v_queue;
    
EXCEPTION WHEN OTHERS THEN
    RETURN QUERY SELECT FALSE, ('签到失败: ' || SQLERRM)::TEXT, NULL::JSONB;
END;
$$ LANGUAGE plpgsql;

-- ========================================
-- 创建视图
-- ========================================

-- 医生排班详情视图
CREATE OR REPLACE VIEW v_doctor_schedules AS
SELECT 
    s.id AS schedule_id,
    s.schedule_date,
    s.time_period,
    s.start_time,
    s.end_time,
    s.location,
    s.room_number,
    s.max_appointments,
    s.current_appointments,
    s.remaining_appointments,
    s.consultation_fee,
    s.is_expert_clinic,
    s.status AS schedule_status,
    d.id AS doctor_id,
    d.name AS doctor_name,
    d.title,
    d.avatar_url AS doctor_avatar,
    d.specialty,
    d.is_expert,
    d.rating AS doctor_rating,
    d.good_review_rate,
    dp.id AS department_id,
    dp.name AS department_name,
    h.id AS hospital_id,
    h.name AS hospital_name,
    h.short_name AS hospital_short_name,
    h.level AS hospital_level,
    h.address AS hospital_address
FROM schedules s
JOIN doctors d ON s.doctor_id = d.id
JOIN departments dp ON s.department_id = dp.id
JOIN hospitals h ON s.hospital_id = h.id
WHERE d.status = 'active' 
AND dp.status = 'active' 
AND h.status = 'active';

-- 预约详情视图
CREATE OR REPLACE VIEW v_appointment_details AS
SELECT 
    a.id,
    a.appointment_no,
    a.patient_id,
    a.appointment_date,
    a.time_period,
    a.appointment_time,
    a.queue_number,
    a.patient_name,
    a.patient_phone,
    a.patient_id_card,
    a.patient_gender,
    a.patient_age,
    a.consultation_fee,
    a.service_fee,
    a.total_fee,
    a.payment_status,
    a.payment_method,
    a.payment_time,
    a.status,
    a.check_in_time,
    a.cancel_time,
    a.cancel_reason,
    a.is_reviewed,
    a.remark,
    a.source,
    a.created_at,
    d.id AS doctor_id,
    d.name AS doctor_name,
    d.title AS doctor_title,
    d.avatar_url AS doctor_avatar,
    dp.id AS department_id,
    dp.name AS department_name,
    dp.location AS department_location,
    h.id AS hospital_id,
    h.name AS hospital_name,
    h.short_name AS hospital_short_name,
    h.address AS hospital_address,
    h.phone AS hospital_phone,
    s.location AS visit_location,
    s.room_number,
    s.start_time,
    s.end_time
FROM appointments a
JOIN doctors d ON a.doctor_id = d.id
JOIN departments dp ON a.department_id = dp.id
JOIN hospitals h ON a.hospital_id = h.id
JOIN schedules s ON a.schedule_id = s.id;

-- 医院统计视图
CREATE OR REPLACE VIEW v_hospital_stats AS
SELECT 
    h.id,
    h.name,
    h.short_name,
    h.level,
    h.type,
    h.city,
    h.rating,
    h.rating_count,
    h.appointment_count,
    h.is_recommended,
    h.is_hot,
    COUNT(DISTINCT dp.id) FILTER (WHERE dp.status = 'active') AS department_count,
    COUNT(DISTINCT d.id) FILTER (WHERE d.status = 'active') AS doctor_count,
    COUNT(DISTINCT d.id) FILTER (WHERE d.status = 'active' AND d.is_expert = TRUE) AS expert_count
FROM hospitals h
LEFT JOIN departments dp ON h.id = dp.hospital_id
LEFT JOIN doctors d ON h.id = d.hospital_id
WHERE h.status = 'active'
GROUP BY h.id;

-- 医生统计视图
CREATE OR REPLACE VIEW v_doctor_stats AS
SELECT 
    d.id,
    d.name,
    d.avatar_url,
    d.title,
    d.specialty,
    d.is_expert,
    d.rating,
    d.rating_count,
    d.appointment_count,
    d.good_review_rate,
    d.consultation_fee,
    d.expert_fee,
    h.id AS hospital_id,
    h.name AS hospital_name,
    h.short_name AS hospital_short_name,
    dp.id AS department_id,
    dp.name AS department_name
FROM doctors d
JOIN hospitals h ON d.hospital_id = h.id
JOIN departments dp ON d.department_id = dp.id
WHERE d.status = 'active' 
AND h.status = 'active'
AND dp.status = 'active';

-- 可预约排班视图
CREATE OR REPLACE VIEW v_available_schedules AS
SELECT 
    s.*,
    d.name AS doctor_name,
    d.title AS doctor_title,
    d.avatar_url AS doctor_avatar,
    d.is_expert,
    d.rating AS doctor_rating,
    dp.name AS department_name,
    h.name AS hospital_name,
    h.short_name AS hospital_short_name
FROM schedules s
JOIN doctors d ON s.doctor_id = d.id
JOIN departments dp ON s.department_id = dp.id
JOIN hospitals h ON s.hospital_id = h.id
WHERE s.status = 'available'
AND s.remaining_appointments > 0
AND s.schedule_date >= CURRENT_DATE
AND d.status = 'active'
AND dp.status = 'active'
AND h.status = 'active';

-- ========================================
-- 插入初始数据
-- ========================================

-- 管理员（密码: Admin@123，使用 bcrypt 加密）
INSERT INTO admins (username, password_hash, name, role) VALUES
('admin', '$2b$10$EixZaYVK1fsbw1ZfbX3OXePaWxn96p36WQoeG6Lruj3vjPGga31lW', '系统管理员', 'super_admin');

-- 医生职称
INSERT INTO doctor_titles (name, level, sort_order) VALUES
('主任医师', 7, 1),
('副主任医师', 6, 2),
('主治医师', 5, 3),
('住院医师', 4, 4),
('医师', 3, 5),
('医士', 2, 6),
('实习医师', 1, 7);

-- 科室分类
INSERT INTO department_categories (id, name, code, icon_url, color, sort_order) VALUES
('c0000001-0000-0000-0000-000000000001', '内科', 'NK', '/icons/neike.png', '#3B82F6', 1),
('c0000001-0000-0000-0000-000000000002', '外科', 'WK', '/icons/waike.png', '#EF4444', 2),
('c0000001-0000-0000-0000-000000000003', '妇产科', 'FCK', '/icons/fuke.png', '#EC4899', 3),
('c0000001-0000-0000-0000-000000000004', '儿科', 'EK', '/icons/erke.png', '#F59E0B', 4),
('c0000001-0000-0000-0000-000000000005', '眼科', 'YK', '/icons/yanke.png', '#10B981', 5),
('c0000001-0000-0000-0000-000000000006', '口腔科', 'KQK', '/icons/kouqiang.png', '#6366F1', 6),
('c0000001-0000-0000-0000-000000000007', '皮肤科', 'PFK', '/icons/pifu.png', '#8B5CF6', 7),
('c0000001-0000-0000-0000-000000000008', '中医科', 'ZYK', '/icons/zhongyi.png', '#84CC16', 8),
('c0000001-0000-0000-0000-000000000009', '骨科', 'GK', '/icons/guke.png', '#06B6D4', 9),
('c0000001-0000-0000-0000-000000000010', '神经科', 'SJK', '/icons/shenjing.png', '#F97316', 10);

-- 医生标签
INSERT INTO doctor_tags (id, name, color, sort_order) VALUES
('t0000001-0000-0000-0000-000000000001', '态度好', '#10B981', 1),
('t0000001-0000-0000-0000-000000000002', '医术精湛', '#3B82F6', 2),
('t0000001-0000-0000-0000-000000000003', '耐心细致', '#F59E0B', 3),
('t0000001-0000-0000-0000-000000000004', '经验丰富', '#6366F1', 4),
('t0000001-0000-0000-0000-000000000005', '讲解清楚', '#EC4899', 5);

-- 医院数据
INSERT INTO hospitals (id, name, short_name, code, level, type, nature, province, city, district, address, phone, emergency_phone, introduction, feature, logo_url, is_medical_insurance, bed_count, established_year, rating, is_recommended, is_hot) VALUES
('h0000001-0000-0000-0000-000000000001', '北京协和医院', '协和医院', 'PUMCH', '三级甲等', '综合医院', '公立', '北京市', '北京', '东城区', '北京市东城区帅府园1号', '010-69156114', '010-69155833', 
 '北京协和医院是集医疗、教学、科研于一体的现代化综合三级甲等医院，是国家卫生健康委指定的全国疑难重症诊治指导中心。医院学科齐全、技术力量雄厚、特色专科突出，在国内外享有盛誉。',
 '疑难重症诊治、多学科综合诊疗、器官移植、微创手术',
 '/images/hospitals/xiehe.png', TRUE, 2000, 1921, 4.9, TRUE, TRUE),
 
('h0000001-0000-0000-0000-000000000002', '北京大学第一医院', '北大医院', 'PKUFH', '三级甲等', '综合医院', '公立', '北京市', '北京', '西城区', '北京市西城区西什库大街8号', '010-83572211', '010-66551122',
 '北京大学第一医院创建于1915年，是我国最早创办的国立医院，也是国内首批建立的临床医学院之一。',
 '泌尿外科、心血管内科、神经内科、眼科、皮肤科',
 '/images/hospitals/beida1.png', TRUE, 1600, 1915, 4.8, TRUE, TRUE),
 
('h0000001-0000-0000-0000-000000000003', '中国人民解放军总医院', '301医院', 'PLAGH', '三级甲等', '综合医院', '公立', '北京市', '北京', '海淀区', '北京市海淀区复兴路28号', '010-66887329', '010-66939114',
 '中国人民解放军总医院（301医院）创建于1953年，是集医疗、保健、教学、科研于一体的大型现代化综合性医院。',
 '心血管病、神经外科、骨科、耳鼻喉头颈外科、老年医学',
 '/images/hospitals/301.png', TRUE, 4000, 1953, 4.9, TRUE, TRUE),
 
('h0000001-0000-0000-0000-000000000004', '上海交通大学医学院附属瑞金医院', '瑞金医院', 'RJHOSP', '三级甲等', '综合医院', '公立', '上海市', '上海', '黄浦区', '上海市黄浦区瑞金二路197号', '021-64370045', '021-64370045',
 '上海交通大学医学院附属瑞金医院创建于1907年，是一所集医疗、教学、科研为一体的三级甲等综合性医院。',
 '血液病、内分泌代谢病、消化系统疾病、心血管疾病、微创手术',
 '/images/hospitals/ruijin.png', TRUE, 1900, 1907, 4.8, TRUE, FALSE);

-- 科室数据
INSERT INTO departments (id, hospital_id, category_id, name, code, introduction, location, floor, phone, is_appointment, is_hot) VALUES
-- 协和医院科室
('d0000001-0000-0000-0000-000000000001', 'h0000001-0000-0000-0000-000000000001', 'c0000001-0000-0000-0000-000000000001', '心内科', 'XNK', '心血管内科诊疗中心，拥有国内领先的心脏介入诊疗技术', '门诊楼', '3层', '010-69156699', TRUE, TRUE),
('d0000001-0000-0000-0000-000000000002', 'h0000001-0000-0000-0000-000000000001', 'c0000001-0000-0000-0000-000000000001', '神经内科', 'SJNK', '神经系统疾病诊疗，包括脑血管病、癫痫、帕金森等', '门诊楼', '4层', '010-69156700', TRUE, TRUE),
('d0000001-0000-0000-0000-000000000003', 'h0000001-0000-0000-0000-000000000001', 'c0000001-0000-0000-0000-000000000001', '消化内科', 'XHNK', '消化系统疾病诊疗，包括胃肠、肝胆疾病等', '门诊楼', '3层', '010-69156701', TRUE, FALSE),
('d0000001-0000-0000-0000-000000000004', 'h0000001-0000-0000-0000-000000000001', 'c0000001-0000-0000-0000-000000000002', '普通外科', 'PTWK', '普通外科手术，包括肝胆、胃肠、甲乳等', '门诊楼', '2层', '010-69156702', TRUE, FALSE),
('d0000001-0000-0000-0000-000000000005', 'h0000001-0000-0000-0000-000000000001', 'c0000001-0000-0000-0000-000000000009', '骨科', 'GK', '骨骼及关节疾病诊疗，包括脊柱、关节、创伤等', '门诊楼', '2层', '010-69156703', TRUE, TRUE),
-- 北大医院科室
('d0000001-0000-0000-0000-000000000006', 'h0000001-0000-0000-0000-000000000002', 'c0000001-0000-0000-0000-000000000001', '心血管内科', 'XXGNK', '心血管疾病综合诊疗', '门诊楼', '3层', '010-83575066', TRUE, TRUE),
('d0000001-0000-0000-0000-000000000007', 'h0000001-0000-0000-0000-000000000002', 'c0000001-0000-0000-0000-000000000005', '眼科', 'YK', '眼科疾病诊疗，包括白内障、青光眼、眼底病等', '门诊楼', '5层', '010-83575067', TRUE, TRUE),
('d0000001-0000-0000-0000-000000000008', 'h0000001-0000-0000-0000-000000000002', 'c0000001-0000-0000-0000-000000000007', '皮肤性病科', 'PFXBK', '皮肤病、性传播疾病诊疗', '门诊楼', '4层', '010-83575068', TRUE, FALSE),
-- 301医院科室
('d0000001-0000-0000-0000-000000000009', 'h0000001-0000-0000-0000-000000000003', 'c0000001-0000-0000-0000-000000000009', '骨科', 'GK', '军队骨科医学中心，专业处理各类骨科疾病', '门诊楼', '2层', '010-66939456', TRUE, TRUE),
('d0000001-0000-0000-0000-000000000010', 'h0000001-0000-0000-0000-000000000003', 'c0000001-0000-0000-0000-000000000010', '神经外科', 'SJWK', '神经外科手术，包括脑肿瘤、脑血管病等', '住院楼', '6层', '010-66939457', TRUE, TRUE);

-- 医生数据
INSERT INTO doctors (id, hospital_id, department_id, employee_no, name, gender, avatar_url, title_id, title, specialty, introduction, education, degree, experience_years, consultation_fee, expert_fee, is_expert, rating, appointment_count, good_review_rate) VALUES
-- 协和医院医生
('dr000001-0000-0000-0000-000000000001', 'h0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000001', 'XH001', '张明华', '男', '/images/doctors/zhang.jpg', 1, '主任医师', '冠心病、高血压、心律失常、心力衰竭', '从事心血管内科临床工作30余年，在冠心病介入治疗、心律失常诊治方面有丰富经验。', '北京协和医学院', '博士', 30, 100.00, 300.00, TRUE, 4.9, 15680, 98.5),
('dr000001-0000-0000-0000-000000000002', 'h0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000001', 'XH002', '李婷', '女', '/images/doctors/liting.jpg', 2, '副主任医师', '心肌病、心力衰竭、高血压', '毕业于北京协和医学院，从事心内科工作15年。擅长心力衰竭、心肌病的诊治。', '北京协和医学院', '博士', 15, 50.00, NULL, FALSE, 4.8, 8920, 97.2),
('dr000001-0000-0000-0000-000000000003', 'h0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000002', 'XH003', '王建国', '男', '/images/doctors/wangjg.jpg', 1, '主任医师', '脑血管病、帕金森病、癫痫、头痛', '神经内科专家，从事神经内科临床工作25年。', '北京大学医学部', '博士', 25, 80.00, 280.00, TRUE, 4.7, 12350, 96.8),
('dr000001-0000-0000-0000-000000000004', 'h0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000003', 'XH004', '赵敏', '女', '/images/doctors/zhaomin.jpg', 2, '副主任医师', '胃肠疾病、肝病、内镜诊疗', '从事消化内科工作18年，擅长消化内镜诊疗。', '中国医科大学', '硕士', 18, 60.00, NULL, FALSE, 4.6, 9560, 95.4),
('dr000001-0000-0000-0000-000000000005', 'h0000001-0000-0000-0000-000000000001', 'd0000001-0000-0000-0000-000000000005', 'XH005', '陈伟', '男', '/images/doctors/chenwei.jpg', 1, '主任医师', '关节置换、脊柱外科、运动损伤', '骨科专家，擅长髋膝关节置换手术、脊柱退行性疾病治疗。', '北京大学医学部', '博士', 22, 90.00, 320.00, TRUE, 4.8, 11200, 97.8),
-- 北大医院医生（续）
('dr000001-0000-0000-0000-000000000006', 'h0000001-0000-0000-0000-000000000002', 'd0000001-0000-0000-0000-000000000006', 'BD001', '刘芳', '女', '/images/doctors/liufang.jpg', 1, '主任医师', '冠心病、心脏起搏器植入、心房颤动', '心内科专家，擅长冠心病介入治疗、心脏起搏器植入、心房颤动射频消融。从医28年。', '北京大学医学部', '博士', 28, 100.00, 350.00, TRUE, 4.9, 18900, 99.1),
('dr000001-0000-0000-0000-000000000007', 'h0000001-0000-0000-0000-000000000002', 'd0000001-0000-0000-0000-000000000007', 'BD002', '孙强', '男', '/images/doctors/sunqiang.jpg', 2, '副主任医师', '白内障、青光眼、眼底病', '眼科专家，擅长白内障超声乳化手术、青光眼诊治。', '首都医科大学', '博士', 16, 60.00, NULL, FALSE, 4.7, 7650, 96.5),
-- 301医院医生
('dr000001-0000-0000-0000-000000000008', 'h0000001-0000-0000-0000-000000000003', 'd0000001-0000-0000-0000-000000000009', '301001', '周军', '男', '/images/doctors/zhoujun.jpg', 1, '主任医师', '关节外科、脊柱外科、骨肿瘤', '军队骨科专家，从事骨科临床工作32年。', '解放军医学院', '博士', 32, 120.00, 400.00, TRUE, 4.9, 20100, 98.9),
('dr000001-0000-0000-0000-000000000009', 'h0000001-0000-0000-0000-000000000003', 'd0000001-0000-0000-0000-000000000010', '301002', '吴磊', '男', '/images/doctors/wulei.jpg', 1, '主任医师', '脑肿瘤、脑血管病、功能神经外科', '神经外科专家，擅长颅脑肿瘤切除、脑血管病介入治疗。', '解放军医学院', '博士', 26, 100.00, 380.00, TRUE, 4.8, 14500, 97.6);

-- 医生标签关联
INSERT INTO doctor_tag_relations (doctor_id, tag_id) VALUES
('dr000001-0000-0000-0000-000000000001', 't0000001-0000-0000-0000-000000000002'),
('dr000001-0000-0000-0000-000000000001', 't0000001-0000-0000-0000-000000000004'),
('dr000001-0000-0000-0000-000000000002', 't0000001-0000-0000-0000-000000000001'),
('dr000001-0000-0000-0000-000000000002', 't0000001-0000-0000-0000-000000000003'),
('dr000001-0000-0000-0000-000000000003', 't0000001-0000-0000-0000-000000000002'),
('dr000001-0000-0000-0000-000000000005', 't0000001-0000-0000-0000-000000000002'),
('dr000001-0000-0000-0000-000000000005', 't0000001-0000-0000-0000-000000000004'),
('dr000001-0000-0000-0000-000000000006', 't0000001-0000-0000-0000-000000000001'),
('dr000001-0000-0000-0000-000000000006', 't0000001-0000-0000-0000-000000000002'),
('dr000001-0000-0000-0000-000000000008', 't0000001-0000-0000-0000-000000000002'),
('dr000001-0000-0000-0000-000000000008', 't0000001-0000-0000-0000-000000000004');

-- 排班规则
INSERT INTO schedule_rules (doctor_id, day_of_week, time_period, start_time, end_time, location, room_number, max_appointments, consultation_fee, is_expert_clinic) VALUES
-- 张明华
('dr000001-0000-0000-0000-000000000001', 1, 'morning', '08:00', '12:00', '门诊楼3层', '301', 20, 300.00, TRUE),
('dr000001-0000-0000-0000-000000000001', 3, 'morning', '08:00', '12:00', '门诊楼3层', '302', 30, 100.00, FALSE),
('dr000001-0000-0000-0000-000000000001', 5, 'afternoon', '14:00', '17:30', '门诊楼3层', '302', 25, 100.00, FALSE),
-- 李婷
('dr000001-0000-0000-0000-000000000002', 2, 'morning', '08:00', '12:00', '门诊楼3层', '305', 30, 50.00, FALSE),
('dr000001-0000-0000-0000-000000000002', 4, 'afternoon', '14:00', '17:30', '门诊楼3层', '305', 30, 50.00, FALSE),
-- 王建国
('dr000001-0000-0000-0000-000000000003', 1, 'afternoon', '14:00', '17:30', '门诊楼4层', '401', 15, 280.00, TRUE),
('dr000001-0000-0000-0000-000000000003', 3, 'afternoon', '14:00', '17:30', '门诊楼4层', '402', 25, 80.00, FALSE),
-- 陈伟
('dr000001-0000-0000-0000-000000000005', 2, 'morning', '08:00', '12:00', '门诊楼2层', '201', 15, 320.00, TRUE),
('dr000001-0000-0000-0000-000000000005', 4, 'morning', '08:00', '12:00', '门诊楼2层', '202', 25, 90.00, FALSE),
-- 刘芳
('dr000001-0000-0000-0000-000000000006', 1, 'morning', '08:00', '12:00', '门诊楼3层', '311', 20, 350.00, TRUE),
('dr000001-0000-0000-0000-000000000006', 3, 'morning', '08:00', '12:00', '门诊楼3层', '312', 25, 100.00, FALSE),
-- 周军
('dr000001-0000-0000-0000-000000000008', 2, 'morning', '08:00', '12:00', '门诊楼2层', '211', 15, 400.00, TRUE),
('dr000001-0000-0000-0000-000000000008', 5, 'morning', '08:00', '12:00', '门诊楼2层', '212', 20, 120.00, FALSE);

-- 生成未来14天的排班
SELECT generate_schedules(CURRENT_DATE + 1, CURRENT_DATE + 14);

-- 测试患者账号（密码: 123456）
INSERT INTO patients (id, phone, password_hash, name, id_card, gender, birth_date, is_verified, status) VALUES
('p0000001-0000-0000-0000-000000000001', '13800138000', '$2b$10$EixZaYVK1fsbw1ZfbX3OXePaWxn96p36WQoeG6Lruj3vjPGga31lW', '张三', '110101199001011234', '男', '1990-01-01', TRUE, 'active'),
('p0000001-0000-0000-0000-000000000002', '13900139000', '$2b$10$EixZaYVK1fsbw1ZfbX3OXePaWxn96p36WQoeG6Lruj3vjPGga31lW', '李四', '110101198505051234', '女', '1985-05-05', TRUE, 'active');

-- 就诊人信息
INSERT INTO patient_profiles (id, patient_id, name, id_card, phone, gender, birth_date, relationship, medical_insurance_type, is_default) VALUES
('pp000001-0000-0000-0000-000000000001', 'p0000001-0000-0000-0000-000000000001', '张三', '110101199001011234', '13800138000', '男', '1990-01-01', '本人', '城镇职工', TRUE),
('pp000001-0000-0000-0000-000000000002', 'p0000001-0000-0000-0000-000000000001', '张老太', '110101194502021234', '13800138001', '女', '1945-02-02', '父母', '城乡居民', FALSE),
('pp000001-0000-0000-0000-000000000003', 'p0000001-0000-0000-0000-000000000002', '李四', '110101198505051234', '13900139000', '女', '1985-05-05', '本人', '城镇职工', TRUE);

-- 消息模板
INSERT INTO message_templates (code, name, type, category, title_template, content_template, variables) VALUES
('APPOINTMENT_SUCCESS', '预约成功通知', 'sms', 'appointment', '预约成功', '您已成功预约{hospital_name}{department_name}{doctor_name}医生的门诊，就诊日期：{appointment_date}，时间段：{time_period}，请准时就诊。', '["hospital_name", "department_name", "doctor_name", "appointment_date", "time_period"]'),
('APPOINTMENT_REMINDER', '就诊提醒', 'push', 'appointment', '就诊提醒', '您预约的{doctor_name}医生门诊将于明天{time_period}进行，请携带身份证和医保卡准时到达。', '["doctor_name", "time_period"]'),
('APPOINTMENT_CANCELLED', '预约取消通知', 'sms', 'appointment', '预约已取消', '您预约的{hospital_name}{doctor_name}医生{appointment_date}的门诊已取消，退款将在3个工作日内原路返回。', '["hospital_name", "doctor_name", "appointment_date"]'),
('PAYMENT_SUCCESS', '支付成功通知', 'push', 'payment', '支付成功', '您已成功支付{amount}元，订单号：{order_no}。', '["amount", "order_no"]'),
('CALL_NUMBER', '叫号通知', 'push', 'appointment', '叫号提醒', '请{queue_number}号{patient_name}到{room_number}就诊。', '["queue_number", "patient_name", "room_number"]');

-- 系统配置
INSERT INTO system_configs (config_key, config_value, value_type, category, description, is_public) VALUES
('appointment_advance_days', '14', 'number', 'appointment', '可提前预约天数', TRUE),
('appointment_cancel_hours', '2', 'number', 'appointment', '预约取消截止时间（就诊前小时数）', TRUE),
('payment_timeout_minutes', '30', 'number', 'payment', '支付超时时间（分钟）', TRUE),
('check_in_advance_minutes', '60', 'number', 'appointment', '可提前签到时间（分钟）', TRUE),
('check_in_late_minutes', '30', 'number', 'appointment', '签到迟到允许时间（分钟）', TRUE),
('sms_enabled', 'true', 'boolean', 'notification', '是否启用短信通知', FALSE),
('push_enabled', 'true', 'boolean', 'notification', '是否启用推送通知', FALSE),
('review_days', '7', 'number', 'review', '就诊后可评价天数', TRUE),
('refund_auto_days', '1', 'number', 'payment', '取消后自动退款天数', FALSE),
('contact_phone', '400-800-1234', 'string', 'system', '客服电话', TRUE),
('service_agreement_url', '/agreement/service', 'string', 'system', '服务协议地址', TRUE),
('privacy_policy_url', '/agreement/privacy', 'string', 'system', '隐私政策地址', TRUE);

-- 字典类型
INSERT INTO dict_types (code, name, description, is_system) VALUES
('appointment_status', '预约状态', '预约单状态枚举', TRUE),
('payment_status', '支付状态', '支付状态枚举', TRUE),
('payment_method', '支付方式', '支付方式枚举', TRUE),
('doctor_title', '医生职称', '医生职称枚举', TRUE),
('hospital_level', '医院等级', '医院等级枚举', TRUE),
('time_period', '就诊时段', '就诊时段枚举', TRUE);

-- 字典数据
INSERT INTO dict_data (type_id, label, value, sort_order) 
SELECT dt.id, v.label, v.value, v.sort_order
FROM dict_types dt
CROSS JOIN (VALUES
    ('appointment_status', '待支付', 'pending', 1),
    ('appointment_status', '已确认', 'confirmed', 2),
    ('appointment_status', '已签到', 'checked_in', 3),
    ('appointment_status', '叫号中', 'calling', 4),
    ('appointment_status', '就诊中', 'in_progress', 5),
    ('appointment_status', '已完成', 'completed', 6),
    ('appointment_status', '已取消', 'cancelled', 7),
    ('appointment_status', '已爽约', 'missed', 8),
    ('payment_status', '未支付', 'unpaid', 1),
    ('payment_status', '支付中', 'paying', 2),
    ('payment_status', '已支付', 'paid', 3),
    ('payment_status', '退款中', 'refunding', 4),
    ('payment_status', '已退款', 'refunded', 5),
    ('payment_method', '微信支付', 'wechat', 1),
    ('payment_method', '支付宝', 'alipay', 2),
    ('payment_method', '银联支付', 'unionpay', 3),
    ('payment_method', '医保支付', 'medical_insurance', 4),
    ('time_period', '上午', 'morning', 1),
    ('time_period', '下午', 'afternoon', 2),
    ('time_period', '晚上', 'evening', 3)
) AS v(type_code, label, value, sort_order)
WHERE dt.code = v.type_code;

-- Banner
INSERT INTO banners (title, image_url, link_type, link_url, position, sort_order, status) VALUES
('专家在线问诊', '/images/banners/online-consult.jpg', 'url', '/online-consult', 'home', 1, 'active'),
('新用户专享优惠', '/images/banners/new-user.jpg', 'url', '/activity/new-user', 'home', 2, 'active'),
('体检套餐预约', '/images/banners/health-check.jpg', 'url', '/health-check', 'home', 3, 'active');

-- 热门搜索
INSERT INTO hot_searches (keyword, search_count, is_recommended, sort_order) VALUES
('协和医院', 15680, TRUE, 1),
('心内科', 12350, TRUE, 2),
('张明华', 8900, TRUE, 3),
('骨科', 7650, TRUE, 4),
('神经内科', 6540, TRUE, 5),
('眼科', 5430, FALSE, 6),
('皮肤科', 4320, FALSE, 7);

-- ========================================
-- 添加表注释
-- ========================================
COMMENT ON TABLE patients IS '患者用户表';
COMMENT ON TABLE patient_profiles IS '就诊人信息表';
COMMENT ON TABLE admins IS '管理员表';
COMMENT ON TABLE hospitals IS '医院信息表';
COMMENT ON TABLE department_categories IS '科室分类表';
COMMENT ON TABLE departments IS '科室信息表';
COMMENT ON TABLE doctors IS '医生信息表';
COMMENT ON TABLE doctor_titles IS '医生职称表';
COMMENT ON TABLE doctor_tags IS '医生标签表';
COMMENT ON TABLE schedule_rules IS '排班规则表';
COMMENT ON TABLE schedules IS '医生排班表';
COMMENT ON TABLE schedule_slots IS '号源时段表';
COMMENT ON TABLE appointments IS '预约挂号表';
COMMENT ON TABLE check_in_records IS '签到记录表';
COMMENT ON TABLE call_records IS '叫号记录表';
COMMENT ON TABLE payment_orders IS '支付订单表';
COMMENT ON TABLE refund_records IS '退款记录表';
COMMENT ON TABLE medical_records IS '就诊记录表';
COMMENT ON TABLE prescriptions IS '处方表';
COMMENT ON TABLE reviews IS '评价表';
COMMENT ON TABLE review_likes IS '评价点赞表';
COMMENT ON TABLE messages IS '消息通知表';
COMMENT ON TABLE message_templates IS '消息模板表';
COMMENT ON TABLE sms_records IS '短信发送记录表';
COMMENT ON TABLE push_records IS '推送记录表';
COMMENT ON TABLE system_configs IS '系统配置表';
COMMENT ON TABLE dict_types IS '字典类型表';
COMMENT ON TABLE dict_data IS '字典数据表';
COMMENT ON TABLE operation_logs IS '操作日志表';
COMMENT ON TABLE login_logs IS '登录日志表';
COMMENT ON TABLE scheduled_jobs IS '定时任务表';
COMMENT ON TABLE favorites IS '收藏表';
COMMENT ON TABLE view_histories IS '浏览历史表';
COMMENT ON TABLE hot_searches IS '热门搜索表';
COMMENT ON TABLE search_histories IS '搜索历史表';
COMMENT ON TABLE banners IS 'Banner轮播图表';
COMMENT ON TABLE regions IS '地区表';
COMMENT ON TABLE verification_codes IS '验证码记录表';

-- ========================================
-- 完成提示
-- ========================================
DO $$
DECLARE
    v_table_count INTEGER;
    v_view_count INTEGER;
    v_function_count INTEGER;
    v_index_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_table_count FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE';
    SELECT COUNT(*) INTO v_view_count FROM information_schema.views WHERE table_schema = 'public';
    SELECT COUNT(*) INTO v_function_count FROM information_schema.routines WHERE routine_schema = 'public' AND routine_type = 'FUNCTION';
    SELECT COUNT(*) INTO v_index_count FROM pg_indexes WHERE schemaname = 'public';
    
    RAISE NOTICE '';
    RAISE NOTICE '========================================';
    RAISE NOTICE '✅ 医院预约挂号系统数据库初始化完成！';
    RAISE NOTICE '========================================';
    RAISE NOTICE '📊 已创建表：%', v_table_count;
    RAISE NOTICE '👁  已创建视图：%', v_view_count;
    RAISE NOTICE '🔧 已创建函数：%', v_function_count;
    RAISE NOTICE '📋 已创建索引：%', v_index_count;
    RAISE NOTICE '========================================';
    RAISE NOTICE '';
    RAISE NOTICE '🔑 测试账号信息：';
    RAISE NOTICE '   管理员：admin / Admin@123';
    RAISE NOTICE '   患者1：13800138000 / 123456';
    RAISE NOTICE '   患者2：13900139000 / 123456';
    RAISE NOTICE '========================================';
END $$;

