-- Bảng BI a01_year (port từ bi.usp_refresh_bi của bản SSIS)
select yr, count(*) as trips, sum(passenger_count) as passengers from {{ ref('v_trip') }} group by yr
