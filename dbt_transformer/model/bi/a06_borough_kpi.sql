-- Bảng BI a06_borough_kpi (port từ bi.usp_refresh_bi của bản SSIS)
select pu_borough as borough, count(*) as trips, round(sum(total_amount) filter (where fare_ok), 0) as revenue_usd,
       round(avg(total_amount) filter (where fare_ok), 2) as avg_total_usd,
       round(avg(trip_distance) filter (where dist_ok), 2) as avg_distance_mi,
       round(sum(trip_distance) filter (where speed_ok) / nullif(sum(dur / 3600.0) filter (where speed_ok), 0), 2) as avg_speed_mph
from {{ ref('v_trip') }} group by pu_borough
