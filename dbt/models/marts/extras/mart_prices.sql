with latest_usd_rate as (
    select uah_per_unit
    from {{ ref('stg_nbu_rates') }}
    where currency = 'USD'
    order by rate_date desc
    limit 1
)

select
    prices.appid,
    prices.country,
    prices.game_name,
    prices.currency,
    prices.price_initial_local,
    prices.price_final_local,
    prices.discount_percent,
    round(
        case prices.currency
            when 'USD' then prices.price_final_local
            when 'UAH' then prices.price_final_local / latest_usd_rate.uah_per_unit
        end,
        2
    ) as price_final_usd,
    prices.loaded_at
from {{ ref('stg_prices') }} as prices
left join latest_usd_rate on true