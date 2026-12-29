-- Số dòng chuẩn của 9 chiều (đã kiểm ở bản SSIS): lệch thì test trả về dòng đó.
select x.bang, x.so_dong, x.ky_vong
from (
    select 'dim_date' as bang, count(*) as so_dong, 763 as ky_vong from {{ ref('dim_date') }}
    union all select 'dim_time', count(*), 1441 from {{ ref('dim_time') }}
    union all select 'dim_location', count(*), 266 from {{ ref('dim_location') }}
    union all select 'dim_trip_flag', count(*), 48 from {{ ref('dim_trip_flag') }}
    union all select 'dim_vendor', count(*), 5 from {{ ref('dim_vendor') }}
    union all select 'dim_ratecode', count(*), 7 from {{ ref('dim_ratecode') }}
    union all select 'dim_payment_type', count(*), 7 from {{ ref('dim_payment_type') }}
    union all select 'dim_passenger_group', count(*), 4 from {{ ref('dim_passenger_group') }}
    union all select 'dim_distance_band', count(*), 7 from {{ ref('dim_distance_band') }}
) as x
where x.so_dong <> x.ky_vong
