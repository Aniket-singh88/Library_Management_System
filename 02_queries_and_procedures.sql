-- ============================================================================
-- LIBRARY MANAGEMENT SYSTEM (POSTGRESQL) - QUERIES, ANALYTICS & PROCEDURES
-- ============================================================================
-- Requires: 01_schema_and_data.sql executed first.
-- Covers: CRUD (Tasks 1-5), CTAS & Exploratory SQL (Tasks 6-12), and
--         Advanced Analytics, Window Functions & Stored Procedures (Tasks 13-20).
-- ============================================================================


-- ----------------------------------------------------------------------------
-- SECTION 1: CRUD OPERATIONS & BASIC QUERIES (TASKS 1 - 5)
-- ----------------------------------------------------------------------------

-- Task 1: Create a new book record
INSERT INTO books (isbn, book_title, category, rental_price, status, author, publisher)
VALUES ('978-1-60129-456-2', 'To Kill a Mockingbird', 'Classic', 6.00, 'yes', 'Harper Lee', 'J.B. Lippincott & Co.')
ON CONFLICT (isbn) DO NOTHING;

-- Task 2: Update an existing member's address
UPDATE members
SET member_address = '125 Main St'
WHERE member_id = 'C101';

-- Task 3: Delete a specific issued record (IS121 has no dependent return record)
DELETE FROM issued_status
WHERE issued_id = 'IS121';

-- Task 4: Retrieve all books issued by a specific employee ('E101')
SELECT
    issued_id,
    issued_book_name,
    issued_date,
    issued_book_isbn
FROM issued_status
WHERE issued_emp_id = 'E101'
ORDER BY issued_date;

-- Task 5: List members who have issued more than one book
SELECT
    m.member_id,
    m.member_name,
    COUNT(i.issued_id) AS total_books_issued
FROM issued_status i
JOIN members m
    ON m.member_id = i.issued_member_id
GROUP BY m.member_id, m.member_name
HAVING COUNT(i.issued_id) > 1
ORDER BY total_books_issued DESC, m.member_id;


-- ----------------------------------------------------------------------------
-- SECTION 2: CTAS & DATA ANALYSIS (TASKS 6 - 12)
-- ----------------------------------------------------------------------------

-- Task 6: CTAS - Summary table of each book and total issue count
DROP TABLE IF EXISTS book_issue_summary;
CREATE TABLE book_issue_summary AS
SELECT
    b.isbn,
    b.book_title,
    b.category,
    COUNT(i.issued_id) AS times_issued
FROM books b
LEFT JOIN issued_status i
    ON i.issued_book_isbn = b.isbn
GROUP BY b.isbn, b.book_title, b.category
ORDER BY times_issued DESC, b.book_title;

-- Task 7: Retrieve all books in a specific category ('Classic')
SELECT
    isbn,
    book_title,
    author,
    rental_price,
    status
FROM books
WHERE category = 'Classic'
ORDER BY book_title;

-- Task 8: Find total rental income by category (based on actual issued rentals)
SELECT
    b.category,
    COUNT(i.issued_id) AS total_rentals,
    SUM(b.rental_price) AS total_rental_income
FROM issued_status i
JOIN books b
    ON b.isbn = i.issued_book_isbn
GROUP BY b.category
ORDER BY total_rental_income DESC;

-- Task 9: List members who registered in the last 180 days
SELECT
    member_id,
    member_name,
    member_address,
    reg_date
FROM members
WHERE reg_date >= CURRENT_DATE - INTERVAL '180 days'
ORDER BY reg_date DESC;

-- Task 10: List employees with their branch manager's name and branch details
SELECT
    e.emp_id,
    e.emp_name,
    e.position,
    b.branch_id,
    b.branch_address,
    b.contact_no,
    b.manager_id,
    mgr.emp_name AS manager_name
FROM employees e
JOIN branch b
    ON b.branch_id = e.branch_id
LEFT JOIN employees mgr
    ON mgr.emp_id = b.manager_id
ORDER BY b.branch_id, e.emp_id;

-- Task 11: CTAS - Books with rental price above $7.00
DROP TABLE IF EXISTS high_value_books;
CREATE TABLE high_value_books AS
SELECT
    isbn,
    book_title,
    category,
    rental_price,
    author
FROM books
WHERE rental_price > 7.00
ORDER BY rental_price DESC;

