-- ============================================================
-- School X Short-Term Course Management System
-- Part C - Views, stored procedures, trigger and tests
-- Run after school_x_schema_and_data.sql.
-- ============================================================

USE school_x_db;

-- ============================================================
-- 1. VIEWS
-- ============================================================

-- View 1: students and tuition payment status for each class.
-- Joins ENROLLMENT, CLASS, COURSE and STUDENT.
-- Condition: an enrollment is listed only if it was registered on or
-- before the class end date.
CREATE OR REPLACE VIEW v_students_by_class AS
SELECT
    c.class_id,
    c.class_name,
    co.course_name,
    s.student_id,
    s.full_name AS student_name,
    e.registration_date,
    e.payment_status
FROM ENROLLMENT AS e
JOIN CLASS AS c
    ON e.class_id = c.class_id
JOIN COURSE AS co
    ON c.course_id = co.course_id
JOIN STUDENT AS s
    ON e.student_id = s.student_id
WHERE e.registration_date <= c.end_date;

-- View 2: tuition received for each class.
-- Joins CLASS, COURSE and PAYMENT; a class without payments shows 0.
-- Condition (in the LEFT JOIN): only payments dated on or before today
-- count as received; future-dated payments are not counted yet.
CREATE OR REPLACE VIEW v_revenue_by_class AS
SELECT
    c.class_id,
    c.class_name,
    co.course_name,
    COUNT(p.transaction_id) AS payment_transactions,
    COALESCE(SUM(p.amount), 0) AS total_revenue
FROM CLASS AS c
JOIN COURSE AS co
    ON c.course_id = co.course_id
LEFT JOIN PAYMENT AS p
    ON p.class_id = c.class_id
   AND p.payment_date <= CURDATE()
GROUP BY c.class_id, c.class_name, co.course_name;

-- View 3: enrollments with an outstanding tuition balance.
-- PAYMENT is aggregated by the enrollment key before the join, so an
-- enrollment with several installments appears only once.
-- Condition: amount paid < tuition_fee.
CREATE OR REPLACE VIEW v_unpaid_enrollments AS
SELECT
    e.student_id,
    s.full_name AS student_name,
    e.class_id,
    c.class_name,
    e.tuition_fee,
    COALESCE(pa.amount_paid, 0) AS amount_paid,
    e.tuition_fee - COALESCE(pa.amount_paid, 0) AS remaining_amount,
    e.payment_status
FROM ENROLLMENT AS e
JOIN STUDENT AS s
    ON s.student_id = e.student_id
JOIN CLASS AS c
    ON c.class_id = e.class_id
LEFT JOIN (
    SELECT student_id, class_id, SUM(amount) AS amount_paid
    FROM PAYMENT
    GROUP BY student_id, class_id
) AS pa
    ON pa.student_id = e.student_id
   AND pa.class_id = e.class_id
WHERE COALESCE(pa.amount_paid, 0) < e.tuition_fee;

-- View 4: number of students enrolled per course and per month.
-- Counts distinct students by the month of registration_date.
-- Condition: same as view 1 (registered on or before the class end date).
CREATE OR REPLACE VIEW v_enrollment_by_course_month AS
SELECT
    co.course_id,
    co.course_name,
    DATE_FORMAT(e.registration_date, '%Y-%m') AS enrollment_month,
    COUNT(DISTINCT e.student_id) AS total_students
FROM ENROLLMENT AS e
JOIN CLASS AS c
    ON e.class_id = c.class_id
JOIN COURSE AS co
    ON c.course_id = co.course_id
WHERE e.registration_date <= c.end_date
GROUP BY co.course_id, co.course_name, DATE_FORMAT(e.registration_date, '%Y-%m');


-- ============================================================
-- 2. STORED PROCEDURES
-- ============================================================

DROP PROCEDURE IF EXISTS sp_register_student;
DROP PROCEDURE IF EXISTS sp_monthly_revenue_report;

DELIMITER $$

