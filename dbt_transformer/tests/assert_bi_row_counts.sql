-- Số dòng chuẩn của 21 bảng BI (từ bi_a*.csv của DuckDB cũ). Chỉ kiểm khi chạy đủ 24 tháng.
{% if var('months', []) | length == 0 %}
select x.bang, x.so_dong, x.ky_vong
from (
    select 'a01_day' as bang, count(*) as so_dong, 731 as ky_vong from {{ ref('a01_day') }}
    union all select 'a01_month', count(*), 24 from {{ ref('a01_month') }}
    union all select 'a01_year', count(*), 2 from {{ ref('a01_year') }}
    union all select 'a02_vendor_day', count(*), 8410 from {{ ref('a02_vendor_day') }}
    union all select 'a02_vendor_hour', count(*), 288 from {{ ref('a02_vendor_hour') }}
    union all select 'a02_vendor_month', count(*), 288 from {{ ref('a02_vendor_month') }}
    union all select 'a02_vendor_year', count(*), 24 from {{ ref('a02_vendor_year') }}
    union all select 'a03_payment_borough_month', count(*), 722 from {{ ref('a03_payment_borough_month') }}
    union all select 'a04_events', count(*), 4032 from {{ ref('a04_events') }}
    union all select 'a05_group_rate_distance', count(*), 174 from {{ ref('a05_group_rate_distance') }}
    union all select 'a06_borough_kpi', count(*), 6 from {{ ref('a06_borough_kpi') }}
    union all select 'a06_borough_month', count(*), 144 from {{ ref('a06_borough_month') }}
    union all select 'a07_top_routes', count(*), 50 from {{ ref('a07_top_routes') }}
    union all select 'a07_top_routes_by_borough', count(*), 60 from {{ ref('a07_top_routes_by_borough') }}
    union all select 'a08_revenue_components', count(*), 12 from {{ ref('a08_revenue_components') }}
    union all select 'a09_ratecode_tip_speed', count(*), 7 from {{ ref('a09_ratecode_tip_speed') }}
    union all select 'a10_month_components', count(*), 24 from {{ ref('a10_month_components') }}
    union all select 'a11_month_mix', count(*), 874 from {{ ref('a11_month_mix') }}
    union all select 'a12_mom_yoy', count(*), 24 from {{ ref('a12_mom_yoy') }}
    union all select 'a13_zone_volume', count(*), 265 from {{ ref('a13_zone_volume') }}
    union all select 'a14_borough_hour', count(*), 144 from {{ ref('a14_borough_hour') }}
) as x
where x.so_dong <> x.ky_vong
{% else %}
select 'bo qua' as bang, 0 as so_dong, 0 as ky_vong where false
{% endif %}
