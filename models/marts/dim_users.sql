with users as (
    select * from {{ ref('stg_users') }}
),

orders as (
    select * from {{ ref('fct_orders') }}
),

user_orders as (
    select
        user_id,
        min(created_at) as first_order_at,
        max(created_at) as last_order_at,
        count(*) as order_count,
        countif(is_revenue) as revenue_order_count,
        sum(if(is_revenue, order_amount, 0)) as lifetime_value
    from orders
    group by user_id
)

select
    users.user_id,
    users.first_name,
    users.last_name,
    users.email,
    users.age,
    users.gender,
    users.city,
    users.state,
    users.country,
    users.traffic_source,
    users.created_at,
    user_orders.first_order_at,
    user_orders.last_order_at,
    coalesce(user_orders.order_count, 0) as order_count,
    coalesce(user_orders.revenue_order_count, 0) as revenue_order_count,
    coalesce(user_orders.lifetime_value, 0) as lifetime_value
from users
left join user_orders
    on users.user_id = user_orders.user_id
