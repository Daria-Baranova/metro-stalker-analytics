-- «З них» (x) не може бути більше, ніж «усього» (n)
select segment, activity_group
from {{ ref('int_overlap_counts') }}
where x_s > n_s or x_f > n_f

union all

select segment, 'all' as activity_group
from {{ ref('int_satisfaction_counts') }}
where x_c > n_c or x_o > n_o