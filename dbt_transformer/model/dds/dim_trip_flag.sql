-- Chiều rác: 2 x 2 x 2 x 2 x 3 = 48 tổ hợp. Khóa đánh số theo thứ tự (false < true, 'N' < 'Unknown' < 'Y') như run_dds.py.
with bools (v) as (select * from (values (false), (true))),
     sf (v) as (select * from (values ('N'), ('Unknown'), ('Y')))
select cast(row_number() over (order by a.v, b.v, c.v, d.v, e.v) as smallint) as trip_flag_key,
       a.v as fare_ok, b.v as dist_ok, c.v as speed_ok, d.v as passenger_known, e.v as store_and_fwd
from bools as a
cross join bools as b
cross join bools as c
cross join bools as d
cross join sf as e
