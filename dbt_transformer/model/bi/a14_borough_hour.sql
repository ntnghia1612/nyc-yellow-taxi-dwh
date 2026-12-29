-- Bảng BI a14_borough_hour (port từ bi.usp_refresh_bi của bản SSIS)
select pu_borough as borough, hr, count(*) as trips, round(sum(total_amount) filter (where fare_ok), 0) as revenue_usd,
       round(avg(total_amount) filter (where fare_ok), 2) as avg_total_usd
from {{ ref('v_trip') }} group by pu_borough, hr
