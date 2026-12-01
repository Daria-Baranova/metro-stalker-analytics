-- Відгуків з датою від analysis_end_date бути не повинно: їх відсікає фільтр у stg_reviews
select
    review_id,
    created_date
from {{ ref('fct_reviews') }}
where created_date >= '{{ var("analysis_end_date") }}'::date