# Home Services Analytics

An end-to-end business analytics portfolio case study by **Trinaraj Das**, using PostgreSQL, Power BI, DAX and a reproducible synthetic home-services marketplace dataset for 2025. This is a simulated project, not an analysis of proprietary company data. The generator deliberately introduces patterns such as weaker providers and additional cancellations in Kolkata in July and August; the findings illustrate analytical methods rather than real market behavior.

## Dashboards

[Open or download the Power BI report (.pbix)](Home_Services_Analytics_Final.pbix)

### Operations overview
![Operations Overview](screenshots/operations_overview.png)

### Customer retention
![Customer Retention](screenshots/customer_retention.png)

## Key findings

| Metric | Result |
|---|---:|
| Total bookings | 4,870 |
| Completed bookings | 4,398 |
| Cancelled bookings | 472 |
| Completion rate | 90.3% |
| Completed net booking value | INR 3,435,006 |
| Estimated platform fees | INR 811,391.99 |
| Average order value | INR 781.04 |
| Rated completed bookings | 3,213 |
| Average observed rating | 4.45 / 5 |
| Eligible customers | 2,019 |
| Repeat customers (90 days) | 832 |
| Repeat rate | 41.2% |

- Referral customers repeat at 52.2%, versus 46.1% for organic acquisition and 29.7% for ads. Evaluate cost per repeat customer before making acquisition-spend decisions; marketing spend is not in the dataset.
- First-booking provider cancellations are associated with a lower 90-day repeat rate (21.7%, n=83) than completed first bookings (41.6%, n=1,825). Trial backup-provider availability and measure outcomes prospectively.
- Salon at Home leads completed net booking value by category; Delhi leads by customer city. Distinguish the value of completed services from the platform's estimated fees.
- October's first-service cohort has only 7 eligible customers, of whom 6 repeated. Its 85.7% rate is highly sensitive to a small denominator.

These results are descriptive, not causal evidence.

## Business insights

| Evidence | Suggested action | How to check that it works |
|---|---|---|
| Providers flagged on January to June data went on to cancel 16.2% of their July to December bookings, against 3.5% for the rest (H7b). | Review the 18 flagged providers first. Ask for their reasons, then offer coaching or send them fewer jobs. | Their provider cancellation rate in the next quarter |
| 21.7% of customers came back after a provider cancelled their first booking, against 41.6% after a completed one. | Trial a backup provider for first bookings. | 90-day repeat rate, with and without the backup |
| Customer cancellations were 7.3% for a wait of three to five days and 12.2% for six days or more. | Trial earlier slots for bookings that would wait three days or more. | Customer cancellation rate in the trial group and in a comparison group |
| The repeat rate was 29.7% for ads and 52.2% for referrals, but marketing spend is not in the data. | Collect spend by channel before moving any budget. | Cost per customer who books again |
| Provider cancellations in Kolkata peaked in one month only, on 60 bookings. | Watch July and August next year before paying for extra supply. | Provider cancellation rate in those months |

## Model and KPI definitions

```mermaid
erDiagram
    CITIES ||--o{ CUSTOMERS : "home city"
    CITIES ||--o{ PROVIDERS : "works in"
    CATEGORIES ||--o{ PROVIDERS : specialises
    CATEGORIES ||--o{ BOOKINGS : "service type"
    CUSTOMERS ||--o{ BOOKINGS : places
    PROVIDERS ||--o{ BOOKINGS : serves
```

The dataset has 4,870 bookings, 2,600 customers, 172 providers, five cities and five categories. The bookings fact joins to customers, providers and categories; customer city is obtained via customers. A separate customer-grain retention fact connects through customers. Alternate provider-city and provider-category paths are inactive to avoid ambiguous filter propagation.

- **Net booking value:** list price minus discount, only for completed bookings.
- **Estimated platform fees:** completed net booking value multiplied by category fee percentage; not profit or net company revenue.
- **Completion rate:** completed / total bookings.
- **90-day repeat rate:** eligible customers with a subsequent completed booking in the defined 90-day service window / all eligible customers. First booking is ordered by booked-on date and booking ID; the first booking outcome can be completed or cancelled. Eligibility requires first-service date on or before 2 October 2025 so the full follow-up fits through 31 December 2025.

## Reproduce the analysis

1. **SQL:** create a PostgreSQL database, run `schema.sql`, import the five base CSV files from `data/`, then run `queries.sql` (create the retention view before H8/H9).
2. **Power BI:** open the standalone `Home_Services_Analytics_Final.pbix` in a compatible version of Power BI Desktop to explore the dashboard immediately. For editable source-controlled development, instead open `Home_Services_Analytics.pbip`. Select Home > Refresh if needed. Both report pages have interactive filters. The six synthetic tables are embedded in the Power Query project to avoid local file paths. The CSVs are also provided separately for SQL and validation; changing those files does not automatically change the embedded snapshot.
3. **Independent validation:** run `python verify_data.py` (Python standard library only). The script recreates the customer retention flags from the bookings source and compares every row with the snapshot, checks keys, and prints the KPI totals. Expected values are recorded in `verified_results.json`.

The visuals are native Power BI report screenshots exported with all filters reset. The figures are from the reproducible synthetic data, not a real company's operations.

## Repository structure

- `Home_Services_Analytics_Final.pbix`: standalone Power BI report.
- `Home_Services_Analytics.pbip`, `.Report/`, `.SemanticModel/`: editable Power BI project (keep together).
- `data/`: original synthetic source tables and retention snapshot.
- `schema.sql`, `queries.sql`: PostgreSQL schema and business queries.
- `generate_data.py`: synthetic dataset generator.
- `verify_data.py`, `verified_results.json`: independent verification.
- `screenshots/`: two full-resolution report views.

## Author

Trinaraj Das | M.Tech Electrical Engineering, NIT Agartala | [LinkedIn](https://www.linkedin.com/in/trinaraj-das-860ab023b)
