-- Bảng BI a07_top_routes (port từ bi.usp_refresh_bi của bản SSIS)
select pu_zone, pu_borough, do_zone, do_borough, count(*) as trips, round(sum(total_amount) filter (where fare_ok), 0) as revenue_usd,
       round(avg(trip_distance) filter (where dist_ok), 2) as avg_distance_mi
from {{ ref('v_trip') }} where pu_zone is not null and do_zone is not null
group by pu_zone, pu_borough, do_zone, do_borough
order by count(*) desc, pu_zone, do_zone
limit 50
