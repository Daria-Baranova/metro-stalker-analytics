with segments as (
    select language as segment from {{ ref('dim_language') }}
    union all
    select 'eu5' as segment
),

overlap as (
    select * from {{ ref('mart_overlap') }}
    where activity_group = 'all'
),

joined as (
    -- left join: сегмент без даних не зникає, а отримує «Мало даних»
    select
        segments.segment,
        overlap.lift,
        overlap.lift_ci_low,
        overlap.lift_ci_high,
        overlap.z,
        overlap.p_value,
        satisfaction.delta_pp,
        satisfaction.delta_pp_ci_low,
        satisfaction.delta_pp_ci_high,
        coalesce(audience.audience_not_played, 0) as audience_not_played,
        coalesce(overlap.n_s, 0) as n_s,
        coalesce(overlap.x_s, 0) as x_s,
        coalesce(overlap.n_f, 0) as n_f,
        coalesce(overlap.x_f, 0) as x_f,
        coalesce(satisfaction.n_c, 0) as n_c,
        coalesce(satisfaction.x_c, 0) as x_c,
        coalesce(satisfaction.n_o, 0) as n_o,
        coalesce(satisfaction.x_o, 0) as x_o
    from segments
    left join overlap on segments.segment = overlap.segment
    left join {{ ref('mart_satisfaction') }} as satisfaction
        on segments.segment = satisfaction.segment
    left join {{ ref('int_audience') }} as audience
        on segments.segment = audience.segment
),

checks as (
    select
        *,
        (
            least(n_s, n_f, n_c, n_o) < {{ var('min_group_n') }}
            or least(x_s, x_f, x_c, x_o) < {{ var('min_group_x') }}
            or least(n_s - x_s, n_f - x_f, n_c - x_c, n_o - x_o) < {{ var('min_group_x') }}
        ) as is_low_data,
        coalesce(
            lift >= {{ var('lift_threshold') }}
            and abs(z) >= {{ var('z_bonferroni') }},
            false
        ) as condition_a,
        coalesce(delta_pp >= {{ var('satisfaction_delta_pp') }}, false) as condition_b
    from joined
),

labeled as (
    select
        *,
        case
            when is_low_data then 'Low data'
            when condition_a and condition_b then 'Yes'
            when condition_a then 'Test'
            else 'No'
        end as label
    from checks
),

scenario as (
    select
        max(label) filter (where segment = 'english') as english_label,
        max(label) filter (where segment = 'eu5') as eu5_label
    from labeled
),

fallback as (
    -- Low data takes the decision of the EU-5 row
    select
        labeled.*,
        scenario.english_label,
        case when labeled.label = 'Low data' then scenario.eu5_label else labeled.label end
            as base_label
    from labeled
    cross join scenario
),

effective as (
    -- english = No → hypothesis failed → Yes only as an A/B test
    select
        *,
        case when base_label = 'Yes' and english_label = 'No' then 'Test' else base_label end
            as action_label
    from fallback
)

select
    effective.segment,
    effective.label,
    case
        when effective.label = 'Low data' then 'As EU-5: ' || actions.action
        else actions.action
    end as action,
    case when effective.condition_a then 'A ✓' else 'A ✗' end
        || ' · '
        || case when effective.condition_b then 'B ✓' else 'B ✗' end as reason,
    labels.priority,
    effective.lift,
    effective.lift_ci_low,
    effective.lift_ci_high,
    effective.z,
    effective.p_value,
    effective.delta_pp,
    effective.delta_pp_ci_low,
    effective.delta_pp_ci_high,
    effective.audience_not_played,
    effective.n_s,
    effective.n_f,
    effective.n_c,
    effective.n_o
from effective
inner join {{ ref('decision_labels') }} as labels
    on effective.label = labels.label
inner join {{ ref('decision_labels') }} as actions
    on effective.action_label = actions.label