-- Đọc thẳng các file parquet của tháng được chọn (var months), ép kiểu như stage.stg_yellow_trips cũ, gắn src_month từ tên file.
-- union_by_name: file 2024 chưa có cbd_congestion_fee (thành NULL); tên cột khác hoa thường (Airport_fee/airport_fee) được gộp một cột.
select
    cast(VendorID as bigint)                    as VendorID,
    cast(tpep_pickup_datetime as timestamp)     as tpep_pickup_datetime,
    cast(tpep_dropoff_datetime as timestamp)    as tpep_dropoff_datetime,
    cast(passenger_count as bigint)             as passenger_count,
    cast(trip_distance as double)               as trip_distance,
    cast(RatecodeID as bigint)                  as RatecodeID,
    cast(store_and_fwd_flag as varchar)         as store_and_fwd_flag,
    cast(PULocationID as integer)               as PULocationID,
    cast(DOLocationID as integer)               as DOLocationID,
    cast(payment_type as bigint)                as payment_type,
    cast(fare_amount as double)                 as fare_amount,
    cast(extra as double)                       as extra,
    cast(mta_tax as double)                     as mta_tax,
    cast(tip_amount as double)                  as tip_amount,
    cast(tolls_amount as double)                as tolls_amount,
    cast(improvement_surcharge as double)       as improvement_surcharge,
    cast(total_amount as double)                as total_amount,
    cast(congestion_surcharge as double)        as congestion_surcharge,
    cast(Airport_fee as double)                 as Airport_fee,
    cast(cbd_congestion_fee as double)          as cbd_congestion_fee,
    regexp_extract(filename, '([0-9]{4}-[0-9]{2})', 1) as src_month
from (
    select * from read_parquet([{{ parquet_files() }}], union_by_name = true, filename = true)
    -- Hàng rỗng chỉ để bảo đảm cột cbd_congestion_fee luôn tồn tại: các tháng 2024 chưa có cột này,
    -- thiếu thì DuckDB hiểu nhầm là tham chiếu bí danh cùng tên (lỗi Binder "cannot be referenced before it is defined").
    union all by name
    select cast(null as double) as cbd_congestion_fee where false
) as p
