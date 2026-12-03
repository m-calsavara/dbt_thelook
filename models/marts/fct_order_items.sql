{% set incremental_enabled = var('enable_incremental', false) %}

{{
    config(
        materialized=('incremental' if incremental_enabled else 'table'),
        incremental_strategy='merge',
        unique_key='order_item_id',
        on_schema_change='append_new_columns',
        partition_by=(
            {'field': 'created_at', 'data_type': 'timestamp', 'granularity': 'day'}
            if incremental_enabled else none
        ),
        cluster_by=['order_id']
    )
}}

-- Incremental is off by default: the BigQuery sandbox (no billing) does not
-- allow MERGE. With billing enabled, set `enable_incremental: true` in
-- dbt_project.yml (vars) or run with --vars '{enable_incremental: true}'.
--
-- Partitioning is tied to the same flag: the sandbox expires partitions older
-- than 60 days, which would silently delete most of the history.
--
-- An item's status can change up to ~10 days after creation (shipped,
-- delivered, returned, or cancelled with no timestamp). So each run
-- reprocesses a window of `order_items_lookback_days` days counted back from
-- the latest created_at already loaded, and the merge overwrites those rows.

with order_items as (
    select * from {{ ref('stg_order_items') }}
    {% if is_incremental() %}
    where created_at >= (
        select timestamp_sub(max(created_at), interval {{ var('order_items_lookback_days') }} day)
        from {{ this }}
    )
    {% endif %}
),

products as (
    select * from {{ ref('stg_products') }}
)

select
    order_items.order_item_id,
    order_items.order_id,
    order_items.user_id,
    order_items.product_id,
    order_items.status,
    order_items.created_at,
    order_items.shipped_at,
    order_items.delivered_at,
    order_items.returned_at,
    order_items.sale_price,
    products.cost,
    order_items.sale_price - products.cost as gross_margin,
    order_items.status not in ('Cancelled', 'Returned') as is_revenue
from order_items
left join products
    on order_items.product_id = products.product_id