-- 1) Register a student only if the class exists, has not ended and has space.
-- The transaction and the lock on the CLASS row protect the capacity limit.
-- The tuition fee must be greater than 0.
CREATE PROCEDURE sp_register_student(
    IN p_student_id INT,
    IN p_class_id INT,
    IN p_tuition_fee DECIMAL(12,2)
)
BEGIN
    DECLARE v_capacity INT DEFAULT NULL;
    DECLARE v_enrolled INT DEFAULT 0;
    DECLARE v_end_date DATE DEFAULT NULL;
    DECLARE v_error_message TEXT;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_error_message = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'FAILED' AS result, v_error_message AS message;
    END;

    START TRANSACTION;

    IF p_student_id IS NULL OR p_class_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Student ID and class ID are required.';
    END IF;

    IF p_tuition_fee IS NULL OR p_tuition_fee <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Tuition fee must be greater than 0.';
    END IF;

    SELECT c.max_capacity, c.end_date INTO v_capacity, v_end_date
    FROM CLASS AS c
    WHERE c.class_id = p_class_id
    FOR UPDATE;

    IF v_capacity IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Class does not exist.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM STUDENT AS s
        WHERE s.student_id = p_student_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Student does not exist.';
    END IF;

    IF EXISTS (
        SELECT 1 FROM ENROLLMENT AS e
        WHERE e.student_id = p_student_id
          AND e.class_id = p_class_id
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Student is already enrolled in this class.';
    END IF;

    SELECT COUNT(*) INTO v_enrolled
    FROM ENROLLMENT AS e
    WHERE e.class_id = p_class_id;

    IF v_enrolled >= v_capacity THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Class is full; registration rejected.';
    END IF;

    IF v_end_date < CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Class has already ended; registration rejected.';
    END IF;

    INSERT INTO ENROLLMENT
        (student_id, class_id, registration_date, tuition_fee, payment_status)
    VALUES
        (p_student_id, p_class_id, CURDATE(), p_tuition_fee, 'unpaid');

    COMMIT;
    SELECT 'SUCCESS' AS result,
           'Student registration completed.' AS message;
END$$

-- 2) Report the payments received in a given year and month as one result row.
-- Only payments dated on or before today count, as in v_revenue_by_class.
-- The date-range filter can use idx_payment_date.
CREATE PROCEDURE sp_monthly_revenue_report(
    IN p_year INT,
    IN p_month INT
)
BEGIN
    DECLARE v_month_start DATE;

    IF p_year IS NULL OR p_year NOT BETWEEN 1000 AND 9998
       OR p_month IS NULL OR p_month NOT BETWEEN 1 AND 12 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Enter a valid year and month (1-12).';
    END IF;

    SET v_month_start = STR_TO_DATE(
        CONCAT(p_year, '-', LPAD(p_month, 2, '0'), '-01'),
        '%Y-%m-%d'
    );

    SELECT
        p_year AS report_year,
        p_month AS report_month,
        COUNT(p.transaction_id) AS payment_transactions,
        COALESCE(SUM(p.amount), 0) AS total_revenue
    FROM PAYMENT AS p
    WHERE p.payment_date >= v_month_start
      AND p.payment_date < DATE_ADD(v_month_start, INTERVAL 1 MONTH)
      AND p.payment_date <= CURDATE();
END$$

DELIMITER ;


-- ============================================================
-- 3. TRIGGER
-- ============================================================

DROP TRIGGER IF EXISTS trg_payment_update_status;

DELIMITER $$

CREATE TRIGGER trg_payment_update_status
AFTER INSERT ON PAYMENT
FOR EACH ROW
BEGIN
    DECLARE v_total_paid DECIMAL(14,2) DEFAULT 0.00;

    SELECT COALESCE(SUM(p.amount), 0)
      INTO v_total_paid
    FROM PAYMENT AS p
    WHERE p.student_id = NEW.student_id
      AND p.class_id = NEW.class_id;

    UPDATE ENROLLMENT AS e
    SET e.payment_status = CASE
        WHEN v_total_paid >= e.tuition_fee THEN 'paid'
        WHEN v_total_paid > 0 THEN 'partially_paid'
        ELSE 'unpaid'
    END
    WHERE e.student_id = NEW.student_id
      AND e.class_id = NEW.class_id;
