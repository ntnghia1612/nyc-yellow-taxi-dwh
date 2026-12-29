-- 1.440 phút trong ngày + Unknown (time_key = giờ * 60 + phút)
select cast(t.i as smallint)                     as time_key,
       cast(t.i // 60 as smallint)               as hour_24,
       cast(t.i % 60 as smallint)                as minute,
       cast(t.i // 60 as varchar) || 'h'         as hour_label,
       case when t.i // 60 < 6 then 'Đêm' when t.i // 60 < 12 then 'Sáng'
            when t.i // 60 < 18 then 'Chiều' else 'Tối' end as day_part
from range(0, 1440) as t (i)
union all
select cast(-1 as smallint), cast(null as smallint), cast(null as smallint), 'Unknown', 'Unknown'
