-- Cổng B1: tổng dòng staging phải = 89.892.322 (88.281.614 giữ lại + 1.610.708 bị loại), 24 tháng.
-- Chạy:  dbt show -s check_staging_rows --limit 30
select src_month, count(*) as so_dong, sum(count(*)) over () as tong
from {{ ref('stg_yellow_trips') }}
group by src_month
order by src_month