END$$

DELIMITER ;


-- ============================================================
-- 4. TEST: VIEWS, PROCEDURES AND TRIGGER
-- ============================================================

SHOW FULL TABLES WHERE Table_type = 'VIEW';
SELECT * FROM v_students_by_class ORDER BY class_id, student_id;
SELECT * FROM v_revenue_by_class ORDER BY class_id;
SELECT * FROM v_unpaid_enrollments
ORDER BY class_id, student_id;
SELECT * FROM v_enrollment_by_course_month
ORDER BY course_id, enrollment_month;
SHOW PROCEDURE STATUS WHERE Db = 'school_x_db';
CALL sp_monthly_revenue_report(2026, 3);
-- Month with no payments: 0 transactions, 0 revenue.
CALL sp_monthly_revenue_report(2026, 6);
SHOW TRIGGERS FROM school_x_db;

-- Row counts of the views (expected 30, 9, 20 and 15).
SELECT 'v_students_by_class' AS view_name, COUNT(*) AS total_rows FROM v_students_by_class
UNION ALL
SELECT 'v_revenue_by_class', COUNT(*) FROM v_revenue_by_class
UNION ALL
SELECT 'v_unpaid_enrollments', COUNT(*) FROM v_unpaid_enrollments
UNION ALL
SELECT 'v_enrollment_by_course_month', COUNT(*) FROM v_enrollment_by_course_month;

-- The revenue of the view must equal the PAYMENT total (45,620,000).
SELECT
    (SELECT COALESCE(SUM(amount), 0) FROM PAYMENT) AS payment_table_total,
    (SELECT COALESCE(SUM(total_revenue), 0) FROM v_revenue_by_class) AS revenue_view_total;

-- Stored payment_status must agree with the payments (expected 0 inconsistent rows).
SELECT COUNT(*) AS inconsistent_enrollments
FROM ENROLLMENT AS e
LEFT JOIN (
    SELECT student_id, class_id, SUM(amount) AS paid_amount
    FROM PAYMENT
    GROUP BY student_id, class_id
) AS pa ON pa.student_id = e.student_id AND pa.class_id = e.class_id
WHERE e.payment_status <> CASE
    WHEN COALESCE(pa.paid_amount, 0) >= e.tuition_fee THEN 'paid'
    WHEN COALESCE(pa.paid_amount, 0) > 0 THEN 'partially_paid'
    ELSE 'unpaid'
END;


-- ============================================================
-- 5. TEST: sp_register_student, REJECTED REGISTRATIONS
-- ============================================================
-- Every call below is rejected, so no enrollment is inserted.
-- The capacity of class 8 is lowered for the first test and restored afterwards.

-- Baseline: class 8 (AI-02) has 3 enrollments and capacity 20.
SELECT c.class_id, c.class_name, c.max_capacity,
       (SELECT COUNT(*) FROM ENROLLMENT AS e WHERE e.class_id = c.class_id) AS enrolled
FROM CLASS AS c WHERE c.class_id = 8;

-- Class full: the capacity of class 8 is set to its current enrollment count (3).
UPDATE CLASS SET max_capacity = 3 WHERE class_id = 8;

SELECT c.class_id, c.class_name, c.max_capacity,
       (SELECT COUNT(*) FROM ENROLLMENT AS e WHERE e.class_id = c.class_id) AS enrolled
FROM CLASS AS c WHERE c.class_id = 8;

-- Student 1 is not enrolled in class 8: FAILED, class is full.
CALL sp_register_student(1, 8, 3400000.00);

-- Restore the original capacity.
UPDATE CLASS SET max_capacity = 20 WHERE class_id = 8;

-- Tuition fee = 0: FAILED.
CALL sp_register_student(1, 8, 0);

-- Negative tuition fee: FAILED.
CALL sp_register_student(1, 8, -100000.00);

