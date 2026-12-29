-- Bảng BI a01_day (port từ bi.usp_refresh_bi của bản SSIS)
select d, count(*) as trips, sum(passenger_count) as passengers from {{ ref('v_trip') }} group by d
