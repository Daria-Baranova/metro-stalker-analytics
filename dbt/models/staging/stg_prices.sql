select
    appid,
    country,
    name as game_name,
    is_free,
    coming_soon,
    release_date as release_date_text,
    currency,
    (price_initial / 100.0)::numeric(10, 2) as price_initial_local,
    (price_final / 100.0)::numeric(10, 2) as price_final_local,
    discount_percent,
    loaded_at
from {{ source('bronze', 'steam_appdetails') }}