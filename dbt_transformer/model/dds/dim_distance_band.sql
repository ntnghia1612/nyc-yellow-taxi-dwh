select cast(distance_band_key as smallint) as distance_band_key, band_name,
       cast(lower_mi as smallint) as lower_mi, cast(upper_mi as smallint) as upper_mi
from (values
    (1, '0-1 dặm', 0, 1), (2, '1-3 dặm', 1, 3), (3, '3-5 dặm', 3, 5), (4, '5-10 dặm', 5, 10),
    (5, '10-20 dặm', 10, 20), (6, 'Trên 20 dặm', 20, 100),
    (7, 'Lỗi đồng hồ', cast(null as integer), cast(null as integer))
) as v (distance_band_key, band_name, lower_mi, upper_mi)
