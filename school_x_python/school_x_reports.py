"""
School X Short-Term Course Management System
Python reports and charts from the MySQL database school_x_db.

Requires: mysql-connector-python and matplotlib.
Run school_x_schema_and_data.sql and school_x_part_c.sql first.
The script reads the views and the stored procedure of Part C, prints the
monthly revenue and saves three charts in the folder "charts".
"""
import os
from getpass import getpass

import matplotlib.pyplot as plt
import mysql.connector

CONFIG = {
    "host": os.getenv("DB_HOST", "localhost"),
    "user": os.getenv("DB_USER", "root"),
    "password": os.getenv("DB_PASSWORD") or getpass("MySQL password: "),
    "database": "school_x_db",
}
OUT_DIR = "charts"


def fetch_monthly_revenue(conn):
    """Monthly revenue: one call of sp_monthly_revenue_report per month."""
    cur = conn.cursor()
    cur.execute(
        "SELECT YEAR(MIN(payment_date)), MONTH(MIN(payment_date)), "
        "YEAR(MAX(payment_date)), MONTH(MAX(payment_date)) FROM PAYMENT"
    )
    y, m, last_y, last_m = cur.fetchone()
    if y is None:
        cur.close()
        return []
    rows = []
    while (y, m) <= (last_y, last_m):
        cur.callproc("sp_monthly_revenue_report", (y, m))
        for result in cur.stored_results():
            _, _, transactions, revenue = result.fetchone()
            rows.append(
                (f"{y}-{m:02d}", int(transactions), float(revenue))
            )
        y, m = (y + 1, 1) if m == 12 else (y, m + 1)
    cur.close()
    return rows


def fetch_enrollments_by_class(conn):
    """Number of students per class, from v_students_by_class."""
    cur = conn.cursor()
    cur.execute("SELECT class_name, COUNT(*) FROM v_students_by_class "
                "GROUP BY class_id, class_name ORDER BY class_id")
    rows = [(name, int(n)) for name, n in cur.fetchall()]
    cur.close()
    return rows


def fetch_status_counts(conn):
    """Number of enrollments per payment status, from v_students_by_class."""
    cur = conn.cursor()
    cur.execute("SELECT payment_status, COUNT(*) FROM v_students_by_class "
                "GROUP BY payment_status")
    found = dict(cur.fetchall())
    cur.close()
    return [(s, int(found.get(s, 0))) for s in ("unpaid", "partially_paid", "paid")]


def bar_chart(labels, values, title, xlabel, ylabel, filename, rotate=0):
    fig, ax = plt.subplots(figsize=(8, 4.5))
    bars = ax.bar(labels, values, color="#2E6F9E")
    ax.bar_label(bars, fmt="%g", padding=2)
    ax.set_title(title)
    ax.set_xlabel(xlabel)
    ax.set_ylabel(ylabel)
    ax.spines[["top", "right"]].set_visible(False)
    plt.setp(ax.get_xticklabels(), rotation=rotate)
    fig.tight_layout()
    fig.savefig(os.path.join(OUT_DIR, filename), dpi=150)
    plt.close(fig)


def make_charts(monthly, by_class, status):
    os.makedirs(OUT_DIR, exist_ok=True)
    bar_chart([m for m, _, _ in monthly], [r / 1e6 for _, _, r in monthly],
              "Monthly revenue (sp_monthly_revenue_report)", "Month",
              "Revenue (million VND)", "monthly_revenue.png", rotate=45)
    bar_chart([c for c, _ in by_class], [n for _, n in by_class],
              "Students per class (v_students_by_class)", "Class",
              "Number of students", "students_per_class.png")
    bar_chart([s for s, _ in status], [n for _, n in status],
              "Enrollments by payment status", "Payment status",
              "Number of enrollments", "payment_status.png")


def main():
    conn = mysql.connector.connect(**CONFIG)
    try:
        monthly = fetch_monthly_revenue(conn)
        by_class = fetch_enrollments_by_class(conn)
        status = fetch_status_counts(conn)
    finally:
        conn.close()

    print("Month     Transactions   Revenue (VND)")
    for month, transactions, revenue in monthly:
        print(f"{month}   {transactions:>12}   {revenue:>13,.0f}")
    print(f"Total revenue: {sum(r for _, _, r in monthly):,.0f} VND")
    make_charts(monthly, by_class, status)
    print(f"Charts saved in the folder '{OUT_DIR}'.")


if __name__ == "__main__":
    main()
