-- OLAP 4 - DICE: chọn một khối con theo NHIỀU chiều: năm 2025, quận Manhattan và Queens, mã giá cước Standard và JFK, theo quý.
-- Chạy:  dbt show -s olap_4_dice --limit 100
select qtr, borough, ratecode, trips,
       round(revenue_fare_ok / nullif(trips_fare, 0), 2) as gia_moi_chuyen_usd,
       round(100.0 * tip_card / nullif(fare_card, 0), 2)  as ty_le_bo_tren_cuoc_the_pct
from {{ ref('cube_trip') }}
where date_level = 'Quarter' and yr = 2025
  and borough in ('Manhattan', 'Queens')
  and ratecode in ('1 Standard rate', '2 JFK')
  and payment_group = 'ALL' and vendor = 'ALL'
order by qtr, borough, ratecode
