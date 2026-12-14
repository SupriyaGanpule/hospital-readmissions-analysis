# Hospital Readmissions: Where Should We Act First?

An analysis of the CMS **Hospital Readmissions Reduction Program (HRRP), FY 2026**: 3,055 hospitals, 6 conditions, patients discharged July 2021 to June 2024.

Medicare cuts payments to hospitals whose patients come back within 30 days more often than expected. This project asks the question a health system, state quality office or payer actually faces: **with limited resources, which conditions, hospitals and kinds of hospitals should we focus on first?**

## Key findings

| # | Finding | So what |
|---|---|---|
| 1 | **Heart failure and pneumonia cause 77%** of all excess readmissions. Surgical conditions cause under 6%. | Put readmission money there first. |
| 2 | **The problem is concentrated.** The top 100 hospitals (5%) hold 33% of the excess, and the top 500 hold 73%. | Target a few hundred hospitals, not all of them. |
| 3 | **Problems are hospital-wide.** A hospital that's worse on one medical condition tends to be worse on the others. "Worse on 5 or 6 of 6" happens about twice as often as chance would produce. | Fund hospital-wide transitional care, not one program per condition. |
| 4 | **Star ratings track readmissions.** 1-star hospitals are worse than expected on 72% of results, 5-star hospitals on 31%. | A free, public early-warning screen. |
| 5 | **For-profit hospitals do worse.** They are worse than expected on 55% of results, compared with 46% for non-profits. | A useful screening factor. |
| 6 | **Geography matters.** MA, NJ, FL and IL are worst, and the Mountain West and Upper Midwest are best. Yet the top "role model" hospitals (NYU Langone, Mass General, Morristown) sit in the worst states. | Pair struggling hospitals with nearby high performers. |
| ! | **Data trap:** small hospitals look 99% "bad", but only because CMS hides their counts unless readmissions are high. | Always ask why a row is in the data. |

**Excess Readmission Ratio (ERR)** = a hospital's predicted readmission rate ÷ the expected rate for an average hospital with the same kind of patients. 1.00 = as expected, above 1 = worse.

**Excess readmissions** = `discharges × (predicted rate − expected rate) / 100`: roughly how many more patients came back than at an average hospital.

![Excess readmissions by condition](notebooks/figures/01_excess_by_condition.png)
![Concentration](notebooks/figures/02_concentration.png)

## Project structure

```
HRRP/
├── Data/                     raw CMS CSV files + hrrp.db (built by the script)
├── sql/
│   ├── 01_basic_exploration.sql         SELECT, WHERE, GROUP BY, ORDER BY
│   ├── 02_data_quality.sql              NULLs, CASE WHEN, LEFT JOIN
│   ├── 03_readmission_performance.sql   CTEs, window functions
│   ├── 04_hospital_characteristics.sql  JOINs, HAVING
│   └── 05_priority_list.sql             RANK, PARTITION BY, decision lists
├── notebooks/
│   ├── hrrp_analysis.ipynb   the full analysis: queries, charts, conclusions
│   └── figures/              charts saved by the notebook
├── build_database.py         cleans the CSVs and loads them into SQLite
├── HOSPITAL_Data_Dictionary.pdf
└── requirements.txt
```

## How to run it

```
pip install -r requirements.txt
python build_database.py          # creates Data/hrrp.db
python -m jupyter lab             # open notebooks/hrrp_analysis.ipynb
```

If Jupyter asks for a kernel, pick any Python 3 kernel that has the requirements installed. Each SQL query starts with a `-- name:` line, and the notebook runs it with `run("name")`.
You can also open `Data/hrrp.db` in a SQLite tool such as DB Browser for SQLite and paste any query.

**Requirements:** Python 3, pandas, matplotlib, jupyter. SQLite is built into Python.

## Data cleaning decisions

- **Hospital IDs** in the general-information file had lost their leading zeros (`10001` vs `010001`). After padding them back, 98.8% of program hospitals match.
- **Footnotes 1, 5 and 7** mean CMS published no ratio, so those rows are excluded. **Footnote 29** means a ratio based on partial data, so those rows are kept.
- **"Too Few to Report"** (fewer than 11 readmissions) becomes NULL with a flag. These rows still have a ratio but are left out of patient-count totals.
- **"Not Available" star ratings** become NULL.

## Limitations

- **ERR > 1 is not the exact penalty rule.** CMS compares each hospital with peers serving similar shares of dual-eligible patients and applies a payment formula.
- **Excess-readmission totals leave out the small results whose counts CMS hid**, so they are a slight undercount.
- **The data covers Medicare patients only**, July 2021 to June 2024, which includes COVID-affected months.
- **Ownership and geography findings are associations, not proof of cause.**

## Source

CMS Provider Data Catalog (Hospitals): *FY 2026 Hospital Readmissions Reduction Program – Hospital* and *Hospital General Information*.
