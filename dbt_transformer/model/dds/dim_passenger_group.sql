select cast(passenger_group_key as smallint) as passenger_group_key, group_name,
       cast(min_passengers as smallint) as min_passengers, cast(max_passengers as smallint) as max_passengers
from (values
    (1, 'Solo', 1, 1), (2, 'Nhóm 2-4', 2, 4), (3, 'Nhóm >=5', 5, cast(null as integer)),
    (4, 'Không rõ', cast(null as integer), cast(null as integer))
) as v (passenger_group_key, group_name, min_passengers, max_passengers)