-- Class does not exist: FAILED.
CALL sp_register_student(1, 999, 3400000.00);

-- Student does not exist: FAILED.
CALL sp_register_student(999, 8, 3400000.00);

-- Duplicate registration: FAILED.
CALL sp_register_student(1, 1, 2300000.00);

-- Class already ended: class 1 (PY-01) ended on 2026-02-15 and student 2 is not enrolled: FAILED.
CALL sp_register_student(2, 1, 2500000.00);

-- Class 8 is back to capacity 20 with 3 enrollments; the total stays at 30 enrollments.
SELECT c.class_id, c.class_name, c.max_capacity,
       (SELECT COUNT(*) FROM ENROLLMENT AS e WHERE e.class_id = c.class_id) AS enrolled,
       (SELECT COUNT(*) FROM ENROLLMENT) AS total_enrollments
FROM CLASS AS c WHERE c.class_id = 8;


-- ============================================================
-- 6. TEST: TRIGGER
-- ============================================================
-- Student 1 in class 1 starts unpaid with a tuition fee of 2300000. Both test payments are rolled back.

-- Before the test: unpaid.
SELECT e.student_id, e.class_id, e.tuition_fee, e.payment_status
FROM ENROLLMENT AS e WHERE e.student_id = 1 AND e.class_id = 1;

START TRANSACTION;

-- First installment: unpaid becomes partially_paid.
INSERT INTO PAYMENT
    (student_id, class_id, amount, payment_date, payment_method)
VALUES (1, 1, 1000000.00, CURDATE(), 'cash');

SELECT e.student_id, e.class_id, e.tuition_fee, e.payment_status,
       (SELECT COALESCE(SUM(amount), 0) FROM PAYMENT AS p
        WHERE p.student_id = e.student_id AND p.class_id = e.class_id) AS amount_paid
FROM ENROLLMENT AS e WHERE e.student_id = 1 AND e.class_id = 1;

-- Second installment: partially_paid becomes paid.
INSERT INTO PAYMENT
    (student_id, class_id, amount, payment_date, payment_method)
VALUES (1, 1, 1300000.00, CURDATE(), 'bank_transfer');

SELECT e.student_id, e.class_id, e.tuition_fee, e.payment_status,
       (SELECT COALESCE(SUM(amount), 0) FROM PAYMENT AS p
        WHERE p.student_id = e.student_id AND p.class_id = e.class_id) AS amount_paid
FROM ENROLLMENT AS e WHERE e.student_id = 1 AND e.class_id = 1;

-- Undo both payments and both status changes.
ROLLBACK;

SELECT e.student_id, e.class_id, e.tuition_fee, e.payment_status,
       (SELECT COALESCE(SUM(amount), 0) FROM PAYMENT AS p
        WHERE p.student_id = e.student_id AND p.class_id = e.class_id) AS amount_paid
FROM ENROLLMENT AS e WHERE e.student_id = 1 AND e.class_id = 1;


-- ============================================================
-- 7. TEST: sp_register_student, SUCCESSFUL REGISTRATION
-- ============================================================
-- Creates a test student, registers the student in a class that has not ended
-- (class 9), then deletes the test student and the new enrollment.

SET @test_email = CONCAT('partc_test_', REPLACE(UUID(), '-', ''), '@example.invalid');
INSERT INTO STUDENT
    (full_name, date_of_birth, email, phone_number, occupation)
VALUES
    ('Part C Test Student', '2000-01-01', @test_email, '0000000000', 'Testing');
SET @test_student_id = LAST_INSERT_ID();

-- Pick a class that has not ended and still has seats.
SET @test_class_id = (
    SELECT cl.class_id
    FROM CLASS AS cl
    LEFT JOIN ENROLLMENT AS e ON e.class_id = cl.class_id
    WHERE cl.end_date >= CURDATE()
    GROUP BY cl.class_id, cl.max_capacity
    HAVING COUNT(e.student_id) < cl.max_capacity
    ORDER BY cl.class_id
    LIMIT 1
);
SET @test_fee = (
    SELECT co.standard_fee
    FROM CLASS AS cl JOIN COURSE AS co ON co.course_id = cl.course_id
    WHERE cl.class_id = @test_class_id
);

