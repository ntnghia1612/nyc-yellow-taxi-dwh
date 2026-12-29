-- 265 khu từ taxi_zone_lookup + Unknown (-1). Khu 264, 265 không có đa giác trong shapefile.
select cast(z.LocationID as smallint)  as location_key,
       z.Zone                          as zone,
       z.Borough                       as borough_raw,
       case when z.Borough in ('Manhattan', 'Brooklyn', 'Queens', 'Bronx', 'Staten Island') then z.Borough else 'Khác' end as borough_group,
       z.service_zone                  as service_zone,
       z.Zone in ('JFK Airport', 'LaGuardia Airport', 'Newark Airport') as is_airport,
       z.LocationID not in (264, 265)  as has_polygon
from {{ ref('stg_taxi_zone_lookup') }} as z
union all
select cast(-1 as smallint), 'Unknown', 'Unknown', 'Khác', 'Unknown', false, false
