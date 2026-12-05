CREATE TABLE user (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(100) NOT NULL UNIQUE,
    age INT,
    email VARCHAR(200),
    phone VARCHAR(30),
    password VARCHAR(255) NOT NULL,
    -- Mapper-level unit tests intentionally omit role; production registration
    -- always supplies it and the production schema keeps it NOT NULL.
    role VARCHAR(20) DEFAULT 'user',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_login_at TIMESTAMP NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'active'
);

CREATE TABLE brand_style_profile (
    id BIGINT PRIMARY KEY,
    name VARCHAR(120) NOT NULL,
    description VARCHAR(500),
    base_prompt VARCHAR(2000),
    negative_prompt VARCHAR(2000),
    palette VARCHAR(500),
    cultural_guardrails VARCHAR(2000),
    enabled TINYINT NOT NULL DEFAULT 1
);

INSERT INTO brand_style_profile (
    id, name, base_prompt, negative_prompt, cultural_guardrails, enabled
) VALUES (
    1, '测试风格', 'premium cultural creative product', 'low quality, watermark',
    'use only original and authorized cultural elements', 1
);

CREATE TABLE digital_asset (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    asset_no VARCHAR(80) NOT NULL UNIQUE,
    title VARCHAR(200) NOT NULL,
    asset_type VARCHAR(30) NOT NULL,
    source_type VARCHAR(30),
    file_url VARCHAR(1000),
    preview_url VARCHAR(1000),
    prompt CLOB,
    negative_prompt CLOB,
    style_id BIGINT,
    version_no INT NOT NULL DEFAULT 1,
    parent_asset_id BIGINT,
    format VARCHAR(30),
    tags VARCHAR(1000),
    metadata_json CLOB,
    status VARCHAR(30),
    created_by BIGINT,
    created_at TIMESTAMP NULL,
    updated_at TIMESTAMP NULL
);

