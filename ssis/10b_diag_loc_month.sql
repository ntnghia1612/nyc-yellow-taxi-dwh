-- Chẩn đoán phép kiểm "theo năm-tháng đón và khu đón" của 10_check_final.sql (báo 71 dòng lệch).
-- Liệt kê các dòng lệch kèm hai phía và nguyên nhân. Chỉ đọc, không sửa gì.
SET NOCOUNT ON;
USE DW_TLC;
GO
SELECT d.[year] AS yr, d.month_num AS mth, f.pu_location_key,
       SUM(CAST(f.trip_count AS bigint)) AS trips, SUM(CAST(f.passenger_count AS bigint)) AS passengers,
       SUM(CASE WHEN t.fare_ok = 1 THEN f.total_amount END) AS revenue
INTO #fy FROM dds.fact_trip f
JOIN dds.dim_date d ON d.date_key = f.pickup_date_key
JOIN dds.dim_trip_flag t ON t.trip_flag_key = f.trip_flag_key
GROUP BY d.[year], d.month_num, f.pu_location_key;

SELECT COALESCE(f.yr, b.yr) AS yr, COALESCE(f.mth, b.mth) AS mth, COALESCE(f.pu_location_key, b.pu_location_key) AS loc,
       f.trips AS trips_sql, b.trips AS trips_duck,
       f.passengers AS pax_sql, b.passengers AS pax_duck,
       f.revenue AS rev_sql, b.revenue AS rev_duck,
       CASE WHEN f.trips IS NULL THEN N'thiếu ở SQL Server'
            WHEN b.trips IS NULL THEN N'thiếu ở file chuẩn'
            WHEN f.trips <> b.trips THEN N'lệch số chuyến'
            WHEN ISNULL(f.passengers, 0) <> ISNULL(b.passengers, 0) THEN N'lệch hành khách'
            WHEN f.passengers IS NULL AND b.passengers = 0 THEN N'chỉ khác NULL và 0 (hành khách)'
            ELSE N'lệch doanh thu' END AS nguyen_nhan
FROM #fy f FULL JOIN etl.baseline_loc_month b ON b.yr = f.yr AND b.mth = f.mth AND b.pu_location_key = f.pu_location_key
WHERE f.trips IS NULL OR b.trips IS NULL OR f.trips <> b.trips OR ISNULL(f.passengers, -1) <> ISNULL(b.passengers, -2)
   OR ABS(ISNULL(f.revenue, 0) - ISNULL(b.revenue, 0)) > 1
ORDER BY nguyen_nhan, yr, mth, loc;

-- thống kê theo nguyên nhân
SELECT nguyen_nhan, COUNT(*) AS so_dong FROM (
  SELECT CASE WHEN f.trips IS NULL THEN N'thiếu ở SQL Server'
              WHEN b.trips IS NULL THEN N'thiếu ở file chuẩn'
              WHEN f.trips <> b.trips THEN N'lệch số chuyến'
              WHEN ISNULL(f.passengers, 0) <> ISNULL(b.passengers, 0) THEN N'lệch hành khách'
              WHEN f.passengers IS NULL AND b.passengers = 0 THEN N'chỉ khác NULL và 0 (hành khách)'
              ELSE N'lệch doanh thu' END AS nguyen_nhan
  FROM #fy f FULL JOIN etl.baseline_loc_month b ON b.yr = f.yr AND b.mth = f.mth AND b.pu_location_key = f.pu_location_key
  WHERE f.trips IS NULL OR b.trips IS NULL OR f.trips <> b.trips OR ISNULL(f.passengers, -1) <> ISNULL(b.passengers, -2)
     OR ABS(ISNULL(f.revenue, 0) - ISNULL(b.revenue, 0)) > 1) x
GROUP BY nguyen_nhan;
DROP TABLE #fy;
GO
