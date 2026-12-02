with orders as (
    select * from {{ ref('stg_orders') }}
),

order_items as (
    select * from {{ ref('fct_order_items') }}
),

order_totals as (
    select
        order_id,
        count(*) as item_count,
        sum(sale_price) as order_amount,
        sum(cost) as order_cost,
        sum(gross_margin) as order_gross_margin
    from order_items
    group by order_id
)

select
    orders.order_id,
    orders.user_id,
    orders.status,
    orders.created_at,
    orders.shipped_at,
    orders.delivered_at,
    orders.returned_at,
    coalesce(order_totals.item_count, 0) as item_count,
    coalesce(order_totals.order_amount, 0) as order_amount,
    coalesce(order_totals.order_cost, 0) as order_cost,
    coalesce(order_totals.order_gross_margin, 0) as order_gross_margin,
    orders.status not in ('Cancelled', 'Returned') as is_revenue
from orders
left join order_totals
    on orders.order_id = order_totals.order_id
