select
    product_id,
    name as product_name,
    brand,
    category,
    department,
    sku,
    cost,
    retail_price,
    retail_price - cost as unit_margin,
    safe_divide(retail_price - cost, retail_price) as unit_margin_pct,
    distribution_center_id
from {{ ref('stg_products') }}
