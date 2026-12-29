-- So từng tháng với baseline_month.csv (xuất từ DDS DuckDB cũ). Dung sai: tiền và quãng đường lệch tối đa 1.
with f as (
    select f.src_month, count(*) as rows_loaded,
           coalesce(round(sum(f.total_amount) filter (where t.fare_ok), 2), 0) as rev_fare_ok,
           coalesce(round(sum(f.total_amount), 2), 0)                          as sum_total,
           coalesce(sum(f.passenger_count), 0)::bigint                         as sum_passengers,
           coalesce(round(sum(f.trip_distance), 2), 0)                         as sum_distance,
           coalesce(sum(f.duration_sec), 0)::bigint                            as sum_duration
    from {{ ref('fact_trip') }} as f join {{ ref('dim_trip_flag') }} as t on t.trip_flag_key = f.trip_flag_key
    group by 1),
r as (select src_month, count(*) as rows_rejected from {{ ref('reject_trip') }} group by 1),
b as (select * from read_csv('{{ var("landing_dir") }}/baseline_month.csv', header = true, auto_detect = true))
select b.src_month, f.rows_loaded, b.rows_loaded as base_loaded, coalesce(r.rows_rejected, 0) as rejected, b.rows_rejected as base_rejected
from b join f using (src_month) left join r using (src_month)
where f.rows_loaded <> b.rows_loaded
   or coalesce(r.rows_rejected, 0) <> b.rows_rejected
   or abs(f.rev_fare_ok - b.rev_fare_ok) > 1
   or abs(f.sum_total - b.sum_total) > 1
   or f.sum_passengers <> b.sum_passengers
   or abs(f.sum_distance - b.sum_distance) > 1
   or f.sum_duration <> b.sum_duration
