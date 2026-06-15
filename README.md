# Supply Chain ADA Pipeline

> End-to-end analytics pipeline on a 180k-row supply chain dataset:
> **Python ETL → PostgreSQL warehouse → SQL analytics layer → Power BI dashboard → (planned) Power Automate alert flow.**
> Built to demonstrate the Automation, Digitization and Analytics (ADA) workflow on the Microsoft Power Platform plus an open-source data stack.

---

## Dashboard preview

| Executive Overview | Operational Drill-down |
|---|---|
| ![Overview](powerbi/screenshots/overview.png) | ![Drilldown](powerbi/screenshots/drilldown.png) |

*Two-page Power BI report. Page 1 is the executive scorecard (KPI cards, world map of late-delivery rates, top categories, monthly trend, slicers). Page 2 is the operational drill-down (latest delayed orders, region × category heatmap, distribution of delays, time-intelligence KPIs).*



---

## Architecture

```mermaid
flowchart LR
    A["DataCo CSV<br/>~180k rows"] --> B["Python ETL<br/>pandas + SQLAlchemy"]
    B --> C[("PostgreSQL 16<br/>Docker")]
    C --> D["SQL analytics layer<br/>fact table + 5 views"]
    D --> E["Power BI dashboard<br/>2 pages, custom DAX"]
    D -. planned .-> F["Power Automate<br/>daily email alerts"]

    style F stroke-dasharray: 5 5,stroke:#888,color:#666
```

### Why this architecture

Power BI alone could have absorbed the entire workload through Power Query and DAX. The split across layers is deliberate:

