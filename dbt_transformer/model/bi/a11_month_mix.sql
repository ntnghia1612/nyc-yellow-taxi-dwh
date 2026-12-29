-- Bảng BI a11_month_mix (port từ bi.usp_refresh_bi của bản SSIS)
select yr, mth, ratecode, pu_borough as borough, count(*) as trips, round(sum(total_amount) filter (where fare_ok), 0) as revenue_usd from {{ ref('v_trip') }} group by yr, mth, ratecode, pu_borough
