{{
    config(
        materialized=('incremental' if var('enable_incremental', false) else 'table'),
        incremental_strategy='merge',
        unique_key='order_item_id',
        on_schema_change='append_new_columns',
        partition_by={'field': 'created_at', 'data_type': 'timestamp', 'granularity': 'day'},
        cluster_by=['order_id']
    )
}}

-- Incremental desligado por padrão: o sandbox do BigQuery (sem billing) não
-- permite MERGE. Com billing ativo, defina `enable_incremental: true` em
-- dbt_project.yml (vars) ou rode com --vars '{enable_incremental: true}'.
--
-- O status de um item muda até ~10 dias após a criação (envio, entrega,
-- devolução, cancelamento sem timestamp). Por isso, a cada execução
-- reprocessamos uma janela de `order_items_lookback_days` dias contada a
-- partir do maior created_at já carregado, e o merge sobrescreve as linhas.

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
