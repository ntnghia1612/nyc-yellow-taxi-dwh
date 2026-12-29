{{ config(
    materialized = 'incremental',
    incremental_strategy = 'append',
    on_schema_change = 'fail',
    pre_hook = "{% if is_incremental() %}delete from {{ this }} where src_month in ({{ months_in_list() }}){% endif %}"
) }}
-- Nạp theo THÁNG: trước khi chèn, hook xóa các tháng đang chạy (cùng giao dịch) nên chạy lại một tháng không nhân đôi dòng.
-- Chạy một tháng:  dbt run --select fact_trip reject_trip --vars '{"months": ["2024-01"]}'
-- Chạy đủ 24 tháng một lần:  dbt run --select fact_trip reject_trip   (nặng hơn, dùng Mage lặp từng tháng)
with base as (
    select f.*,
           date_diff('second', f.tpep_pickup_datetime, f.tpep_dropoff_datetime) as dur,
           coalesce(f.dist_ok and f.VendorID <> 7
                    and date_diff('second', f.tpep_pickup_datetime, f.tpep_dropoff_datetime) between 60 and 10800, false) as speed_ok,
           case when f.store_and_fwd_flag in ('Y', 'N') then f.store_and_fwd_flag else 'Unknown' end as sf_clean
    from {{ ref('v_yellow_clean') }} as f
)
select
    cast(year(f.tpep_pickup_datetime) * 10000 + month(f.tpep_pickup_datetime) * 100 + day(f.tpep_pickup_datetime) as integer) as pickup_date_key,
    cast(hour(f.tpep_pickup_datetime) * 60 + minute(f.tpep_pickup_datetime) as smallint)  as pickup_time_key,
    cast(coalesce(dd.date_key, -1) as integer)                                            as dropoff_date_key,
    cast(hour(f.tpep_dropoff_datetime) * 60 + minute(f.tpep_dropoff_datetime) as smallint) as dropoff_time_key,
    cast(coalesce(pu.location_key, -1) as smallint)                                       as pu_location_key,
    cast(coalesce(dl.location_key, -1) as smallint)                                       as do_location_key,
    cast(coalesce(v.vendor_key, -1) as smallint)                                          as vendor_key,
    cast(case when f.RatecodeID in (1, 2, 3, 4, 5, 6) then f.RatecodeID else 99 end as smallint) as ratecode_key,
    cast(case when f.payment_type in (0, 1, 2, 3, 4, 5) then f.payment_type
              when f.payment_type is null then 5 else 9 end as smallint)                  as payment_key,
    cast(case when f.passenger_count = 1 then 1 when f.passenger_count between 2 and 4 then 2
              when f.passenger_count >= 5 then 3 else 4 end as smallint)                  as passenger_group_key,
    cast(case when not f.dist_ok then 7 when f.trip_distance <= 1 then 1 when f.trip_distance <= 3 then 2
              when f.trip_distance <= 5 then 3 when f.trip_distance <= 10 then 4
              when f.trip_distance <= 20 then 5 else 6 end as smallint)                  as distance_band_key,
    tf.trip_flag_key                                                                      as trip_flag_key,
    f.tpep_pickup_datetime                                                                as pickup_ts,
    f.tpep_dropoff_datetime                                                               as dropoff_ts,
    f.src_month                                                                           as src_month,
    cast(1 as smallint)                                                                   as trip_count,
    cast(f.passenger_count as smallint)                                                   as passenger_count,
    f.trip_distance                                                                       as trip_distance,
    cast(f.dur as integer)                                                                as duration_sec,
    cast(f.fare_amount as decimal(12, 2))            as fare_amount,
    cast(f.extra as decimal(12, 2))                  as extra,
    cast(f.mta_tax as decimal(12, 2))                as mta_tax,
    cast(f.tip_amount as decimal(12, 2))             as tip_amount,
    cast(f.tolls_amount as decimal(12, 2))           as tolls_amount,
    cast(f.improvement_surcharge as decimal(12, 2))  as improvement_surcharge,
    cast(f.congestion_surcharge as decimal(12, 2))   as congestion_surcharge,
    cast(f.Airport_fee as decimal(12, 2))            as airport_fee,
    cast(f.cbd_congestion_fee as decimal(12, 2))     as cbd_congestion_fee,
    cast(f.total_amount as decimal(12, 2))           as total_amount
from base as f
left join {{ ref('dim_date') }} as dd
       on dd.date_key = year(f.tpep_dropoff_datetime) * 10000 + month(f.tpep_dropoff_datetime) * 100 + day(f.tpep_dropoff_datetime)
left join {{ ref('dim_location') }} as pu on pu.location_key = f.PULocationID
left join {{ ref('dim_location') }} as dl on dl.location_key = f.DOLocationID
left join {{ ref('dim_vendor') }}   as v  on v.vendor_key = f.VendorID
join {{ ref('dim_trip_flag') }} as tf
       on tf.fare_ok = f.fare_ok and tf.dist_ok = f.dist_ok and tf.speed_ok = f.speed_ok
      and tf.passenger_known = f.passenger_known and tf.store_and_fwd = f.sf_clean
