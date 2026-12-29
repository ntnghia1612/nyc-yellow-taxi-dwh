-- Bước 1 của cube: gộp fact MỘT LẦN đến mức mịn nhất (ngày x quận đón x mã giá cước x nhóm thanh toán x hãng).
-- Chỉ chứa độ đo CỘNG ĐƯỢC. Bước 2 (cube_trip) chạy ROLLUP/CUBE trên bảng nhỏ này thay vì quét lại 88 triệu dòng.
select
    dd.year                         as yr,
    dd.quarter                      as qtr,
    dd.month_num                    as mth,
    dd.full_date                    as d,
    lp.borough_group                as borough,
    rc.ratecode_name                as ratecode,
    pt.payment_group                as payment_group,
    case f.vendor_key when 1 then 'CMT' when 2 then 'VTS' else 'Khác' end as vendor,
    count(*)                                                                   as trips,
    count(*) filter (where tf.fare_ok)                                         as trips_fare,
    sum(f.passenger_count)                                                     as passengers,
    sum(f.total_amount) filter (where tf.fare_ok)                              as revenue_fare_ok,
    sum(f.fare_amount) filter (where tf.fare_ok)                               as fare_sum,
    sum(f.tip_amount) filter (where tf.fare_ok and f.payment_key = 1)          as tip_card,
    sum(f.fare_amount) filter (where tf.fare_ok and f.payment_key = 1)         as fare_card,
    sum(f.trip_distance) filter (where tf.dist_ok)                             as distance_sum,
    count(*) filter (where tf.dist_ok)                                         as trips_dist,
    sum(f.trip_distance) filter (where tf.speed_ok)                            as speed_miles,
    sum(f.duration_sec / 3600.0) filter (where tf.speed_ok)                    as speed_hours,
    sum(f.duration_sec / 60.0) filter (where f.vendor_key <> 7 and f.duration_sec between 60 and 10800) as minutes_sum,
    count(*) filter (where f.vendor_key <> 7 and f.duration_sec between 60 and 10800)                   as trips_minutes
from {{ ref('fact_trip') }} as f
join {{ ref('dim_date') }}         as dd on dd.date_key = f.pickup_date_key
join {{ ref('dim_trip_flag') }}    as tf on tf.trip_flag_key = f.trip_flag_key
join {{ ref('dim_location') }}     as lp on lp.location_key = f.pu_location_key
join {{ ref('dim_ratecode') }}     as rc on rc.ratecode_key = f.ratecode_key
join {{ ref('dim_payment_type') }} as pt on pt.payment_key = f.payment_key
group by 1, 2, 3, 4, 5, 6, 7, 8
