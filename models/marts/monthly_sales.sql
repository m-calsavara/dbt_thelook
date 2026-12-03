-- Monthly sales summary. Orders are assigned to the month they were created.
-- Revenue metrics only count orders that are revenue (not cancelled or returned);
-- item and order status always match in the source, so order-level status is enough.

with orders as (
    select * from {{ ref('fct_orders') }}
),

users as (
    select * from {{ ref('dim_users') }}
),

orders_by_month as (
    select
        date_trunc(date(created_at), month) as order_month,
        count(*) as order_count,
        countif(is_revenue) as revenue_order_count,
        countif(status = 'Cancelled') as cancelled_order_count,
        countif(status = 'Returned') as returned_order_count,
        sum(if(is_revenue, item_count, 0)) as items_sold,
        count(distinct if(is_revenue, user_id, null)) as customer_count,
        sum(if(is_revenue, order_amount, 0)) as revenue,
        sum(if(is_revenue, order_cost, 0)) as cost,
        sum(if(is_revenue, order_gross_margin, 0)) as gross_margin
    from orders
    group by order_month
),

new_customers_by_month as (
    select
        date_trunc(date(first_order_at), month) as order_month,
        count(*) as new_customer_count
    from users
    where first_order_at is not null
    group by order_month
)

select
    orders_by_month.order_month,
    orders_by_month.order_month = date_trunc(current_date(), month) as is_current_month,
    orders_by_month.order_count,
    orders_by_month.revenue_order_count,
    orders_by_month.cancelled_order_count,
    orders_by_month.returned_order_count,
    orders_by_month.items_sold,
    orders_by_month.customer_count,
    coalesce(new_customers_by_month.new_customer_count, 0) as new_customer_count,
    orders_by_month.revenue,
    orders_by_month.cost,
    orders_by_month.gross_margin,
    safe_divide(orders_by_month.gross_margin, orders_by_month.revenue) as gross_margin_pct,
    safe_divide(orders_by_month.revenue, orders_by_month.revenue_order_count) as avg_order_value,
    safe_divide(orders_by_month.returned_order_count, orders_by_month.order_count) as return_rate,
    safe_divide(orders_by_month.cancelled_order_count, orders_by_month.order_count) as cancellation_rate
from orders_by_month
left join new_customers_by_month
    on orders_by_month.order_month = new_customers_by_month.order_month
