-- So từng (năm, tháng đón, khu đón) với baseline_loc_month.csv.
-- Baseline tính theo THÁNG ĐÓN của cả 24 file (file tháng này có thể chứa vài chuyến đón ở tháng khác), nên test chỉ có nghĩa
-- khi fact đã nạp đủ 24 tháng; chưa đủ thì test tự bỏ qua (không trả dòng nào).
-- Hành khách: NULL tính là 0 (đã gây 71 dòng lệch giả ở bản SSIS nếu không xử lý).
with f as (
    select d.year as yr, d.month_num as mth, f.pu_location_key, count(*) as trips,
           coalesce(sum(f.passenger_count), 0)::bigint as passengers,
           coalesce(round(sum(f.total_amount) filter (where t.fare_ok), 2), 0) as revenue
    from {{ ref('fact_trip') }} as f
    join {{ ref('dim_date') }} as d on d.date_key = f.pickup_date_key
    join {{ ref('dim_trip_flag') }} as t on t.trip_flag_key = f.trip_flag_key
    group by 1, 2, 3),
b as (select * from read_csv('{{ var("landing_dir") }}/baseline_loc_month.csv', header = true, auto_detect = true)),
ym as (select distinct yr, mth from f),
ready as (select count(distinct src_month) = 24 as ok from {{ ref('fact_trip') }})
select coalesce(f.yr, b.yr) as yr, coalesce(f.mth, b.mth) as mth, coalesce(f.pu_location_key, b.pu_location_key) as pu_location_key,
       f.trips, b.trips as base_trips
from f
full join (select b.* from b join ym using (yr, mth)) as b
     on b.yr = f.yr and b.mth = f.mth and b.pu_location_key = f.pu_location_key
where (select ok from ready)
  and (f.trips is null or b.trips is null or f.trips <> b.trips
       or coalesce(f.passengers, 0) <> coalesce(b.passengers, 0)
       or abs(coalesce(f.revenue, 0) - coalesce(b.revenue, 0)) > 1)
