-- ============================================================
-- School X Short-Term Course Management System
-- Part B - Database schema and sample data
-- Run this file first, on an empty database, then school_x_part_c.sql.
-- ============================================================

-- ============================================================
-- 1. DATABASE AND TABLES
-- ============================================================

CREATE DATABASE IF NOT EXISTS school_x_db
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE school_x_db;

-- Table 1: STUDENT
CREATE TABLE STUDENT (
    student_id      INT AUTO_INCREMENT,
    full_name       VARCHAR(120) NOT NULL,
    date_of_birth   DATE NOT NULL,
    email           VARCHAR(150) NOT NULL,
    phone_number    VARCHAR(20) NOT NULL,
    occupation      VARCHAR(150) NOT NULL,

    CONSTRAINT pk_student PRIMARY KEY (student_id),
    CONSTRAINT uq_student_email UNIQUE (email)
) ENGINE = InnoDB;

-- Table 2: COURSE
CREATE TABLE COURSE (
    course_id           INT AUTO_INCREMENT,
    course_name         VARCHAR(120) NOT NULL,
    description         VARCHAR(500) NOT NULL,
    number_of_sessions  INT NOT NULL,
    standard_fee        DECIMAL(12,2) NOT NULL,

    CONSTRAINT pk_course PRIMARY KEY (course_id),
    CONSTRAINT chk_course_sessions CHECK (number_of_sessions > 0),
    CONSTRAINT chk_course_standard_fee CHECK (standard_fee > 0)
) ENGINE = InnoDB;

-- Table 3: INSTRUCTOR
CREATE TABLE INSTRUCTOR (
    instructor_id   INT AUTO_INCREMENT,
    full_name       VARCHAR(120) NOT NULL,
    email           VARCHAR(150) NOT NULL,
    specialization  VARCHAR(120) NOT NULL,

    CONSTRAINT pk_instructor PRIMARY KEY (instructor_id),
    CONSTRAINT uq_instructor_email UNIQUE (email)
) ENGINE = InnoDB;

