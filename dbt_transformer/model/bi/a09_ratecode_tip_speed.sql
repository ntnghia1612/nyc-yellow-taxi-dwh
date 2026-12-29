-- Bảng BI a09_ratecode_tip_speed (port từ bi.usp_refresh_bi của bản SSIS)
select ratecode, count(*) as trips,
       round(100.0 * count(*) filter (where payment_key = 1) / count(*), 2) as pct_card,
       round(100.0 * sum(tip_amount) filter (where payment_key = 1 and fare_ok)
             / nullif(sum(fare_amount) filter (where payment_key = 1 and fare_ok), 0), 2) as tip_pct_of_fare,
       round(sum(trip_distance) filter (where speed_ok) / nullif(sum(dur / 3600.0) filter (where speed_ok), 0), 2) as avg_speed_mph,
       round(avg(dur / 60.0) filter (where VendorID <> 7 and dur between 60 and 10800), 1) as avg_minutes
from {{ ref('v_trip') }} group by ratecode
