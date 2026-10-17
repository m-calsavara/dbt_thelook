with source as (
    select * from {{ source('thelook', 'products') }}
)

select
    id as product_id,
    name,
    brand,
    category,
    department,
    sku,
    cost,
    retail_price,
    distribution_center_id
from source
