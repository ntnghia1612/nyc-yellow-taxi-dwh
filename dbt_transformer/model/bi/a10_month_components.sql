-- Bảng BI a10_month_components (port từ bi.usp_refresh_bi của bản SSIS)
select yr, mth, count(*) as trips, count(*) filter (where fare_ok) as trips_fare,
       count(distinct d) as days, count(distinct d) filter (where dow in (0, 6)) as weekend_days,
       round(sum(total_amount) filter (where fare_ok), 0) as revenue_usd,
       round(avg(fare_amount) filter (where fare_ok), 3) as fare_pt, round(avg(extra) filter (where fare_ok), 3) as extra_pt,
       round(avg(mta_tax) filter (where fare_ok), 3) as mta_tax_pt, round(avg(tip_amount) filter (where fare_ok), 3) as tip_pt,
       round(avg(tolls_amount) filter (where fare_ok), 3) as tolls_pt, round(avg(improvement_surcharge) filter (where fare_ok), 3) as improvement_pt,
       round(avg(congestion_surcharge) filter (where fare_ok), 3) as congestion_pt, round(avg(Airport_fee) filter (where fare_ok), 3) as airport_pt,
       round(avg(cbd_congestion_fee) filter (where fare_ok), 3) as cbd_pt, round(avg(total_amount) filter (where fare_ok), 3) as total_pt,
       round(avg(trip_distance) filter (where dist_ok), 3) as distance_pt,
       round(sum(dur / 60.0) filter (where VendorID <> 7 and dur between 60 and 10800)
             / nullif(count(*) filter (where VendorID <> 7 and dur between 60 and 10800), 0), 2) as minutes_pt
from {{ ref('v_trip') }} group by yr, mth
