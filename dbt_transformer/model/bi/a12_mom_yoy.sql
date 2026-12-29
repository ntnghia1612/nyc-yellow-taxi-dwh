-- Bảng BI a12_mom_yoy (port từ bi.usp_refresh_bi của bản SSIS)
select yr, mth, trips, round(revenue_usd, 0) as revenue_usd,
       round(100.0 * (cast(trips as double) / lag(trips, 1) over (order by yr, mth) - 1), 2) as trips_mom_pct,
       round(100.0 * (cast(revenue_usd as double) / lag(revenue_usd, 1) over (order by yr, mth) - 1), 2) as revenue_mom_pct,
       round(100.0 * (cast(trips as double) / lag(trips, 12) over (order by yr, mth) - 1), 2) as trips_yoy_pct,
       round(100.0 * (cast(revenue_usd as double) / lag(revenue_usd, 12) over (order by yr, mth) - 1), 2) as revenue_yoy_pct
from (select yr, mth, count(*) as trips, sum(total_amount) filter (where fare_ok) as revenue_usd from {{ ref('v_trip') }} group by yr, mth) as m
