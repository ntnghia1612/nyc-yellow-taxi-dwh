-- Mọi khóa của fact phải có dòng tương ứng ở chiều (khóa mồ côi và giá trị thiếu đã đổi thành khóa Unknown).
select 'pickup_date' as khoa, count(*) as so_dong_mo_coi from {{ ref('fact_trip') }} f left join {{ ref('dim_date') }} d on d.date_key = f.pickup_date_key where d.date_key is null having count(*) > 0
union all select 'dropoff_date', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_date') }} d on d.date_key = f.dropoff_date_key where d.date_key is null having count(*) > 0
union all select 'pickup_time', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_time') }} d on d.time_key = f.pickup_time_key where d.time_key is null having count(*) > 0
union all select 'dropoff_time', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_time') }} d on d.time_key = f.dropoff_time_key where d.time_key is null having count(*) > 0
union all select 'pu_location', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_location') }} d on d.location_key = f.pu_location_key where d.location_key is null having count(*) > 0
union all select 'do_location', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_location') }} d on d.location_key = f.do_location_key where d.location_key is null having count(*) > 0
union all select 'vendor', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_vendor') }} d on d.vendor_key = f.vendor_key where d.vendor_key is null having count(*) > 0
union all select 'ratecode', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_ratecode') }} d on d.ratecode_key = f.ratecode_key where d.ratecode_key is null having count(*) > 0
union all select 'payment', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_payment_type') }} d on d.payment_key = f.payment_key where d.payment_key is null having count(*) > 0
union all select 'passenger_group', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_passenger_group') }} d on d.passenger_group_key = f.passenger_group_key where d.passenger_group_key is null having count(*) > 0
union all select 'distance_band', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_distance_band') }} d on d.distance_band_key = f.distance_band_key where d.distance_band_key is null having count(*) > 0
union all select 'trip_flag', count(*) from {{ ref('fact_trip') }} f left join {{ ref('dim_trip_flag') }} d on d.trip_flag_key = f.trip_flag_key where d.trip_flag_key is null having count(*) > 0
