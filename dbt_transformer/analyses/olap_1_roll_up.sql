-- OLAP 1 - ROLL-UP: gộp dần từ Tháng lên Quý rồi Năm (bỏ bớt chi tiết thời gian), các chiều khác để ALL.
-- Chạy:  dbt show -s olap_1_roll_up --limit 100
select date_level, yr, qtr, mth,
       trips,
       round(revenue_fare_ok / 1e6, 2) as doanh_thu_trieu_usd
from {{ ref('cube_trip') }}
where borough = 'ALL' and ratecode = 'ALL' and payment_group = 'ALL' and vendor = 'ALL'
  and date_level in ('Month', 'Quarter', 'Year')
order by yr, case date_level when 'Year' then 0 when 'Quarter' then 1 else 2 end, qtr, mth
