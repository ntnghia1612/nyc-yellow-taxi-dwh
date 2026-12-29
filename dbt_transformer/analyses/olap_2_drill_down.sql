-- OLAP 2 - DRILL-DOWN: từ Năm 2025 khoan xuống Quý, xuống Tháng của quý 2, rồi xuống Quận trong tháng 5/2025.
-- Chạy:  dbt show -s olap_2_drill_down --limit 100
with c as (select * from {{ ref('cube_trip') }})
select '1 Nam 2025' as buoc, cast(null as varchar) as chi_tiet, trips, round(revenue_fare_ok / 1e6, 2) as doanh_thu_trieu_usd
from c where date_level = 'Year' and yr = 2025 and borough = 'ALL' and ratecode = 'ALL' and payment_group = 'ALL' and vendor = 'ALL'
union all
select '2 Quy', 'Q' || qtr, trips, round(revenue_fare_ok / 1e6, 2)
from c where date_level = 'Quarter' and yr = 2025 and borough = 'ALL' and ratecode = 'ALL' and payment_group = 'ALL' and vendor = 'ALL'
union all
select '3 Thang cua Q2', '2025-' || lpad(cast(mth as varchar), 2, '0'), trips, round(revenue_fare_ok / 1e6, 2)
from c where date_level = 'Month' and yr = 2025 and qtr = 2 and borough = 'ALL' and ratecode = 'ALL' and payment_group = 'ALL' and vendor = 'ALL'
union all
select '4 Quan trong 2025-05', borough, trips, round(revenue_fare_ok / 1e6, 2)
from c where date_level = 'Month' and yr = 2025 and mth = 5 and borough <> 'ALL' and ratecode = 'ALL' and payment_group = 'ALL' and vendor = 'ALL'
order by 1, 2