-- Task 12: Retrieve books not yet returned (using a CTE)
WITH unreturned_issues AS (
    SELECT
        i.issued_id,
        i.issued_member_id,
        i.issued_book_name,
        i.issued_book_isbn,
        i.issued_date
    FROM issued_status i
    LEFT JOIN return_status r
        ON r.issued_id = i.issued_id
    WHERE r.return_id IS NULL
)
SELECT
    u.issued_id,
    m.member_name,
    u.issued_book_name,
    u.issued_date
FROM unreturned_issues u
JOIN members m
    ON m.member_id = u.issued_member_id
ORDER BY u.issued_date;


-- ----------------------------------------------------------------------------
-- SECTION 3: ADVANCED SQL, WINDOW FUNCTIONS & STORED PROCEDURES (TASKS 13 - 20)
-- ----------------------------------------------------------------------------

-- Task 13: Identify members with overdue books (30-day return window)
SELECT
    m.member_id,
    m.member_name,
    b.book_title,
    i.issued_date,
    (CURRENT_DATE - i.issued_date) AS days_since_issued,
    (CURRENT_DATE - i.issued_date - 30) AS days_overdue
FROM issued_status i
JOIN members m
    ON m.member_id = i.issued_member_id
JOIN books b
    ON b.isbn = i.issued_book_isbn
LEFT JOIN return_status r
    ON r.issued_id = i.issued_id
WHERE r.return_id IS NULL
  AND (CURRENT_DATE - i.issued_date) > 30
ORDER BY days_overdue DESC, m.member_id;

