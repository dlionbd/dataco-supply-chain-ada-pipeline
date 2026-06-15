# Power Automate - planned alert flow

This folder is reserved for the **Power Automate** component of the pipeline.

## Status

**Not yet implemented.** The SQL view that the flow will consume is already
deployed (`v_alert_check`, see `sql/02_create_views.sql`), so the data
contract is locked in.

## Design

A scheduled cloud flow that closes the analytics → action loop.

```
┌──────────────────┐    ┌─────────────────────────┐    ┌──────────────┐
│ Recurrence       │ ─► │ Get rows from           │ ─► │ Condition:   │
│ daily 06:00      │    │ PostgreSQL              │    │ rows > 0?    │
└──────────────────┘    │ SELECT * FROM           │    └──────┬───────┘
                        │ v_alert_check           │           │
                        │ WHERE alert_triggered=1 │           ▼
                        └─────────────────────────┘    ┌──────────────┐
                                                       │ For each     │
                                                       │ region:      │
                                                       │ send email   │
                                                       └──────────────┘
```

## Trigger

`Recurrence` - every 24 hours at 06:00 local time.

## Actions

1. **Get rows (PostgreSQL connector)**
   - Query: `SELECT * FROM v_alert_check WHERE alert_triggered = 1`
2. **Condition** - only continue if any rows returned.
3. **Apply to each** returned row:
   - **Send an email (V2)** to operations:
     - Subject: `⚠️ Supply Chain Alert: <region> - late delivery rate <pct>%`
     - Body: text noting region, breached percentage, link to the Power BI report.

## Why the threshold lives in SQL, not in the flow

The 25 % threshold is part of `v_alert_check` (`CASE WHEN late_pct_last_7d > 25 …`).
Tuning the alert (e.g. raising the bar to 30 % or making it region-specific)
is a one-line change in the view, with no need to redeploy the Power Automate flow.

