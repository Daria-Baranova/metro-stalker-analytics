-- Таблиця рішень: рівно 8 сегментів (7 мов + «5 мов ЄС»), жоден не зникає
select count(*) as segments
from {{ ref('mart_decision') }}
having count(*) <> 8