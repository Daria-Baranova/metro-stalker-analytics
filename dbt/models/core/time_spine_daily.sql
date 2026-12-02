select day::date as date_day
from generate_series('2014-01-01'::date, '{{ var("analysis_end_date") }}'::date, interval '1 day') as day