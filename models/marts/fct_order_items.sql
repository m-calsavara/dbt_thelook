with order_items as (
    select * from {{ ref('stg_order_items') }}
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
