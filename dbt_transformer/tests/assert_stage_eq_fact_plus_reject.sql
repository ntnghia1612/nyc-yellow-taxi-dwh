-- Mỗi tháng đã nạp: số dòng parquet = dòng fact + dòng bị loại (không dòng nào rơi mất khi nối chiều).
with s as (select src_month, count(*) as n from {{ ref('stg_yellow_trips') }} group by 1),
     f as (select src_month, count(*) as n from {{ ref('fact_trip') }} group by 1),
     r as (select src_month, count(*) as n from {{ ref('reject_trip') }} group by 1)
select s.src_month, s.n as stage_rows, f.n as fact_rows, coalesce(r.n, 0) as reject_rows
from s join f using (src_month) left join r using (src_month)
where s.n <> f.n + coalesce(r.n, 0)
