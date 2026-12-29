select cast(ratecode_key as smallint) as ratecode_key, ratecode_name, ratecode_group
from (values
    (1, '1 Standard rate', 'Nội thành'), (2, '2 JFK', 'Sân bay'), (3, '3 Newark', 'Sân bay'),
    (4, '4 Nassau or Westchester', 'Ngoại thành'), (5, '5 Negotiated fare', 'Thỏa thuận'),
    (6, '6 Group ride', 'Chia sẻ'), (99, '99 Unknown', 'Không rõ')
) as v (ratecode_key, ratecode_name, ratecode_group)
