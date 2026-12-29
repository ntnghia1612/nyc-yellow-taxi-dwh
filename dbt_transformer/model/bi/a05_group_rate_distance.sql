-- Bảng BI a05_group_rate_distance (port từ bi.usp_refresh_bi của bản SSIS)
select passenger_group, ratecode, distance_band, count(*) as trips from {{ ref('v_trip') }} group by passenger_group, ratecode, distance_band
