{{ config(materialized='view') }}
-- Fact + chiều đã nối sẵn, giữ tên cột như analysis_tlc.sql / bi.v_trip của bản SSIS.
-- dow: 0 = Chủ nhật. Nhãn ratecode, payment, passenger_group, distance_band giống nhãn của DuckDB cũ.
select f.vendor_key                    as VendorID,
       f.pickup_ts                     as pu_ts,
       f.dropoff_ts                    as do_ts,
       cast(f.pickup_ts as date)       as d,
       dd.year                         as yr,
       dd.month_num                    as mth,
       f.pickup_time_key // 60         as hr,
       dd.dow_num                      as dow,
       f.passenger_count, f.trip_distance, f.duration_sec as dur,
       f.fare_amount, f.extra, f.mta_tax, f.tip_amount, f.tolls_amount, f.improvement_surcharge,
       f.congestion_surcharge, f.airport_fee as Airport_fee, f.cbd_congestion_fee, f.total_amount,
       f.pu_location_key as PULocationID, f.do_location_key as DOLocationID, f.payment_key,
       tf.fare_ok, tf.dist_ok, tf.speed_ok, tf.passenger_known,
       lp.borough_group as pu_borough, ld.borough_group as do_borough,
       lp.zone as pu_zone, ld.zone as do_zone,
       case f.ratecode_key when 1 then '1 Standard' when 2 then '2 JFK' when 3 then '3 Newark'
            when 4 then '4 Nassau/Westchester' when 5 then '5 Negotiated' when 6 then '6 Group ride'
            else '99 Unknown' end as ratecode,
       case f.payment_key when 0 then '0 Flex Fare' when 1 then '1 Credit card' when 2 then '2 Cash'
            when 3 then '3 No charge' when 4 then '4 Dispute' when 5 then '5 Unknown'
            else '9 Other' end as payment,
       case f.passenger_group_key when 1 then '1 Solo' when 2 then '2 Nhóm 2-4' when 3 then '3 Nhóm >=5'
            else '4 Không rõ' end as passenger_group,
       case f.distance_band_key when 1 then '1 0-1 mi' when 2 then '2 1-3 mi' when 3 then '3 3-5 mi'
            when 4 then '4 5-10 mi' when 5 then '5 10-20 mi' when 6 then '6 >20 mi'
            else '7 Lỗi đồng hồ' end as distance_band
from {{ ref('fact_trip') }}      as f
join {{ ref('dim_date') }}       as dd on dd.date_key = f.pickup_date_key
join {{ ref('dim_trip_flag') }}  as tf on tf.trip_flag_key = f.trip_flag_key
join {{ ref('dim_location') }}   as lp on lp.location_key = f.pu_location_key
join {{ ref('dim_location') }}   as ld on ld.location_key = f.do_location_key
