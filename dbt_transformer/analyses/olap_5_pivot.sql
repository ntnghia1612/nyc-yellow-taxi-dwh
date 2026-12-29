-- OLAP 5 - PIVOT: xoay quận đón thành cột, tháng làm dòng (gộp có điều kiện, tương đương PIVOT, chạy được trong dbt show).
-- Chạy:  dbt show -s olap_5_pivot --limit 100
select yr, mth,
       sum(trips) filter (where borough = 'Manhattan')     as manhattan,
       sum(trips) filter (where borough = 'Queens')        as queens,
       sum(trips) filter (where borough = 'Brooklyn')      as brooklyn,
       sum(trips) filter (where borough = 'Bronx')         as bronx,
       sum(trips) filter (where borough = 'Staten Island') as staten_island,
       sum(trips) filter (where borough = 'Khác')          as khac,
       sum(trips) filter (where borough = 'ALL')           as tong
from {{ ref('cube_trip') }}
where date_level = 'Month' and ratecode = 'ALL' and payment_group = 'ALL' and vendor = 'ALL'
group by yr, mth
order by yr, mth
