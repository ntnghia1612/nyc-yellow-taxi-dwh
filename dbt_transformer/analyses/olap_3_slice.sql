-- OLAP 3 - SLICE: cố định MỘT chiều (quận đón = Manhattan), xem theo tháng, giữ nguyên các chiều còn lại ở ALL.
-- Chạy:  dbt show -s olap_3_slice --limit 100
select yr, mth, trips,
       round(revenue_fare_ok / nullif(trips_fare, 0), 2) as gia_moi_chuyen_usd,
       round(distance_sum / nullif(trips_dist, 0), 2)    as quang_duong_tb_mi,
       round(speed_miles / nullif(speed_hours, 0), 2)    as toc_do_mph
from {{ ref('cube_trip') }}
where date_level = 'Month' and borough = 'Manhattan' and ratecode = 'ALL' and payment_group = 'ALL' and vendor = 'ALL'
order by yr, mth
