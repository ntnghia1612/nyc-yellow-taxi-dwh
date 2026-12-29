-- Bảng BI a08_revenue_components (port từ bi.usp_refresh_bi của bản SSIS)
select yr, pu_borough as borough, count(*) filter (where fare_ok) as trips,
       round(sum(fare_amount) filter (where fare_ok), 0) as fare, round(sum(extra) filter (where fare_ok), 0) as extra,
       round(sum(mta_tax) filter (where fare_ok), 0) as mta_tax, round(sum(tip_amount) filter (where fare_ok), 0) as tip,
       round(sum(tolls_amount) filter (where fare_ok), 0) as tolls, round(sum(improvement_surcharge) filter (where fare_ok), 0) as improvement,
       round(sum(congestion_surcharge) filter (where fare_ok), 0) as congestion, round(sum(Airport_fee) filter (where fare_ok), 0) as airport,
       round(sum(cbd_congestion_fee) filter (where fare_ok), 0) as cbd, round(sum(total_amount) filter (where fare_ok), 0) as total
from {{ ref('v_trip') }} group by yr, pu_borough
