# dbt_thelook

A dbt project that turns the public **TheLook eCommerce** dataset into analytics-ready tables on BigQuery.

TheLook is a fictional online clothing store published by Google at `bigquery-public-data.thelook_ecommerce`. It is regenerated daily, so it behaves like a live source.

## How it works

The project has two layers:

```
bigquery-public-data.thelook_ecommerce        staging (views)          marts (tables)

orders ──────────────────────────────► stg_orders ─────────────────────────► fct_orders ──► dim_users
                                                                                  │              │
                                                                                  └──► monthly_sales ◄┘
order_items ─────────────────────────► stg_order_items ──┐                       ▲              ▲
products ────────────────────────────► stg_products ─────┴──► fct_order_items ───┘              │
                                       stg_products ─────────► dim_products                     │
users ───────────────────────────────► stg_users ───────────────────────────────────────────────┘
```

### Staging (`models/staging`, built as views)

There is one model per source table. These models only select columns and rename them, for example `id` → `order_item_id`. They apply no business logic, so they stay cheap and easy to trust.

| Model | Grain |
|---|---|
| `stg_orders` | one row per order |
| `stg_order_items` | one row per order item |
| `stg_products` | one row per product |
| `stg_users` | one row per customer |

The sources are declared in `models/staging/__sources.yml`.

### Marts (`models/marts`, built as tables)

These are the business-facing models, ready for BI tools and ad-hoc analysis.

| Model | Grain | What it adds |
|---|---|---|
| `fct_order_items` | one row per order item | product cost, `gross_margin`, `is_revenue` flag |
| `fct_orders` | one row per order | item count, order amount, cost and gross margin aggregated from items |
| `dim_products` | one row per product | `unit_margin` and `unit_margin_pct` |
| `dim_users` | one row per customer | first/last order date, order counts, `lifetime_value` |
| `monthly_sales` | one row per month | orders, items, customers, new customers, revenue, margin, avg order value, return and cancellation rates |

**Revenue rule:** an item or order with status `Cancelled` or `Returned` is not revenue (`is_revenue = false`). `lifetime_value` in `dim_users` and the revenue metrics in `monthly_sales` only count orders that are revenue. In `monthly_sales`, orders belong to the month they were created, and `is_current_month` marks the month whose numbers are still partial.

### Data tests

The tests are defined in `_stg_models.yml` and `_marts_models.yml`:

- primary keys are `unique` and `not_null` in every model
- `relationships` checks: every item has a valid order and product, and every order has a valid customer
- `accepted_values` on order status
- `equal_rowcount`: each fact table has exactly as many rows as its staging model
- `monthly_sales.revenue` is never negative

## Getting started

### Prerequisites

- [dbt Fusion](https://docs.getdbt.com/docs/fusion) (developed with 2.0.x)
- A Google Cloud project with BigQuery enabled
- The `gcloud` CLI, authenticated with `gcloud auth application-default login`

### Profile

Add this to `~/.dbt/profiles.yml`, replacing the project id:

```yaml
dbt_thelook:
  target: dev
  outputs:
    dev:
      type: bigquery
      method: oauth
      database: <your-gcp-project-id>
      schema: dbt_dev
      location: US   # the public dataset is in the US multi-region
      threads: 16
```

### Run

```bash
dbt deps        # install dbt_utils
dbt build       # build all models and run all tests
```

Other useful commands:

```bash
dbt build --select staging          # staging layer only
dbt build --select fct_order_items+ # one model and everything downstream
```

### Documentation site

The docs site shows every model, its columns, tests and SQL, plus model-level and column-level lineage:

```bash
dbt compile --static-analysis strict --generate-info-schema  # metadata + column lineage
dbt docs generate --no-compile                               # build the static site in target/
dbt docs serve --port 8080                                   # open http://127.0.0.1:8080
```

`target/` is a self-contained static site, but it also holds compiled SQL. Review it before you host it anywhere public.

## Configuration

These variables are set in `dbt_project.yml`:

| Variable | Default | Purpose |
|---|---|---|
| `enable_incremental` | `false` | Build `fct_order_items` as an incremental model instead of a table |
| `order_items_lookback_days` | `14` | Days reprocessed on each incremental run |

### About the incremental mode

`fct_order_items` contains incremental logic: it merges on `order_item_id` and is partitioned by day of `created_at`. The logic is **off by default**, because the BigQuery sandbox (a project without billing) does not allow `MERGE`. Partitioning is turned off along with it, because the sandbox deletes partitions older than 60 days, which would silently drop most of the history. With billing enabled, turn it on:

```bash
dbt build --vars '{enable_incremental: true}'
```

The lookback window exists because of two quirks in the source data:

- an item's status can change up to ~10 days after it is created, and cancellations have no timestamp
- the generated data includes timestamps in the future

A simple `created_at > max(created_at)` filter would therefore miss updates. Instead, each run reprocesses the last `order_items_lookback_days` days, counted back from the latest `created_at` already loaded, and the merge overwrites those rows.

## Project structure

```
dbt_thelook/
├── dbt_project.yml
├── packages.yml
└── models/
    ├── staging/
    │   ├── __sources.yml
    │   ├── _stg_models.yml
    │   └── stg_*.sql
    └── marts/
        ├── _marts_models.yml
        ├── dim_*.sql
        └── fct_*.sql
```
