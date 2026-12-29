-- Bảng BI a04_events (port từ bi.usp_refresh_bi của bản SSIS)
select hr, dow, yr, mth, sum(pickups) as pickups, sum(dropoffs) as dropoffs
from (
    select f.pickup_time_key // 60 as hr, dd.dow_num as dow, dd.year as yr, dd.month_num as mth,
           count(*) as pickups, cast(0 as bigint) as dropoffs
    from {{ ref('fact_trip') }} as f join {{ ref('dim_date') }} as dd on dd.date_key = f.pickup_date_key
    where f.pickup_ts >= timestamp '2024-01-01' and f.pickup_ts < timestamp '2026-01-01'
    group by 1, 2, 3, 4
    union all
    select f.dropoff_time_key // 60, dd.dow_num, dd.year, dd.month_num, cast(0 as bigint), count(*)
    from {{ ref('fact_trip') }} as f join {{ ref('dim_date') }} as dd on dd.date_key = f.dropoff_date_key
    where f.dropoff_ts >= timestamp '2024-01-01' and f.dropoff_ts < timestamp '2026-01-01'
    group by 1, 2, 3, 4
) as ev
group by hr, dow, yr, mth