-- Table 4: CLASS
CREATE TABLE CLASS (
    class_id        INT AUTO_INCREMENT,
    class_name      VARCHAR(50) NOT NULL,
    delivery_mode   ENUM('online', 'on_site') NOT NULL,
    classroom       VARCHAR(100) NULL,
    start_date      DATE NOT NULL,
    end_date        DATE NOT NULL,
    max_capacity    INT NOT NULL,
    instructor_id   INT NOT NULL,
    course_id       INT NOT NULL,

    CONSTRAINT pk_class PRIMARY KEY (class_id),
    CONSTRAINT fk_class_instructor
        FOREIGN KEY (instructor_id)
        REFERENCES INSTRUCTOR(instructor_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_class_course
        FOREIGN KEY (course_id)
        REFERENCES COURSE(course_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT chk_class_dates CHECK (end_date >= start_date),
    CONSTRAINT chk_class_capacity CHECK (max_capacity > 0),
    CONSTRAINT chk_class_delivery
        CHECK (
            (delivery_mode = 'online' AND classroom IS NULL)
            OR
            (delivery_mode = 'on_site' AND classroom IS NOT NULL)
        )
) ENGINE = InnoDB;

-- Table 5: ENROLLMENT
-- A student can enroll in a class only once.
CREATE TABLE ENROLLMENT (
    student_id       INT NOT NULL,
    class_id         INT NOT NULL,
    registration_date DATE NOT NULL,
    tuition_fee       DECIMAL(12,2) NOT NULL,
    payment_status    ENUM('unpaid', 'partially_paid', 'paid')
                      NOT NULL DEFAULT 'unpaid',

    CONSTRAINT pk_enrollment PRIMARY KEY (student_id, class_id),
    CONSTRAINT fk_enrollment_student
        FOREIGN KEY (student_id)
        REFERENCES STUDENT(student_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT fk_enrollment_class
        FOREIGN KEY (class_id)
        REFERENCES CLASS(class_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT chk_enrollment_tuition CHECK (tuition_fee > 0)
) ENGINE = InnoDB;

-- Table 6: PAYMENT
-- Each row is one payment installment for an enrollment.
CREATE TABLE PAYMENT (
    transaction_id  INT AUTO_INCREMENT,
    amount          DECIMAL(12,2) NOT NULL,
    payment_date    DATE NOT NULL,
    payment_method  ENUM('cash', 'bank_transfer') NOT NULL,
    student_id      INT NOT NULL,
    class_id        INT NOT NULL,

    CONSTRAINT pk_payment PRIMARY KEY (transaction_id),
    CONSTRAINT fk_payment_enrollment
        FOREIGN KEY (student_id, class_id)
        REFERENCES ENROLLMENT(student_id, class_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT chk_payment_amount CHECK (amount > 0),
    INDEX idx_payment_date (payment_date),
    INDEX idx_payment_enrollment (student_id, class_id)
) ENGINE = InnoDB;

-- Table 7: GRADE
-- At most one final grade is recorded for each enrollment.
CREATE TABLE GRADE (
    student_id       INT NOT NULL,
    class_id         INT NOT NULL,
    score            DECIMAL(5,2) NOT NULL,
    classification   VARCHAR(30) NOT NULL,
    remarks           VARCHAR(500) NOT NULL,

    CONSTRAINT pk_grade PRIMARY KEY (student_id, class_id),
    CONSTRAINT fk_grade_enrollment
        FOREIGN KEY (student_id, class_id)
        REFERENCES ENROLLMENT(student_id, class_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    CONSTRAINT chk_grade_score CHECK (score >= 0)
) ENGINE = InnoDB;


-- ============================================================
-- 2. SAMPLE DATA (parent tables first)
-- ============================================================

INSERT INTO COURSE (course_id, course_name, description, number_of_sessions, standard_fee) VALUES
    (1, 'Python Programming', 'Fundamentals of Python programming and problem solving.', 12, 2500000),
    (2, 'Data Analysis', 'Data cleaning, analysis, and visualization using practical tools.', 15, 3200000),
    (3, 'Digital Marketing', 'Digital marketing channels, campaign planning, and measurement.', 10, 2800000),
    (4, 'Basic Artificial Intelligence', 'Introduction to AI concepts and practical applications.', 12, 3500000),
    (5, 'Excel for Business', 'Spreadsheet skills for business analysis and reporting.', 8, 1800000);

INSERT INTO INSTRUCTOR (instructor_id, full_name, email, specialization) VALUES
    (1, 'Nguyen Minh Anh', 'minhanh.nguyen@schoolx.edu.vn', 'Programming and Software Development'),
    (2, 'Tran Quoc Bao', 'quocbao.tran@schoolx.edu.vn', 'Data Analytics'),
    (3, 'Le Thu Ha', 'thuha.le@schoolx.edu.vn', 'Digital Marketing'),
    (4, 'Pham Duc Long', 'duclong.pham@schoolx.edu.vn', 'Artificial Intelligence');

INSERT INTO CLASS (class_id, class_name, delivery_mode, classroom, start_date, end_date, max_capacity, instructor_id, course_id) VALUES
    (1, 'PY-01', 'on_site', 'Room A101', '2026-01-05', '2026-02-15', 25, 1, 1),
    (2, 'PY-02', 'online', NULL, '2026-03-02', '2026-04-12', 30, 1, 1),
    (3, 'DA-01', 'on_site', 'Room B203', '2026-02-01', '2026-03-30', 25, 2, 2),
    (4, 'DA-02', 'online', NULL, '2026-05-04', '2026-07-01', 30, 2, 2),
    (5, 'DM-01', 'on_site', 'Room C105', '2026-04-20', '2026-06-03', 25, 3, 3),
    (6, 'AI-01', 'online', NULL, '2026-06-01', '2026-07-15', 30, 4, 4),
    (7, 'EX-01', 'on_site', 'Room A202', '2026-08-03', '2026-08-28', 25, 2, 5),
    (8, 'AI-02', 'on_site', 'Room B105', '2026-09-07', '2026-10-20', 20, 4, 4),
    (9, 'PY-03', 'online', NULL, '2027-01-11', '2027-02-26', 30, 1, 1);

INSERT INTO STUDENT (student_id, full_name, date_of_birth, email, phone_number, occupation) VALUES
    (1, 'Nguyen An', '1991-02-02', 'student01@example.com', '0900000137', 'Student'),
    (2, 'Tran Binh', '1992-03-03', 'student02@example.com', '0900000274', 'Marketing Executive'),
    (3, 'Le Chi', '1993-04-04', 'student03@example.com', '0900000411', 'Accountant'),
    (4, 'Pham Dung', '1994-05-05', 'student04@example.com', '0900000548', 'Business Analyst'),
    (5, 'Hoang Giang', '1995-06-06', 'student05@example.com', '0900000685', 'Teacher'),
    (6, 'Vu Hanh', '1996-07-07', 'student06@example.com', '0900000822', 'Student'),
    (7, 'Dang Khanh', '1997-08-08', 'student07@example.com', '0900000959', 'Marketing Executive'),
    (8, 'Bui Linh', '1998-09-09', 'student08@example.com', '0900001096', 'Accountant'),
    (9, 'Do Minh', '1999-10-10', 'student09@example.com', '0900001233', 'Business Analyst'),
    (10, 'Ngo Ngoc', '1990-11-11', 'student10@example.com', '0900001370', 'Teacher'),
    (11, 'Nguyen Phuong', '1991-12-12', 'student11@example.com', '0900001507', 'Student'),
    (12, 'Tran Quan', '1992-01-13', 'student12@example.com', '0900001644', 'Marketing Executive'),
    (13, 'Le Trang', '1993-02-14', 'student13@example.com', '0900001781', 'Accountant'),
    (14, 'Pham Tuan', '1994-03-15', 'student14@example.com', '0900001918', 'Business Analyst'),
    (15, 'Hoang Vy', '1995-04-16', 'student15@example.com', '0900002055', 'Teacher'),
    (16, 'Vu Yen', '1996-05-17', 'student16@example.com', '0900002192', 'Student'),
    (17, 'Dang Duc', '1997-06-18', 'student17@example.com', '0900002329', 'Marketing Executive'),
    (18, 'Bui Ha', '1998-07-19', 'student18@example.com', '0900002466', 'Accountant'),
    (19, 'Do Long', '1999-08-20', 'student19@example.com', '0900002603', 'Business Analyst'),
    (20, 'Ngo Mai', '1990-09-21', 'student20@example.com', '0900002740', 'Teacher');

INSERT INTO ENROLLMENT (student_id, class_id, registration_date, tuition_fee, payment_status) VALUES
    (1, 1, '2025-12-15', 2300000, 'unpaid'),
    (2, 2, '2026-02-04', 2400000, 'unpaid'),
    (3, 3, '2026-01-01', 3000000, 'unpaid'),
    (4, 4, '2026-03-29', 3100000, 'unpaid'),
    (5, 5, '2026-03-10', 2600000, 'unpaid'),
    (6, 6, '2026-05-11', 3300000, 'unpaid'),
    (7, 7, '2026-07-08', 1700000, 'unpaid'),
    (8, 8, '2026-08-07', 3400000, 'unpaid'),
    (9, 1, '2025-11-30', 2300000, 'unpaid'),
    (10, 2, '2026-01-20', 2400000, 'unpaid'),
    (11, 3, '2026-01-11', 3000000, 'unpaid'),
    (12, 4, '2026-04-08', 3100000, 'unpaid'),
    (13, 5, '2026-03-20', 2600000, 'unpaid'),
    (14, 6, '2026-04-26', 3300000, 'unpaid'),
    (15, 7, '2026-06-23', 1700000, 'unpaid'),
    (16, 8, '2026-08-17', 3400000, 'unpaid'),
    (17, 1, '2025-12-10', 2300000, 'unpaid'),
    (18, 2, '2026-01-30', 2400000, 'unpaid'),
    (19, 3, '2025-12-27', 3000000, 'unpaid'),
    (20, 4, '2026-03-24', 3100000, 'unpaid'),
    (1, 4, '2026-04-13', 3100000, 'unpaid'),
    (2, 5, '2026-03-25', 2600000, 'unpaid'),
    (3, 6, '2026-05-01', 3300000, 'unpaid'),
    (4, 7, '2026-06-28', 1700000, 'unpaid'),
    (5, 8, '2026-07-28', 3400000, 'unpaid'),
    (6, 1, '2025-12-15', 2300000, 'unpaid'),
    (7, 2, '2026-02-04', 2400000, 'unpaid'),
    (8, 3, '2026-01-01', 3000000, 'unpaid'),
    (9, 4, '2026-03-29', 3100000, 'unpaid'),
    (10, 5, '2026-03-10', 2600000, 'unpaid');

INSERT INTO PAYMENT (transaction_id, amount, payment_date, payment_method, student_id, class_id) VALUES
    (1, 2300000, '2025-12-15', 'cash', 17, 1),
    (2, 920000, '2025-12-20', 'bank_transfer', 6, 1),
    (3, 3000000, '2025-12-29', 'cash', 19, 3),
    (4, 1200000, '2026-01-03', 'bank_transfer', 8, 3),
    (5, 690000, '2026-01-04', 'bank_transfer', 6, 1),
    (6, 3000000, '2026-01-16', 'cash', 11, 3),
    (7, 900000, '2026-01-20', 'bank_transfer', 8, 3),
    (8, 1440000, '2026-02-07', 'bank_transfer', 18, 2),
    (9, 960000, '2026-02-12', 'bank_transfer', 7, 2),
    (10, 1440000, '2026-02-28', 'cash', 7, 2),
    (11, 1040000, '2026-03-18', 'bank_transfer', 10, 5),
    (12, 2600000, '2026-03-22', 'cash', 13, 5),
    (13, 1040000, '2026-03-27', 'bank_transfer', 2, 5),
    (14, 1860000, '2026-03-29', 'bank_transfer', 20, 4),
    (15, 1240000, '2026-04-03', 'bank_transfer', 9, 4),
    (16, 780000, '2026-04-06', 'bank_transfer', 10, 5),
    (17, 780000, '2026-04-15', 'bank_transfer', 2, 5),
    (18, 1860000, '2026-04-16', 'bank_transfer', 12, 4),
    (19, 1240000, '2026-04-21', 'bank_transfer', 1, 4),
    (20, 1860000, '2026-04-21', 'cash', 9, 4),
    (21, 1980000, '2026-05-01', 'bank_transfer', 14, 6),
    (22, 1320000, '2026-05-06', 'bank_transfer', 3, 6),
    (23, 1860000, '2026-05-09', 'cash', 1, 4),
    (24, 1980000, '2026-05-26', 'cash', 3, 6),
    (25, 1700000, '2026-07-01', 'cash', 15, 7),
    (26, 680000, '2026-07-06', 'bank_transfer', 4, 7),
    (27, 510000, '2026-07-27', 'bank_transfer', 4, 7),
    (28, 1360000, '2026-07-30', 'bank_transfer', 5, 8),
    (29, 2040000, '2026-08-13', 'cash', 5, 8),
    (30, 2040000, '2026-08-19', 'bank_transfer', 16, 8);

-- Set payment_status according to the sample payment totals.
UPDATE ENROLLMENT SET payment_status = 'unpaid' WHERE student_id = 1 AND class_id = 1;
UPDATE ENROLLMENT SET payment_status = 'unpaid' WHERE student_id = 2 AND class_id = 2;
UPDATE ENROLLMENT SET payment_status = 'unpaid' WHERE student_id = 3 AND class_id = 3;
UPDATE ENROLLMENT SET payment_status = 'unpaid' WHERE student_id = 4 AND class_id = 4;
UPDATE ENROLLMENT SET payment_status = 'unpaid' WHERE student_id = 5 AND class_id = 5;
UPDATE ENROLLMENT SET payment_status = 'unpaid' WHERE student_id = 6 AND class_id = 6;
UPDATE ENROLLMENT SET payment_status = 'unpaid' WHERE student_id = 7 AND class_id = 7;
UPDATE ENROLLMENT SET payment_status = 'unpaid' WHERE student_id = 8 AND class_id = 8;
UPDATE ENROLLMENT SET payment_status = 'unpaid' WHERE student_id = 9 AND class_id = 1;
UPDATE ENROLLMENT SET payment_status = 'unpaid' WHERE student_id = 10 AND class_id = 2;
UPDATE ENROLLMENT SET payment_status = 'paid' WHERE student_id = 11 AND class_id = 3;
UPDATE ENROLLMENT SET payment_status = 'partially_paid' WHERE student_id = 12 AND class_id = 4;
UPDATE ENROLLMENT SET payment_status = 'paid' WHERE student_id = 13 AND class_id = 5;
UPDATE ENROLLMENT SET payment_status = 'partially_paid' WHERE student_id = 14 AND class_id = 6;
UPDATE ENROLLMENT SET payment_status = 'paid' WHERE student_id = 15 AND class_id = 7;
UPDATE ENROLLMENT SET payment_status = 'partially_paid' WHERE student_id = 16 AND class_id = 8;
UPDATE ENROLLMENT SET payment_status = 'paid' WHERE student_id = 17 AND class_id = 1;
UPDATE ENROLLMENT SET payment_status = 'partially_paid' WHERE student_id = 18 AND class_id = 2;
UPDATE ENROLLMENT SET payment_status = 'paid' WHERE student_id = 19 AND class_id = 3;
UPDATE ENROLLMENT SET payment_status = 'partially_paid' WHERE student_id = 20 AND class_id = 4;
UPDATE ENROLLMENT SET payment_status = 'paid' WHERE student_id = 1 AND class_id = 4;
UPDATE ENROLLMENT SET payment_status = 'partially_paid' WHERE student_id = 2 AND class_id = 5;
UPDATE ENROLLMENT SET payment_status = 'paid' WHERE student_id = 3 AND class_id = 6;
UPDATE ENROLLMENT SET payment_status = 'partially_paid' WHERE student_id = 4 AND class_id = 7;
UPDATE ENROLLMENT SET payment_status = 'paid' WHERE student_id = 5 AND class_id = 8;
UPDATE ENROLLMENT SET payment_status = 'partially_paid' WHERE student_id = 6 AND class_id = 1;
UPDATE ENROLLMENT SET payment_status = 'paid' WHERE student_id = 7 AND class_id = 2;
UPDATE ENROLLMENT SET payment_status = 'partially_paid' WHERE student_id = 8 AND class_id = 3;
UPDATE ENROLLMENT SET payment_status = 'paid' WHERE student_id = 9 AND class_id = 4;
UPDATE ENROLLMENT SET payment_status = 'partially_paid' WHERE student_id = 10 AND class_id = 5;

INSERT INTO GRADE (student_id, class_id, score, classification, remarks) VALUES
    (1, 4, 8.5, 'Excellent', 'Completed the course requirements.'),
    (2, 5, 7.75, 'Good', 'Completed the course requirements.'),
    (3, 6, 9.0, 'Excellent', 'Completed the course requirements.'),
    (4, 7, 6.5, 'Pass', 'Completed the course requirements.'),
    (5, 8, 8.0, 'Good', 'Completed the course requirements.'),
    (6, 1, 7.25, 'Good', 'Completed the course requirements.'),
    (7, 2, 9.25, 'Excellent', 'Completed the course requirements.'),
    (8, 3, 6.75, 'Pass', 'Completed the course requirements.'),
    (9, 4, 8.5, 'Excellent', 'Completed the course requirements.'),
    (10, 5, 7.75, 'Good', 'Completed the course requirements.'),
    (11, 3, 9.0, 'Excellent', 'Completed the course requirements.'),
    (12, 4, 6.5, 'Pass', 'Completed the course requirements.'),
    (13, 5, 8.0, 'Good', 'Completed the course requirements.'),
    (15, 7, 7.25, 'Good', 'Completed the course requirements.'),
    (17, 1, 9.25, 'Excellent', 'Completed the course requirements.'),
    (19, 3, 6.75, 'Pass', 'Completed the course requirements.');


-- ============================================================
-- 3. VERIFICATION
-- ============================================================

-- Row count of each table (expected 5, 9, 4, 20, 30, 30 and 16).
SELECT 'COURSE' AS table_name, COUNT(*) AS total_records FROM COURSE
UNION ALL
SELECT 'CLASS', COUNT(*) FROM CLASS
UNION ALL
SELECT 'INSTRUCTOR', COUNT(*) FROM INSTRUCTOR
UNION ALL
SELECT 'STUDENT', COUNT(*) FROM STUDENT
UNION ALL
SELECT 'ENROLLMENT', COUNT(*) FROM ENROLLMENT
UNION ALL
SELECT 'PAYMENT', COUNT(*) FROM PAYMENT
UNION ALL
SELECT 'GRADE', COUNT(*) FROM GRADE;

-- Amount paid and payment status of each enrollment.
SELECT
    e.student_id,
    e.class_id,
    e.tuition_fee,
    COALESCE(SUM(p.amount), 0) AS amount_paid,
    e.payment_status
FROM ENROLLMENT e
LEFT JOIN PAYMENT p
    ON p.student_id = e.student_id
   AND p.class_id = e.class_id
GROUP BY e.student_id, e.class_id, e.tuition_fee, e.payment_status
ORDER BY e.student_id, e.class_id;

-- Tables created.
SHOW TABLES;
