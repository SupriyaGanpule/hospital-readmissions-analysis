"""
build_database.py
-----------------
Step 1 of the project. Reads the two raw CMS CSV files in Data/, cleans them,
and loads them into a SQLite database: Data/hrrp.db

Run it from the project folder:
    python build_database.py

Cleaning decisions (see README.md for why):
  * Facility IDs are kept as 6-character TEXT. The General Information file
    dropped leading zeros (10001 instead of 010001), so we pad them back.
  * "Too Few to Report" readmission counts become NULL, with a 0/1 flag.
  * "Not Available" star ratings become NULL.
  * Rows with footnote 1, 5 or 7 have no ratio -> kept, but err stays NULL.
"""

import sqlite3
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).parent
DATA = ROOT / "Data"
DB_PATH = DATA / "hrrp.db"

HRRP_CSV = DATA / "FY_2026_Hospital_Readmissions_Reduction_Program_Hospital.csv"
INFO_CSV = DATA / "Hospital_General_Information_2.csv"


def to_number(series):
    """Turn text like '137', 'N/A', 'Too Few to Report' into numbers or NaN."""
    return pd.to_numeric(series, errors="coerce")


# ---------------------------------------------------------------- conditions
# A small lookup table: one row per condition the program measures.
conditions = pd.DataFrame(
    [
        ("READM-30-AMI-HRRP", "AMI", "Heart attack (AMI)", "Medical"),
        ("READM-30-HF-HRRP", "HF", "Heart failure", "Medical"),
        ("READM-30-PN-HRRP", "PN", "Pneumonia", "Medical"),
        ("READM-30-COPD-HRRP", "COPD", "COPD", "Medical"),
        ("READM-30-CABG-HRRP", "CABG", "Bypass surgery (CABG)", "Surgical"),
        ("READM-30-HIP-KNEE-HRRP", "HIP-KNEE", "Hip/knee replacement", "Surgical"),
    ],
    columns=["measure_name", "condition_code", "condition_name", "category"],
)

# ---------------------------------------------------------------- readmissions
raw = pd.read_csv(HRRP_CSV, dtype=str)

readmissions = pd.DataFrame(
    {
        "facility_id": raw["Facility ID"].str.zfill(6),
        "facility_name": raw["Facility Name"].str.strip(),
        "state": raw["State"],
        "condition_code": raw["Measure Name"].map(
            conditions.set_index("measure_name")["condition_code"]
        ),
        "discharges": to_number(raw["Number of Discharges"]),
        "footnote": to_number(raw["Footnote"]),
        "err": to_number(raw["Excess Readmission Ratio"]),
        "predicted_rate": to_number(raw["Predicted Readmission Rate"]),
        "expected_rate": to_number(raw["Expected Readmission Rate"]),
        "readmissions": to_number(raw["Number of Readmissions"]),
        "readmissions_too_few": (raw["Number of Readmissions"] == "Too Few to Report").astype(int),
        "start_date": pd.to_datetime(raw["Start Date"], format="%m/%d/%Y").dt.date.astype(str),
        "end_date": pd.to_datetime(raw["End Date"], format="%m/%d/%Y").dt.date.astype(str),
    }
)

# ---------------------------------------------------------------- hospitals
info = pd.read_csv(INFO_CSV, dtype=str)

hospitals = pd.DataFrame(
    {
        "facility_id": info["Facility ID"].str.zfill(6),
        "facility_name": info["Facility Name"].str.strip(),
        "city": info["City/Town"],
        "state": info["State"],
        "zip_code": info["ZIP Code"].str.zfill(5),
        "county": info["County/Parish"],
        "hospital_type": info["Hospital Type"],
        "ownership": info["Hospital Ownership"],
        "emergency_services": (info["Emergency Services"] == "Yes").astype(int),
        "overall_rating": to_number(info["Hospital overall rating"]),
        "mort_better": to_number(info["Count of MORT Measures Better"]),
        "mort_worse": to_number(info["Count of MORT Measures Worse"]),
        "safety_better": to_number(info["Count of Safety Measures Better"]),
        "safety_worse": to_number(info["Count of Safety Measures Worse"]),
        "readm_better": to_number(info["Count of READM Measures Better"]),
        "readm_worse": to_number(info["Count of READM Measures Worse"]),
    }
)

# Simpler ownership groups, easier to compare than 12 categories.
ownership_group = {
    "Proprietary": "For-profit",
    "Physician": "For-profit",
    "Voluntary non-profit - Private": "Non-profit",
    "Voluntary non-profit - Other": "Non-profit",
    "Voluntary non-profit - Church": "Non-profit",
}
hospitals["ownership_group"] = (
    hospitals["ownership"].map(ownership_group).fillna("Government / other")
)

# ---------------------------------------------------------------- write to SQLite
DB_PATH.unlink(missing_ok=True)
with sqlite3.connect(DB_PATH) as con:
    con.executescript(
        """
        CREATE TABLE conditions (
            measure_name   TEXT,
            condition_code TEXT PRIMARY KEY,
            condition_name TEXT,
            category       TEXT
        );
        CREATE TABLE hospitals (
            facility_id TEXT PRIMARY KEY, facility_name TEXT, city TEXT,
            state TEXT, zip_code TEXT, county TEXT, hospital_type TEXT,
            ownership TEXT, emergency_services INTEGER, overall_rating INTEGER,
            mort_better INTEGER, mort_worse INTEGER,
            safety_better INTEGER, safety_worse INTEGER,
            readm_better INTEGER, readm_worse INTEGER, ownership_group TEXT
        );
        CREATE TABLE readmissions (
            facility_id TEXT, facility_name TEXT, state TEXT,
            condition_code TEXT REFERENCES conditions(condition_code),
            discharges INTEGER, footnote INTEGER, err REAL,
            predicted_rate REAL, expected_rate REAL, readmissions INTEGER,
            readmissions_too_few INTEGER, start_date TEXT, end_date TEXT,
            PRIMARY KEY (facility_id, condition_code)
        );
        """
    )
    conditions.to_sql("conditions", con, if_exists="append", index=False)
    hospitals.to_sql("hospitals", con, if_exists="append", index=False)
    readmissions.to_sql("readmissions", con, if_exists="append", index=False)

    for table in ["conditions", "hospitals", "readmissions"]:
        n = con.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        print(f"{table:<13} {n:>6,} rows")

print(f"\nDatabase written to {DB_PATH}")
