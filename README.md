# School X Short-Term Course Management System

Database Systems final project — Group 10, Advanced Education Program, National Economics University (December 2026).

## Overview

This project designs and implements a relational database for managing short-term courses at School X. It covers student registration, course and class management, instructor assignments, tuition payments, grades, and reporting. The database is normalized to Third Normal Form (3NF) and implemented in MySQL. A Python script connects to the database to generate reports and charts.

## Project structure

```text
.
├── README.md
├── requirements.txt
├── .gitignore
├── school_x_schema_and_data.sql
├── school_x_database_operations.sql
├── school_x_erd/
│   ├── erdplus.png
│   └── school_x_erd.erdplus
├── school_x_python/
│   ├── school_x_reports.py
│   └── python output.png
└── report.pdf
```

| File or folder | Description |
| --- | --- |
| `school_x_schema_and_data.sql` | Part B: creates the database, seven tables, constraints, indexes and sample records; includes verification queries. |
| `school_x_database_operations.sql` | Creates four views, two stored procedures and one trigger; includes functional tests and final validation. |
| `school_x_erd/` | Part A: logical data model in PNG and editable ERDPlus format. |
| `school_x_python/` | Python reporting script and original output screenshot. |
| [report.pdf](report.pdf) | Full report, including database design, normalization, implementation, testing and limitations. |
| `requirements.txt` | Python dependencies for reporting. |

## Database design

The database is named `school_x_db`. It contains seven related tables:

| Table | Purpose | Sample rows |
| --- | --- | ---: |
| STUDENT | Student information | 20 |
| COURSE | Course definitions and standard fees | 5 |
| INSTRUCTOR | Instructor information | 4 |
| CLASS | Class schedules, delivery modes and capacity | 9 |
| ENROLLMENT | Student-class registrations and tuition status | 30 |
| PAYMENT | Individual tuition payment transactions | 30 |
| GRADE | Final grades for enrollments | 16 |

![School X logical data model](school_x_erd/erdplus.png)

Part A, including business rules, the data dictionary, relationships, and normalization from UNF to 3NF, is documented in the final report.

## Requirements

- MySQL Server 8.0.16 or later in the MySQL 8.x family (for enforced CHECK constraints).
- MySQL Workbench or a MySQL command-line client.
- Python 3.10 or 3.11 recommended for the dependency ranges below.
- Python packages: `mysql-connector-python` and `matplotlib` (see `requirements.txt`).
- A local MySQL account with permission to create the database, tables, views, routines and trigger, and to insert and query sample data.

The dependency ranges are compatibility recommendations, not a record of the exact package versions used for the original report.

## Setup and execution

### 1. Create the database and load sample data

Open `school_x_schema_and_data.sql` in MySQL Workbench and execute the complete script. Use an empty database for the initial setup. The script creates `school_x_db`, inserts the sample records, and runs verification queries.

Do not run the script repeatedly against an existing populated database: the tables and sample records are not designed for repeated insertion. If a fresh setup is required, back up any existing work and use a disposable local database instance.

### 2. Create the views, stored procedures and trigger

Open `school_x_database_operations.sql` in MySQL Workbench using the same server connection. Execute sections 1–8 in order. These create the SQL objects, test their behavior, and perform final consistency checks.

Run section 9 separately. Its final statement, `CALL sp_monthly_revenue_report(2026, 13);`, intentionally raises MySQL error 1644 because month 13 is invalid. This is an expected negative test, not an installation failure.

Alternatively, in a terminal opened at the repository root, the MySQL client can run the scripts (the second command includes the expected final error):

```bash
mysql -u root -p < school_x_schema_and_data.sql
mysql -u root -p < school_x_database_operations.sql
```

These redirection commands work in Command Prompt on Windows or a typical Unix shell. Replace `root` with the appropriate database user. MySQL Server must already be running.

**Date-dependent tests:** `sp_register_student` uses `CURDATE()` to reject ended classes. The successful-registration test uses an available class whose end date is not in the past. With the original sample data, class 9 ends on 2027-02-26; after that date the success case may no longer be reproducible without adjusting a test class date in a disposable database. Revenue reports also exclude future-dated payments. The reported results correspond to the supplied sample data and the original execution period.

### 3. Install Python dependencies

From the repository root:

```bash
python -m venv .venv
```

Activate the virtual environment:

```powershell
# Windows PowerShell
.venv\Scripts\Activate.ps1
```

```bash
# macOS / Linux
source .venv/bin/activate
```

Install the packages:

```bash
python -m pip install -r requirements.txt
```

### 4. Run the Python reports

With MySQL Server running and both SQL setup steps completed, run from the repository root:

```bash
python school_x_python/school_x_reports.py
```

The script connects to `school_x_db`, using `localhost` and `root` by default. It prompts for the MySQL password when `DB_PASSWORD` is not provided. A different local connection can be configured through the `DB_HOST`, `DB_USER`, and `DB_PASSWORD` environment variables. No password needs to be written into the script. Do not commit credentials to GitHub.

The script prints monthly revenue and saves three charts in a generated `charts/` directory relative to the current working directory:

- `monthly_revenue.png`
- `students_per_class.png`
- `payment_status.png`

## SQL functionality

| Type | Object | Function |
| --- | --- | --- |
| View | `v_students_by_class` | Class rosters and tuition payment status |
| View | `v_revenue_by_class` | Tuition collected per class |
| View | `v_unpaid_enrollments` | Enrollments with outstanding tuition |
| View | `v_enrollment_by_course_month` | Distinct student counts per course and registration month |
| Procedure | `sp_register_student` | Validates and registers a student, checking duplicate enrollment, capacity, class end date and tuition fee |
| Procedure | `sp_monthly_revenue_report` | Returns transaction count and collected revenue for a specified year and month |
| Trigger | `trg_payment_update_status` | Updates enrollment payment status after a payment is inserted |

## Expected results and verification

The original report documents the following baseline results from the supplied sample data:

- Seven base tables with the row counts listed above.
- Four views returning 30, 9, 20 and 15 rows, respectively, in the order listed in the SQL functionality table.
- Total tuition collected: **45,620,000 VND** across 30 payment transactions.
- Highest monthly revenue: April 2026, **7,760,000 VND**.
- Payment status: 10 unpaid, 10 partially paid and 10 paid enrollments.
- Zero inconsistent enrollment payment statuses.

Section 8 of `school_x_database_operations.sql` checks the baseline after testing; the original report records `OK` for every validation row. Section 9 is the intentional invalid-month test described above. The registration and trigger tests are intended for the sample database, not production data.

## Limitations

As discussed in the report, direct inserts into `ENROLLMENT` bypass the capacity check in the registration procedure. The payment trigger handles INSERT only, not UPDATE or DELETE. Future-dated and excess payments are allowed; refunds, timetable conflict checks and multiple instructors per class are outside the current scope. The project is an academic database implementation rather than a production application.

## Team

- Hoang Thi Mai Anh
- Nguyen Linh Anh
- Do Thi Khanh Ly

Instructor: Tran Duc Minh, MB, Ph.D.

National Economics University — Business School, Advanced Education Program.
