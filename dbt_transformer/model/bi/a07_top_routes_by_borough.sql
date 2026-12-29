-- Bảng BI a07_top_routes_by_borough (port từ bi.usp_refresh_bi của bản SSIS)
select pu_borough, pu_zone, do_zone, trips, revenue_usd, rk
from (
    select pu_borough, pu_zone, do_zone, count(*) as trips, round(sum(total_amount) filter (where fare_ok), 0) as revenue_usd,
           row_number() over (partition by pu_borough order by count(*) desc, pu_zone, do_zone) as rk
    from {{ ref('v_trip') }} where pu_zone is not null and do_zone is not null
    group by pu_borough, pu_zone, do_zone
) as x
where rk <= 10
