-- Các dòng được giữ lại cùng ba cờ chất lượng (fare_ok, dist_ok, passenger_known)
select s.*,
       coalesce(s.fare_amount > 0, false)                                  as fare_ok,
       coalesce(s.trip_distance > 0 and s.trip_distance <= 100, false)     as dist_ok,
       s.passenger_count is not null                                       as passenger_known
from {{ ref('stg_yellow_trips') }} as s
where {{ clean_condition('s') }}
