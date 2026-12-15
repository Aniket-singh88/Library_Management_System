# Library Management System (PostgreSQL)

An end-to-end **PostgreSQL** relational database and analytics project modeling library operations across branches, employees, members, book inventory, issuances, returns, and overdue fine calculations.

---

## Project Structure

```text
Library_Management_System/
├── README.md
├── 01_schema_and_data.sql         # Normalized 3NF schema (DDL), FK constraints, indexes & seed data
└── 02_queries_and_procedures.sql  # All 20 tasks: CRUD, CTAS, CTEs, Window Functions & Stored Procedures
```

---

## Database Schema & Entity Relationships

```mermaid
erDiagram
    BRANCH ||--o{ EMPLOYEES : employs
    EMPLOYEES ||--o{ ISSUED_STATUS : processes
    MEMBERS ||--o{ ISSUED_STATUS : borrows
    BOOKS ||--o{ ISSUED_STATUS : "issued in"
    ISSUED_STATUS ||--o| RETURN_STATUS : "returned via"
    BOOKS ||--o{ RETURN_STATUS : "returned book"

    BRANCH {
        varchar branch_id PK
        varchar manager_id
        varchar branch_address
        varchar contact_no
    }
    EMPLOYEES {
        varchar emp_id PK
        varchar emp_name
        varchar position
        numeric salary
        varchar branch_id FK
    }
    MEMBERS {
        varchar member_id PK
        varchar member_name
        varchar member_address
        date reg_date
    }
    BOOKS {
        varchar isbn PK
        varchar book_title
        varchar category
        numeric rental_price
        varchar status
        varchar author
        varchar publisher
    }
    ISSUED_STATUS {
        varchar issued_id PK
        varchar issued_member_id FK
        varchar issued_book_name
        date issued_date
        varchar issued_book_isbn FK
        varchar issued_emp_id FK
    }
    RETURN_STATUS {
        varchar return_id PK
        varchar issued_id FK
        varchar return_book_name
        date return_date
        varchar return_book_isbn FK
        varchar book_quality
    }
```

---

## Key SQL Features Implemented (`02_queries_and_procedures.sql`)

### 1. CRUD & Operational Queries (Tasks 1 – 5)
- Insert new catalog records safely (`ON CONFLICT DO NOTHING`), update member records, and delete specific transactions.
- Identify high-frequency borrowers (`GROUP BY` + `HAVING COUNT(*) > 1`) and employee-level issuance logs.

### 2. CTAS & Exploratory Business Analysis (Tasks 6 – 12)
- Build persistent summary tables via **CTAS** (`book_issue_summary`, `high_value_books`).
- Calculate **rental revenue by book category** by joining `issued_status` with `books`.
- Use **self-joins** to map employees to their branch managers and **CTEs** (`unreturned_issues`) to surface unreturned inventory.

### 3. Advanced Analytics, Window Functions & Automation (Tasks 13 – 20)
- **Overdue Tracking & Fine Engine (Tasks 13 & 20):** Identify books past the 30-day return window and generate `overdue_fines_summary` via CTAS + CTEs at **$0.50/day**.
- **Branch & Employee Performance (Tasks 15 & 17):** Rank branches by rental revenue (`RANK() OVER`) and identify top 3 employees by books processed (`DENSE_RANK() OVER`).
- **Damaged Return Auditing (Task 18):** Flag members returning `'Damaged'` books for inventory quality control.
- **Automated Stored Procedures (Tasks 14 & 19):**
  - `issue_book(...)`: Verifies book availability (`status = 'yes'`), logs the issuance, and updates status to `'no'` (or raises an unavailability notice).
  - `add_return_records(...)`: Inserts return details with quality condition and automatically resets book availability to `'yes'`.

---

## How to Run

1. Create a PostgreSQL database (e.g., `library_db`) in pgAdmin 4 or `psql`.
2. Run **`01_schema_and_data.sql`** to create all 6 tables, foreign keys, indexes, and sample records.
3. Run **`02_queries_and_procedures.sql`** to execute the analytical queries, CTAS summary tables, and PL/pgSQL stored procedures.
