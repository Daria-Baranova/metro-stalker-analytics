select
    currency,
    rate_date,
    uah_per_unit::numeric as uah_per_unit,
    loaded_at
from {{ source('bronze', 'nbu_rates') }}