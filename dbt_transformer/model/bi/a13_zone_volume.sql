-- Bảng BI a13_zone_volume (port từ bi.usp_refresh_bi của bản SSIS)
select l.location_key as LocationID, l.borough_raw as Borough, l.zone as Zone,
       coalesce(p.pickups, 0) as pickups, coalesce(o.dropoffs, 0) as dropoffs
from {{ ref('dim_location') }} as l
left join (select pu_location_key as id, count(*) as pickups  from {{ ref('fact_trip') }} group by 1) as p on p.id = l.location_key
left join (select do_location_key as id, count(*) as dropoffs from {{ ref('fact_trip') }} group by 1) as o on o.id = l.location_key
where l.location_key <> -1