SELECT @test_student_id AS test_student_id,
       @test_class_id AS test_class_id,
       @test_fee AS test_tuition_fee;

-- The procedure commits a successful registration itself.
CALL sp_register_student(@test_student_id, @test_class_id, @test_fee);
SELECT * FROM ENROLLMENT
WHERE student_id = @test_student_id AND class_id = @test_class_id;

-- Cleanup: remove the test student and the new enrollment.
DELETE FROM ENROLLMENT
WHERE student_id = @test_student_id AND class_id = @test_class_id;
DELETE FROM STUDENT
WHERE student_id = @test_student_id;

SELECT COUNT(*) AS remaining_test_students
FROM STUDENT WHERE student_id = @test_student_id;


-- ============================================================
-- 8. FINAL CHECK: DATA IS INTACT AFTER ALL TESTS
-- ============================================================
-- Read-only. Every row should show OK.

SELECT check_name, expected, actual, IF(expected = actual, 'OK', 'CHECK') AS result
FROM (
    SELECT 'Rows in the 7 base tables (course/class/instructor/student/enrollment/payment/grade)' AS check_name,
           '5/9/4/20/30/30/16' AS expected,
           CONCAT_WS('/', (SELECT COUNT(*) FROM COURSE), (SELECT COUNT(*) FROM CLASS),
                          (SELECT COUNT(*) FROM INSTRUCTOR), (SELECT COUNT(*) FROM STUDENT),
                          (SELECT COUNT(*) FROM ENROLLMENT), (SELECT COUNT(*) FROM PAYMENT),
                          (SELECT COUNT(*) FROM GRADE)) AS actual
    UNION ALL
    SELECT 'Rows in the 4 views', '30/9/20/15',
           CONCAT_WS('/', (SELECT COUNT(*) FROM v_students_by_class),
                          (SELECT COUNT(*) FROM v_revenue_by_class),
                          (SELECT COUNT(*) FROM v_unpaid_enrollments),
                          (SELECT COUNT(*) FROM v_enrollment_by_course_month))
    UNION ALL
    SELECT 'Total of the PAYMENT table', '45620000.00',
           CAST((SELECT COALESCE(SUM(amount), 0) FROM PAYMENT) AS CHAR)
    UNION ALL
    SELECT 'Total of v_revenue_by_class', '45620000.00',
           CAST((SELECT COALESCE(SUM(total_revenue), 0) FROM v_revenue_by_class) AS CHAR)
    UNION ALL
    SELECT 'Enrollments with a wrong payment_status', '0',
           CAST((SELECT COUNT(*)
                 FROM ENROLLMENT AS e
                 LEFT JOIN (SELECT student_id, class_id, SUM(amount) AS paid_amount
                            FROM PAYMENT GROUP BY student_id, class_id) AS pa
                        ON pa.student_id = e.student_id AND pa.class_id = e.class_id
                 WHERE e.payment_status <> CASE
                           WHEN COALESCE(pa.paid_amount, 0) >= e.tuition_fee THEN 'paid'
                           WHEN COALESCE(pa.paid_amount, 0) > 0 THEN 'partially_paid'
                           ELSE 'unpaid'
                       END) AS CHAR)
    UNION ALL
    SELECT 'Capacity of class 8 after the tests', '20',
           CAST((SELECT max_capacity FROM CLASS WHERE class_id = 8) AS CHAR)
    UNION ALL
    SELECT 'Test students left behind', '0',
           CAST((SELECT COUNT(*) FROM STUDENT WHERE email LIKE 'partc_test\_%') AS CHAR)
) AS final_check;


-- ============================================================
-- 9. TEST: INVALID MONTH
-- ============================================================
-- The procedure rejects month 13 with an error message, which stops the script.
-- Keep this statement last in the file.

CALL sp_monthly_revenue_report(2026, 13);