- **Python ETL** keeps transformation logic version-controlled, diff-able, and easy to test - Power Query M is none of those things.
- **PostgreSQL warehouse** mirrors the real corporate pattern (Power BI doesn't read raw CSVs in production; it reads from a warehouse).
- **SQL views as a semantic layer** pre-aggregate stable reference data (regional KPIs, category rankings, alert checks) - fast for the BI engine, reusable by other tools (notably Power Automate).
- **DAX measures** stay in Power BI for the metrics that must react dynamically to slicers (time-intelligence: YoY, rolling 7-day).
- **Power Automate** (planned, see [Roadmap](#roadmap)) closes the analytics → action loop by querying the alert view daily and emailing operations on threshold breaches.

The trade-off worth defending in an interview: *pre-aggregation in SQL is faster and reusable but static; DAX is slower and BI-only but dynamic. Splitting along that axis is the whole point of a warehouse + BI stack.*

---

## Tech stack

| Layer | Technology |
|---|---|
| Ingestion / ETL | Python 3.x, pandas, SQLAlchemy, psycopg2 |
| Storage         | PostgreSQL 16, Docker / Docker Compose     |
| Analytics layer | SQL (CTEs, window functions, date arithmetic) |
| Visualization   | Power BI Desktop, DAX, custom JSON theme   |
| Automation      | Power Automate (planned)                   |
| Source data     | [DataCo Smart Supply Chain](https://www.kaggle.com/datasets/shashwatwork/dataco-smart-supply-chain-for-big-data-analysis) (Kaggle) |

---

## Repository structure

```
dataco-supply-chain-ada-pipeline/
├── README.md                 ← you are here
├── LICENSE                   ← MIT
├── .gitignore
├── Makefile                  ← `make setup` on macOS / Linux
├── setup.ps1                 ← `.\setup.ps1 setup` on Windows
├── docker-compose.yml        ← 1-command Postgres setup
├── data/
│   └── README.md             ← link to Kaggle, how to download
├── python/
│   ├── etl.py                ← CSV → clean → load to Postgres
│   └── requirements.txt
├── sql/
│   ├── 01_create_table.sql   ← fact_orders + indexes
│   └── 02_create_views.sql   ← 5 analytical views
├── powerbi/
│   ├── Dashboard.pbix        ← the report
│   ├── theme.json            ← custom executive theme
│   └── screenshots/
│       └── README.md
└── power_automate/
    └── README.md             ← roadmap / planned flow
```

---

## How to reproduce

### Prerequisites

- Docker Desktop
- Python 3.10+
- Power BI Desktop (Windows)

### Fast path (one command)

After cloning the repo and placing the dataset in `data/`:

```bash
# macOS / Linux
make setup
```

```powershell
# Windows (PowerShell)
.\setup.ps1 setup
```

Both scripts: start the Postgres container, wait for it to be ready, create a Python virtualenv, install requirements, run `etl.py`, then apply both SQL files. Other targets available: `db-up`, `db-down`, `etl`, `sql`, `reset`, `clean` - run `make help` or `.\setup.ps1 help` for the full list.

After setup completes, open `powerbi/Dashboard.pbix` in Power BI Desktop, refresh the data source, and apply the theme: **View → Themes → Browse for themes → `powerbi/theme.json`**.

### Manual steps (if you'd rather see what's happening)

```bash
# 1. Clone the repo
git clone https://github.com/dlionbd/dataco-supply-chain-ada-pipeline.git
cd dataco-supply-chain-ada-pipeline

# 2. Start PostgreSQL
docker compose up -d

# 3. Download the dataset
# Go to https://www.kaggle.com/datasets/shashwatwork/dataco-smart-supply-chain-for-big-data-analysis
# Put DataCoSupplyChainDataset.csv into data/

# 4. Install Python deps and run the ETL
python -m venv .venv
# Windows:
.\.venv\Scripts\Activate.ps1
# macOS/Linux:
# source .venv/bin/activate
pip install -r python/requirements.txt
python python/etl.py

# 5. Build the analytics layer in PostgreSQL
docker exec -i dataco-pg psql -U dataco -d supply_chain < sql/01_create_table.sql
docker exec -i dataco-pg psql -U dataco -d supply_chain < sql/02_create_views.sql

# 6. Open the dashboard
# Open powerbi/Dashboard.pbix in Power BI Desktop, refresh the data source.
# Apply the theme: View → Themes → Browse for themes → powerbi/theme.json
```

---

## Key SQL patterns used

The analytics layer (`sql/02_create_views.sql`) demonstrates idioms a working analytics engineer is expected to reach for:

- **CTEs (`WITH …`)** in `v_alert_check` - keeps the rolling-window subquery readable and reusable.
- **Window functions (`RANK() OVER (…)`)** in `v_category_ranking` - two simultaneous rankings (by sales and by lateness) in a single query, no self-join required.
- **Date arithmetic (`DATE_TRUNC`, `INTERVAL`)** - month-bucketing for trends, dynamic 7-day rolling window for the alert.
- **Indexes on filter columns** - small touch in `01_create_table.sql`, but the kind of thing that makes a junior look senior.
- **PII discipline** - the ETL drops customer email/password/name/address columns *before* they reach the warehouse, not in a downstream view.

---

## Key DAX measures

Defined inside `powerbi/Dashboard.pbix`:

| Measure | Pattern | Why it matters |
|---|---|---|
| `Total Sales`, `Total Orders`, `Avg Delivery Days` | Basic aggregates | Foundation of every executive dashboard. |
| `Late Delivery %` | `DIVIDE(SUM(was_late), COUNTROWS, 0)` with `%` format | Safe division; idiomatic DAX returns 0–1 and formats as percent. |
| `Sales YoY %` | `CALCULATE(...) + SAMEPERIODLASTYEAR(...)` | **Time intelligence** - modifies filter context to compare to last year. |
| `Late Deliveries Last 7 Days` | `CALCULATE(SUM, DATESINPERIOD(MAX(date), -7, DAY))` | **Rolling window** - `MAX(order_date)` as anchor, not `TODAY()`, because the dataset is historical. |

---

## Roadmap

### Power Automate alert flow (planned)

A daily cloud flow that closes the analytics → action loop:

1. **Trigger:** scheduled `Recurrence`, daily at 06:00.
2. **Action:** query `v_alert_check` via the PostgreSQL connector - `SELECT * FROM v_alert_check WHERE alert_triggered = 1`.
3. **Condition:** if any rows returned.
4. **For each region:** send an email to operations with the region name, the breached late-delivery percentage, and a link back to the Power BI report.

The threshold (currently 25 % over the last 7 days) lives in `v_alert_check`, not in the flow, so tuning the alert is a one-line SQL change without touching the automation.

See [`power_automate/README.md`](power_automate/README.md) for the planned flow design.

### Additional ideas

- Add a Power Apps screen for operations to acknowledge alerts in-app.
- Replace the local Postgres container with a hosted instance (Supabase / Neon) so the dashboard can refresh against a cloud source via Power BI Service.
- Add dbt for the SQL layer once views start needing tests and lineage tracking.

---

## License

[MIT](LICENSE)

## Author

**Dawid Bałdyga**
- LinkedIn: <https://www.linkedin.com/in/dawid-baldyga-/>
- GitHub: [@dlionbd](https://github.com/dlionbd)
- Email: dawidballdyga@gmail.com

Applied Computer Science student at Warsaw University of Technology · Financial Crime Prevention Analyst at ING Hubs Poland.

Feedback, questions, and pull requests welcome.
