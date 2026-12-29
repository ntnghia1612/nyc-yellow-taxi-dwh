-- Bảng BI a02_vendor_month (port từ bi.usp_refresh_bi của bản SSIS)
select yr, mth, pu_borough as borough, case VendorID when 1 then 'CMT' else 'VTS' end as vendor, count(*) as trips, round(sum(total_amount) filter (where fare_ok), 0) as revenue_usd from {{ ref('v_trip') }} where VendorID in (1, 2) group by yr, mth, pu_borough, case VendorID when 1 then 'CMT' else 'VTS' end