CREATE TABLE creative_multiview_bundle (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    bundle_no VARCHAR(80) NOT NULL UNIQUE,
    user_id BIGINT NOT NULL,
    input_asset_id BIGINT,
    simulation_asset_id BIGINT,
    product_key VARCHAR(120),
    product_name VARCHAR(180),
    material VARCHAR(180),
    product_size VARCHAR(120),
    view_count INT NOT NULL DEFAULT 3,
    status VARCHAR(30) NOT NULL DEFAULT 'draft',
    purpose VARCHAR(30),
    museum_id VARCHAR(80),
    museum_name VARCHAR(200),
    campaign_key VARCHAR(100),
    note VARCHAR(1200),
    review_comment VARCHAR(1200),
    reviewed_by VARCHAR(80),
    reviewed_at TIMESTAMP,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE creative_multiview_bundle_item (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    bundle_id BIGINT NOT NULL,
    view_key VARCHAR(20) NOT NULL,
    asset_id BIGINT NOT NULL,
    label VARCHAR(40) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE channel_directory (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    channel_code VARCHAR(120) NOT NULL UNIQUE,
    name VARCHAR(200) NOT NULL,
    province VARCHAR(80),
    city VARCHAR(80),
    district VARCHAR(80),
    channel_type VARCHAR(30) NOT NULL,
    source_type VARCHAR(50),
    cooperation_status VARCHAR(50),
    notes VARCHAR(1000),
    enabled TINYINT NOT NULL DEFAULT 1
);

CREATE TABLE consumer_campaign_reward (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    participation_no VARCHAR(80) NOT NULL UNIQUE,
    user_id BIGINT NOT NULL,
    campaign_key VARCHAR(80) NOT NULL,
    asset_id BIGINT NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'pending_review',
    reward_amount DECIMAL(12,2) NOT NULL,
    credit_transaction_id BIGINT NULL,
    reviewed_by VARCHAR(80),
    reviewed_at TIMESTAMP NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (user_id, campaign_key),
    UNIQUE (asset_id)
);

CREATE TABLE ai_generation_job (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    job_no VARCHAR(80) NOT NULL UNIQUE,
    job_type VARCHAR(30) NOT NULL,
    provider VARCHAR(50) NOT NULL,
    model_name VARCHAR(120),
    style_id BIGINT,
    input_asset_id BIGINT,
    output_asset_id BIGINT,
    product_key VARCHAR(80),
    product_name VARCHAR(160),
    product_material VARCHAR(500),
    prompt CLOB,
    negative_prompt CLOB,
    status VARCHAR(30) NOT NULL,
    progress INT NOT NULL DEFAULT 0,
    attempt_count INT NOT NULL DEFAULT 0,
    error_message CLOB,
    export_formats VARCHAR(120),
    request_payload_json JSON,
    result_payload_json JSON,
    external_task_id VARCHAR(160),
    created_by BIGINT,
    credit_transaction_id BIGINT,
    started_at TIMESTAMP,
    finished_at TIMESTAMP,
    created_at TIMESTAMP NULL,
    updated_at TIMESTAMP NULL
);

CREATE TABLE consumer_credit_account (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL UNIQUE,
    balance DECIMAL(12,2) NOT NULL DEFAULT 0,
    frozen_balance DECIMAL(12,2) NOT NULL DEFAULT 0,
    total_recharged DECIMAL(12,2) NOT NULL DEFAULT 0,
    total_consumed DECIMAL(12,2) NOT NULL DEFAULT 0,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_credit_transaction (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    transaction_no VARCHAR(80) NOT NULL UNIQUE,
    user_id BIGINT NOT NULL,
    job_id BIGINT,
    asset_id BIGINT,
    biz_type VARCHAR(50) NOT NULL,
    amount DECIMAL(12,2) NOT NULL,
    direction VARCHAR(30) NOT NULL,
    status VARCHAR(30) NOT NULL,
    balance_before DECIMAL(12,2),
    balance_after DECIMAL(12,2),
    remark VARCHAR(2000),
    operator VARCHAR(100),
    expires_at TIMESTAMP NULL,
    expired TINYINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP NULL
);

CREATE TABLE consumer_points_invite_code (
    user_id BIGINT NOT NULL PRIMARY KEY,
    invite_code VARCHAR(16) NOT NULL UNIQUE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_points_invite_record (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    inviter_id BIGINT NOT NULL,
    invitee_id BIGINT NOT NULL UNIQUE,
    invite_code VARCHAR(16) NOT NULL,
    inviter_points INT NOT NULL DEFAULT 80,
    invitee_points INT NOT NULL DEFAULT 200,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_points_usage_daily (
    user_id BIGINT NOT NULL,
    stat_date DATE NOT NULL,
    active_seconds INT NOT NULL DEFAULT 0,
    awarded_points INT NOT NULL DEFAULT 0,
    last_heartbeat_at TIMESTAMP NULL,
    PRIMARY KEY (user_id, stat_date)
);

CREATE TABLE consumer_points_share_claim (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    claim_date DATE NOT NULL,
    channel VARCHAR(20) NOT NULL DEFAULT 'timeline',
    points INT NOT NULL DEFAULT 80,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_invite_cash_account (
    user_id BIGINT NOT NULL PRIMARY KEY,
    balance DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    total_earned DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    total_withdrawn DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    task_count INT NOT NULL DEFAULT 0,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_invite_cash_ledger (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    inviter_id BIGINT NOT NULL,
    invitee_id BIGINT NOT NULL,
    order_no VARCHAR(80),
    order_amount DECIMAL(12,2) NOT NULL,
    commission DECIMAL(12,2) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_invite_withdrawal (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    amount DECIMAL(12,2) NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'pending',
    reviewed_by VARCHAR(80),
    reviewed_at TIMESTAMP NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE user_deletion_record (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    identifier VARCHAR(255) NOT NULL,
    identifier_type VARCHAR(20) NOT NULL,
    deleted_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_points_checkin (
    user_id BIGINT NOT NULL PRIMARY KEY,
    last_checkin_date DATE NULL,
    streak_days INT NOT NULL DEFAULT 0,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_points_red_packet_event (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    event_date DATE NOT NULL,
    event_slot VARCHAR(8) NOT NULL,
    packet_limit INT NOT NULL DEFAULT 100,
    points_min INT NOT NULL DEFAULT 2,
    points_max INT NOT NULL DEFAULT 10,
    claimed_count INT NOT NULL DEFAULT 0,
    status VARCHAR(20) NOT NULL DEFAULT 'open',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (event_date, event_slot)
);

CREATE TABLE consumer_points_red_packet_claim (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    event_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    points INT NOT NULL,
    claimed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (event_id, user_id)
);

CREATE TABLE consumer_points_quiz_question (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    category VARCHAR(100) NULL,
    question_text VARCHAR(1000) NOT NULL,
    option_a VARCHAR(500) NOT NULL,
    option_b VARCHAR(500) NOT NULL,
    option_c VARCHAR(500) NOT NULL,
    option_d VARCHAR(500) NOT NULL,
    correct_option CHAR(1) NOT NULL,
    explanation VARCHAR(1000) NULL,
    active TINYINT(1) NOT NULL DEFAULT 1,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_points_quiz_session (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL,
    session_date DATE NOT NULL,
    sequence_no INT NOT NULL,
    current_position INT NOT NULL DEFAULT 0,
    status VARCHAR(20) NOT NULL DEFAULT 'in_progress',
    wrong_retry_after TIMESTAMP NULL,
    credit_transaction_id BIGINT NULL,
    completed_at TIMESTAMP NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (user_id, session_date, sequence_no)
);

CREATE TABLE consumer_points_quiz_session_question (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    session_id BIGINT NOT NULL,
    position_no INT NOT NULL,
    question_id BIGINT NOT NULL,
    solved TINYINT(1) NOT NULL DEFAULT 0,
    UNIQUE (session_id, position_no),
    UNIQUE (session_id, question_id)
);

CREATE TABLE consumer_points_quiz_attempt (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    session_id BIGINT NOT NULL,
    position_no INT NOT NULL,
    selected_option CHAR(1) NOT NULL,
    is_correct TINYINT(1) NOT NULL,
    answered_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_bounty_task (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    campaign_key VARCHAR(80) NOT NULL UNIQUE,
    title VARCHAR(200) NOT NULL,
    brief TEXT NOT NULL,
    deadline DATE NULL,
    reward_amount INT NOT NULL DEFAULT 2000,
    status VARCHAR(20) NOT NULL DEFAULT 'draft',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE consumer_bounty_submission (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    task_id BIGINT NOT NULL,
    user_id BIGINT NOT NULL,
    asset_id BIGINT NOT NULL,
    bundle_id BIGINT NULL,
    view_asset_ids_json VARCHAR(1000) NULL,
    product_name VARCHAR(200) NOT NULL,
    product_category VARCHAR(100) NOT NULL,
    product_features VARCHAR(1000) NOT NULL,
    artifact_prototype VARCHAR(500) NOT NULL,
    product_description TEXT NOT NULL,
    id_card VARCHAR(18) NULL,
    contact_phone VARCHAR(20) NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'pending_review',
    credit_transaction_id BIGINT NULL,
    selected_for_sample TINYINT(1) NOT NULL DEFAULT 0,
    reviewed_by VARCHAR(80) NULL,
    reviewed_at TIMESTAMP NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (task_id, asset_id)
);

CREATE TABLE consumer_bounty_sample_voucher (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    task_id BIGINT NOT NULL,
    submission_id BIGINT NOT NULL UNIQUE,
    user_id BIGINT NOT NULL,
    bundle_id BIGINT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'available',
    material VARCHAR(40) NOT NULL DEFAULT '树脂',
    sample_quantity INT NOT NULL DEFAULT 1,
    shipping_included TINYINT(1) NOT NULL DEFAULT 1,
    expires_at TIMESTAMP NULL,
    production_request_id BIGINT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    redeemed_at TIMESTAMP NULL
);