-- Task 14: Stored Procedure - Record a book return and mark book as available ('yes')
CREATE OR REPLACE PROCEDURE add_return_records(
    p_return_id    VARCHAR(10),
    p_issued_id    VARCHAR(10),
    p_book_quality VARCHAR(15) DEFAULT 'Good'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_isbn      VARCHAR(50);
    v_book_name VARCHAR(100);
BEGIN
    SELECT issued_book_isbn, issued_book_name
    INTO v_isbn, v_book_name
    FROM issued_status
    WHERE issued_id = p_issued_id;

    IF v_isbn IS NULL THEN
        RAISE EXCEPTION 'Issued ID % does not exist.', p_issued_id;
    END IF;

    INSERT INTO return_status (return_id, issued_id, return_book_name, return_date, return_book_isbn, book_quality)
    VALUES (p_return_id, p_issued_id, v_book_name, CURRENT_DATE, v_isbn, p_book_quality);

    UPDATE books
    SET status = 'yes'
    WHERE isbn = v_isbn;

    RAISE NOTICE 'Return recorded for "%" (ISBN: %). Status set to available.', v_book_name, v_isbn;
END;
$$;

-- Example usage:
-- CALL add_return_records('RS138', 'IS135', 'Good');

-- Task 15: Branch Performance Report (CTAS + Window Ranking)
DROP TABLE IF EXISTS branch_reports;
CREATE TABLE branch_reports AS
SELECT
    b.branch_id,
    b.manager_id,
    b.branch_address,
    COUNT(i.issued_id) AS books_issued,
    COUNT(r.return_id) AS books_returned,
    COALESCE(SUM(bk.rental_price), 0) AS total_revenue,
    RANK() OVER (ORDER BY COALESCE(SUM(bk.rental_price), 0) DESC) AS revenue_rank
FROM branch b
LEFT JOIN employees e
    ON e.branch_id = b.branch_id
LEFT JOIN issued_status i
    ON i.issued_emp_id = e.emp_id
LEFT JOIN return_status r
    ON r.issued_id = i.issued_id
LEFT JOIN books bk
    ON bk.isbn = i.issued_book_isbn
GROUP BY b.branch_id, b.manager_id, b.branch_address
ORDER BY total_revenue DESC;

-- Task 16: CTAS - Active members (issued at least one book in the last 6 months)
DROP TABLE IF EXISTS active_members;
CREATE TABLE active_members AS
SELECT
    m.member_id,
    m.member_name,
    m.member_address,
    m.reg_date
FROM members m
WHERE EXISTS (
    SELECT 1
    FROM issued_status i
    WHERE i.issued_member_id = m.member_id
      AND i.issued_date >= CURRENT_DATE - INTERVAL '6 months'
);

-- Task 17: Top 3 employees with the most book issues processed (using DENSE_RANK)
WITH employee_issues AS (
    SELECT
        e.emp_id,
        e.emp_name,
        b.branch_id,
        b.branch_address,
        COUNT(i.issued_id) AS books_processed,
        DENSE_RANK() OVER (ORDER BY COUNT(i.issued_id) DESC) AS issue_rank
    FROM issued_status i
    JOIN employees e
        ON e.emp_id = i.issued_emp_id
    JOIN branch b
        ON b.branch_id = e.branch_id
    GROUP BY e.emp_id, e.emp_name, b.branch_id, b.branch_address
)
SELECT
    emp_id,
    emp_name,
    branch_id,
    branch_address,
    books_processed,
    issue_rank
FROM employee_issues
ORDER BY books_processed DESC, emp_id
LIMIT 3;

-- Task 18: Identify members returning damaged books
-- Note: Use HAVING COUNT(*) > 2 on larger datasets to isolate repeat offenders;
--       set to >= 1 here so the sample damaged returns (IS112, IS117, IS118) are surfaced.
SELECT
    m.member_id,
    m.member_name,
    i.issued_book_name,
    COUNT(*) AS damaged_return_count
FROM return_status r
JOIN issued_status i
    ON i.issued_id = r.issued_id
JOIN members m
    ON m.member_id = i.issued_member_id
WHERE r.book_quality = 'Damaged'
GROUP BY m.member_id, m.member_name, i.issued_book_name
HAVING COUNT(*) >= 1
ORDER BY damaged_return_count DESC, m.member_id;

-- Task 19: Stored Procedure - Issue a book only if currently available ('yes')
CREATE OR REPLACE PROCEDURE issue_book(
    p_issued_id        VARCHAR(10),
    p_issued_member_id VARCHAR(10),
    p_issued_book_isbn VARCHAR(50),
    p_issued_emp_id    VARCHAR(10)
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status     VARCHAR(10);
    v_book_title VARCHAR(100);
BEGIN
    SELECT status, book_title
    INTO v_status, v_book_title
    FROM books
    WHERE isbn = p_issued_book_isbn;

    IF v_status IS NULL THEN
        RAISE NOTICE 'Book ISBN % not found in catalog.', p_issued_book_isbn;
    ELSIF v_status = 'yes' THEN
        INSERT INTO issued_status (issued_id, issued_member_id, issued_book_name, issued_date, issued_book_isbn, issued_emp_id)
        VALUES (p_issued_id, p_issued_member_id, v_book_title, CURRENT_DATE, p_issued_book_isbn, p_issued_emp_id);

        UPDATE books
        SET status = 'no'
        WHERE isbn = p_issued_book_isbn;

        RAISE NOTICE 'Book "%" (ISBN: %) issued successfully to member %.', v_book_title, p_issued_book_isbn, p_issued_member_id;
    ELSE
        RAISE NOTICE 'Sorry, "%" (ISBN: %) is currently unavailable.', v_book_title, p_issued_book_isbn;
    END IF;
END;
$$;

-- Example usage:
-- CALL issue_book('IS155', 'C108', '978-0-553-29698-2', 'E104');  -- Available ('yes')
-- CALL issue_book('IS156', 'C108', '978-0-375-41398-8', 'E104');  -- Unavailable ('no')

-- Task 20: CTAS - Overdue books & fines summary ($0.50 per day past 30-day return period)
DROP TABLE IF EXISTS overdue_fines_summary;
CREATE TABLE overdue_fines_summary AS
WITH member_issue_totals AS (
    SELECT
        issued_member_id,
        COUNT(*) AS total_books_issued
    FROM issued_status
    GROUP BY issued_member_id
)
SELECT
    i.issued_member_id AS member_id,
    m.member_name,
    mit.total_books_issued,
    COUNT(*) AS overdue_books_count,
    SUM((CURRENT_DATE - i.issued_date - 30) * 0.50)::NUMERIC(10, 2) AS total_fines_usd
FROM issued_status i
JOIN members m
    ON m.member_id = i.issued_member_id
JOIN member_issue_totals mit
    ON mit.issued_member_id = i.issued_member_id
LEFT JOIN return_status r
    ON r.issued_id = i.issued_id
WHERE r.return_id IS NULL
  AND (CURRENT_DATE - i.issued_date) > 30
GROUP BY i.issued_member_id, m.member_name, mit.total_books_issued
ORDER BY total_fines_usd DESC;
