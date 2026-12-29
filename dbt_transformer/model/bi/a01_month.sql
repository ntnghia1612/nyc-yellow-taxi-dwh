-- Bảng BI a01_month (port từ bi.usp_refresh_bi của bản SSIS)
select yr, mth, count(*) as trips, sum(passenger_count) as passengers, count(distinct d) as days from {{ ref('v_trip') }} group by yr, mth
