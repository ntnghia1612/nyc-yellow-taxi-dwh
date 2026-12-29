-- Bảng BI a03_payment_borough_month (port từ bi.usp_refresh_bi của bản SSIS)
select yr, mth, pu_borough as borough, payment, count(*) as trips from {{ ref('v_trip') }} group by yr, mth, pu_borough, payment
