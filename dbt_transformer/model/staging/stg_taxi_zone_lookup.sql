select
    cast(LocationID as integer)  as LocationID,
    Borough                      as Borough,
    Zone                         as Zone,
    service_zone                 as service_zone
from read_csv('{{ var("landing_dir") }}/taxi_zone_lookup.csv', header = true, auto_detect = true)
