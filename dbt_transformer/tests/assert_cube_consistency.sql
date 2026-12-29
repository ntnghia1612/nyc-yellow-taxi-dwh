-- Cube phải nhất quán với fact và lớp BI.
with allrow as (
    select trips from {{ ref('cube_trip') }}
    where date_level = 'All' and borough = 'ALL' and ratecode = 'ALL' and payment_group = 'ALL' and vendor = 'ALL'),
yr_lv as (
    select yr, trips from {{ ref('cube_trip') }}
    where date_level = 'Year' and borough = 'ALL' and ratecode = 'ALL' and payment_group = 'ALL' and vendor = 'ALL'),
mth_lv as (
    select yr, mth, trips, revenue_fare_ok from {{ ref('cube_trip') }}
    where date_level = 'Month' and borough = 'ALL' and ratecode = 'ALL' and payment_group = 'ALL' and vendor = 'ALL')
select 'All <> fact' as kiem_tra, a.trips as cube_value, f.n as other_value
from allrow a, (select count(*) as n from {{ ref('fact_trip') }}) f where a.trips <> f.n
union all
select 'Year <> tong Month ' || y.yr, y.trips, m.t
from yr_lv y join (select yr, sum(trips) as t from mth_lv group by yr) m using (yr) where y.trips <> m.t
union all
select 'Month <> a01_month ' || m.yr || '-' || m.mth, m.trips, b.trips
from mth_lv m join {{ ref('a01_month') }} b on b.yr = m.yr and b.mth = m.mth where m.trips <> b.trips
union all
select 'Doanh thu thang <> a12 ' || m.yr || '-' || m.mth, round(m.revenue_fare_ok, 0), b.revenue_usd
from mth_lv m join {{ ref('a12_mom_yoy') }} b on b.yr = m.yr and b.mth = m.mth where abs(round(m.revenue_fare_ok, 0) - b.revenue_usd) > 1
