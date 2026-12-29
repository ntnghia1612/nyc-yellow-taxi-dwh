-- BƯỚC 6b - Kiểm tra cuối (chuyển từ bộ kiểm chứng của run_dds.py sang T-SQL). Chạy sau khi nạp đủ 24 tháng và sau 09_load_baseline.sql.
-- Kết quả cùng dạng dds_check.csv: nhom, phep_kiem, ky_vong, thuc_te, trang_thai. Mọi dòng phải OK (INFO chỉ để biết).
-- Khác run_dds.py: SQL Server không giữ stage 24 tháng, nên chỗ "fact so với view làm sạch" được thay bằng đối chiếu với
-- số liệu chuẩn xuất từ DDS DuckDB (etl.baseline_month, etl.baseline_loc_month), theo từng tháng và từng khu đón.
SET NOCOUNT ON;
USE DW_TLC;
GO
DECLARE @t0 datetime2 = SYSDATETIME();
CREATE TABLE #r (nhom nvarchar(30), phep_kiem nvarchar(200), ky_vong nvarchar(50), thuc_te nvarchar(50), trang_thai varchar(10));
DECLARE @v TABLE (nhom nvarchar(30), phep_kiem nvarchar(200), ky_vong decimal(20, 2), thuc_te decimal(20, 2), tol decimal(20, 2));

-- gom một lần để các phép kiểm sau nhẹ
SELECT f.src_month, COUNT_BIG(*) AS n,
       SUM(CASE WHEN t.fare_ok = 1 THEN f.total_amount END) AS rev_fare_ok, SUM(f.total_amount) AS sum_total,
       SUM(CAST(f.passenger_count AS bigint)) AS sum_passengers, SUM(f.trip_distance) AS sum_distance,
       SUM(CAST(f.duration_sec AS bigint)) AS sum_duration
INTO #fm FROM dds.fact_trip f JOIN dds.dim_trip_flag t ON t.trip_flag_key = f.trip_flag_key GROUP BY f.src_month;
SELECT d.[year] AS yr, d.month_num AS mth, f.pu_location_key,
       SUM(CAST(f.trip_count AS bigint)) AS trips, SUM(CAST(f.passenger_count AS bigint)) AS passengers,
       SUM(CASE WHEN t.fare_ok = 1 THEN f.total_amount END) AS revenue,
       SUM(CASE WHEN t.fare_ok = 1 THEN CAST(f.trip_count AS bigint) END) AS trips_fare_ok
INTO #fy FROM dds.fact_trip f
JOIN dds.dim_date d ON d.date_key = f.pickup_date_key
JOIN dds.dim_trip_flag t ON t.trip_flag_key = f.trip_flag_key
GROUP BY d.[year], d.month_num, f.pu_location_key;
SELECT src_month, COUNT_BIG(*) AS n INTO #rj FROM dds.reject_trip GROUP BY src_month;
DECLARE @fact_n bigint = (SELECT SUM(n) FROM #fm), @rej_n bigint = (SELECT ISNULL(SUM(n), 0) FROM #rj);

-- 1. bảng chiều: số dòng và khóa trùng

INSERT @v SELECT N'Chiều', N'dim_date: số dòng', 763, COUNT_BIG(*), 0 FROM dds.dim_date;
INSERT @v SELECT N'Chiều', N'dim_date: số khóa trùng', 0, COUNT_BIG(*) - COUNT(DISTINCT date_key), 0 FROM dds.dim_date;
INSERT @v SELECT N'Chiều', N'dim_time: số dòng', 1441, COUNT_BIG(*), 0 FROM dds.dim_time;
INSERT @v SELECT N'Chiều', N'dim_time: số khóa trùng', 0, COUNT_BIG(*) - COUNT(DISTINCT time_key), 0 FROM dds.dim_time;
INSERT @v SELECT N'Chiều', N'dim_location: số dòng', 266, COUNT_BIG(*), 0 FROM dds.dim_location;
INSERT @v SELECT N'Chiều', N'dim_location: số khóa trùng', 0, COUNT_BIG(*) - COUNT(DISTINCT location_key), 0 FROM dds.dim_location;
INSERT @v SELECT N'Chiều', N'dim_vendor: số dòng', 5, COUNT_BIG(*), 0 FROM dds.dim_vendor;
INSERT @v SELECT N'Chiều', N'dim_vendor: số khóa trùng', 0, COUNT_BIG(*) - COUNT(DISTINCT vendor_key), 0 FROM dds.dim_vendor;
INSERT @v SELECT N'Chiều', N'dim_ratecode: số dòng', 7, COUNT_BIG(*), 0 FROM dds.dim_ratecode;
INSERT @v SELECT N'Chiều', N'dim_ratecode: số khóa trùng', 0, COUNT_BIG(*) - COUNT(DISTINCT ratecode_key), 0 FROM dds.dim_ratecode;
INSERT @v SELECT N'Chiều', N'dim_payment_type: số dòng', 7, COUNT_BIG(*), 0 FROM dds.dim_payment_type;
INSERT @v SELECT N'Chiều', N'dim_payment_type: số khóa trùng', 0, COUNT_BIG(*) - COUNT(DISTINCT payment_key), 0 FROM dds.dim_payment_type;
INSERT @v SELECT N'Chiều', N'dim_passenger_group: số dòng', 4, COUNT_BIG(*), 0 FROM dds.dim_passenger_group;
INSERT @v SELECT N'Chiều', N'dim_passenger_group: số khóa trùng', 0, COUNT_BIG(*) - COUNT(DISTINCT passenger_group_key), 0 FROM dds.dim_passenger_group;
INSERT @v SELECT N'Chiều', N'dim_distance_band: số dòng', 7, COUNT_BIG(*), 0 FROM dds.dim_distance_band;
INSERT @v SELECT N'Chiều', N'dim_distance_band: số khóa trùng', 0, COUNT_BIG(*) - COUNT(DISTINCT distance_band_key), 0 FROM dds.dim_distance_band;
INSERT @v SELECT N'Chiều', N'dim_trip_flag: số dòng', 48, COUNT_BIG(*), 0 FROM dds.dim_trip_flag;
INSERT @v SELECT N'Chiều', N'dim_trip_flag: số khóa trùng', 0, COUNT_BIG(*) - COUNT(DISTINCT trip_flag_key), 0 FROM dds.dim_trip_flag;

-- 2. số dòng tổng và theo năm đón, doanh thu theo năm (số chốt của bài giải, lấy từ run_dds.py)
INSERT @v SELECT N'Bài giải', N'tổng số dòng fact', 88281614, @fact_n, 0;
INSERT @v SELECT N'Bài giải', N'số chuyến năm đón 2024', 40548366, ISNULL(SUM(trips), 0), 0 FROM #fy WHERE yr = 2024;
INSERT @v SELECT N'Bài giải', N'số chuyến năm đón 2025', 47733248, ISNULL(SUM(trips), 0), 0 FROM #fy WHERE yr = 2025;
INSERT @v SELECT N'Bài giải', N'doanh thu 2024 (triệu USD)', 1162.47, ROUND(ISNULL(SUM(revenue), 0) / 1000000.0, 2), 0.01 FROM #fy WHERE yr = 2024;
INSERT @v SELECT N'Bài giải', N'doanh thu 2025 (triệu USD)', 1327.64, ROUND(ISNULL(SUM(revenue), 0) / 1000000.0, 2), 0.01 FROM #fy WHERE yr = 2025;
INSERT @v SELECT N'Bài giải', N'chuyến có cước hợp lệ 2024 (triệu)', 40.42, ROUND(ISNULL(SUM(trips_fare_ok), 0) / 1000000.0, 2), 0.01 FROM #fy WHERE yr = 2024;
INSERT @v SELECT N'Bài giải', N'chuyến có cước hợp lệ 2025 (triệu)', 45.85, ROUND(ISNULL(SUM(trips_fare_ok), 0) / 1000000.0, 2), 0.01 FROM #fy WHERE yr = 2025;
INSERT @v SELECT N'Bài giải', N'dòng bị loại (dds.reject_trip)', 1610708, @rej_n, 0;
INSERT @v SELECT N'Số dòng', N'số tháng có trong fact_trip', 24, COUNT_BIG(*), 0 FROM #fm;
INSERT @v SELECT N'Số dòng', N'số năm-tháng đón nằm ngoài 2024-01 đến 2025-12', 0, COUNT_BIG(*), 0 FROM (SELECT DISTINCT yr, mth FROM #fy WHERE yr NOT IN (2024, 2025)) x;

-- 3. khóa mồ côi: mỗi khóa ngoại phải có trong bảng chiều

INSERT @v SELECT N'Khóa mồ côi', N'pickup_date_key không có trong dim_date', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_date x WHERE x.date_key = f.pickup_date_key);
INSERT @v SELECT N'Khóa mồ côi', N'pickup_time_key không có trong dim_time', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_time x WHERE x.time_key = f.pickup_time_key);
INSERT @v SELECT N'Khóa mồ côi', N'dropoff_date_key không có trong dim_date', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_date x WHERE x.date_key = f.dropoff_date_key);
INSERT @v SELECT N'Khóa mồ côi', N'dropoff_time_key không có trong dim_time', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_time x WHERE x.time_key = f.dropoff_time_key);
INSERT @v SELECT N'Khóa mồ côi', N'pu_location_key không có trong dim_location', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_location x WHERE x.location_key = f.pu_location_key);
INSERT @v SELECT N'Khóa mồ côi', N'do_location_key không có trong dim_location', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_location x WHERE x.location_key = f.do_location_key);
INSERT @v SELECT N'Khóa mồ côi', N'vendor_key không có trong dim_vendor', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_vendor x WHERE x.vendor_key = f.vendor_key);
INSERT @v SELECT N'Khóa mồ côi', N'ratecode_key không có trong dim_ratecode', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_ratecode x WHERE x.ratecode_key = f.ratecode_key);
INSERT @v SELECT N'Khóa mồ côi', N'payment_key không có trong dim_payment_type', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_payment_type x WHERE x.payment_key = f.payment_key);
INSERT @v SELECT N'Khóa mồ côi', N'passenger_group_key không có trong dim_passenger_group', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_passenger_group x WHERE x.passenger_group_key = f.passenger_group_key);
INSERT @v SELECT N'Khóa mồ côi', N'distance_band_key không có trong dim_distance_band', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_distance_band x WHERE x.distance_band_key = f.distance_band_key);
INSERT @v SELECT N'Khóa mồ côi', N'trip_flag_key không có trong dim_trip_flag', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE NOT EXISTS (SELECT 1 FROM dds.dim_trip_flag x WHERE x.trip_flag_key = f.trip_flag_key);

-- 4. khóa Unknown
INSERT @v SELECT N'Khóa Unknown', N'pickup_date_key = -1', 0, COUNT_BIG(*), 0 FROM dds.fact_trip WHERE pickup_date_key = -1;
INSERT #r SELECT N'Khóa Unknown', N'dropoff_date_key = -1', N'', CAST(COUNT_BIG(*) AS nvarchar(50)), 'INFO' FROM dds.fact_trip WHERE dropoff_date_key = -1;
INSERT #r SELECT N'Khóa Unknown', N'pu_location_key = -1', N'', CAST(COUNT_BIG(*) AS nvarchar(50)), 'INFO' FROM dds.fact_trip WHERE pu_location_key = -1;
INSERT #r SELECT N'Khóa Unknown', N'do_location_key = -1', N'', CAST(COUNT_BIG(*) AS nvarchar(50)), 'INFO' FROM dds.fact_trip WHERE do_location_key = -1;
INSERT #r SELECT N'Khóa Unknown', N'vendor_key = -1', N'', CAST(COUNT_BIG(*) AS nvarchar(50)), 'INFO' FROM dds.fact_trip WHERE vendor_key = -1;
INSERT #r SELECT N'Khóa Unknown', N'ratecode_key = 99', N'', CAST(COUNT_BIG(*) AS nvarchar(50)), 'INFO' FROM dds.fact_trip WHERE ratecode_key = 99;
INSERT #r SELECT N'Khóa Unknown', N'payment_key = 5', N'', CAST(COUNT_BIG(*) AS nvarchar(50)), 'INFO' FROM dds.fact_trip WHERE payment_key = 5;
INSERT #r SELECT N'Khóa Unknown', N'payment_key = 9', N'', CAST(COUNT_BIG(*) AS nvarchar(50)), 'INFO' FROM dds.fact_trip WHERE payment_key = 9;
INSERT #r SELECT N'Khóa Unknown', N'passenger_group_key = 4 (Không rõ)', N'', CAST(COUNT_BIG(*) AS nvarchar(50)), 'INFO' FROM dds.fact_trip WHERE passenger_group_key = 4;
INSERT #r SELECT N'Khóa Unknown', N'distance_band_key = 7 (Lỗi đồng hồ)', N'', CAST(COUNT_BIG(*) AS nvarchar(50)), 'INFO' FROM dds.fact_trip WHERE distance_band_key = 7;

-- 5. nhật ký nạp (dòng OK mới nhất của mỗi tháng; dòng mới nhất bất kể trạng thái)
WITH ok AS (SELECT *, ROW_NUMBER() OVER (PARTITION BY src_month ORDER BY run_id DESC) rn FROM dds.etl_run_log WHERE status = 'OK'),
     lt AS (SELECT *, ROW_NUMBER() OVER (PARTITION BY src_month ORDER BY run_id DESC) rn FROM dds.etl_run_log)
INSERT @v
SELECT N'Nhật ký', N'số tháng có dòng OK trong etl_run_log', 24, (SELECT COUNT_BIG(*) FROM ok WHERE rn = 1), 0 UNION ALL
SELECT N'Nhật ký', N'số tháng mà dòng log mới nhất KHÔNG phải OK', 0, (SELECT COUNT_BIG(*) FROM lt WHERE rn = 1 AND status <> 'OK'), 0 UNION ALL
SELECT N'Nhật ký', N'số tháng lệch rows_stage <> rows_loaded + rows_rejected', 0,
       (SELECT COUNT_BIG(*) FROM ok WHERE rn = 1 AND rows_stage <> rows_loaded + rows_rejected), 0 UNION ALL
SELECT N'Nhật ký', N'tổng rows_loaded (log) = số dòng fact', @fact_n, (SELECT ISNULL(SUM(rows_loaded), 0) FROM ok WHERE rn = 1), 0 UNION ALL
SELECT N'Nhật ký', N'tổng rows_rejected (log) = số dòng dds.reject_trip', @rej_n, (SELECT ISNULL(SUM(rows_rejected), 0) FROM ok WHERE rn = 1), 0;

-- 6. đối chiếu với DDS DuckDB: từng tháng nguồn (số tháng LỆCH ở mỗi chỉ tiêu, kỳ vọng 0)
INSERT @v SELECT N'So với DuckDB', N'baseline_month có đủ 24 tháng', 24, COUNT_BIG(*), 0 FROM etl.baseline_month;
INSERT @v SELECT N'So với DuckDB', N'theo tháng: số tháng lệch số dòng fact', 0, COUNT_BIG(*), 0
FROM #fm f FULL JOIN etl.baseline_month b ON b.src_month = f.src_month WHERE ISNULL(f.n, -1) <> ISNULL(b.rows_loaded, -2);
INSERT @v SELECT N'So với DuckDB', N'theo tháng: số tháng lệch số dòng reject', 0, COUNT_BIG(*), 0
FROM #rj r FULL JOIN etl.baseline_month b ON b.src_month = r.src_month WHERE ISNULL(r.n, -1) <> ISNULL(b.rows_rejected, -2);
INSERT @v SELECT N'So với DuckDB', N'theo tháng: số tháng lệch doanh thu cước hợp lệ (dung sai 1 USD)', 0, COUNT_BIG(*), 0
FROM #fm f FULL JOIN etl.baseline_month b ON b.src_month = f.src_month WHERE ABS(ISNULL(f.rev_fare_ok, 0) - ISNULL(b.rev_fare_ok, 0)) > 1;
INSERT @v SELECT N'So với DuckDB', N'theo tháng: số tháng lệch tổng total_amount (dung sai 1 USD)', 0, COUNT_BIG(*), 0
FROM #fm f FULL JOIN etl.baseline_month b ON b.src_month = f.src_month WHERE ABS(ISNULL(f.sum_total, 0) - ISNULL(b.sum_total, 0)) > 1;
INSERT @v SELECT N'So với DuckDB', N'theo tháng: số tháng lệch tổng hành khách', 0, COUNT_BIG(*), 0
FROM #fm f FULL JOIN etl.baseline_month b ON b.src_month = f.src_month WHERE ISNULL(f.sum_passengers, -1) <> ISNULL(b.sum_passengers, -2);
INSERT @v SELECT N'So với DuckDB', N'theo tháng: số tháng lệch tổng quãng đường (dung sai 1 dặm)', 0, COUNT_BIG(*), 0
FROM #fm f FULL JOIN etl.baseline_month b ON b.src_month = f.src_month WHERE ABS(ISNULL(f.sum_distance, 0) - ISNULL(b.sum_distance, 0)) > 1;
INSERT @v SELECT N'So với DuckDB', N'theo tháng: số tháng lệch tổng thời lượng (giây)', 0, COUNT_BIG(*), 0
FROM #fm f FULL JOIN etl.baseline_month b ON b.src_month = f.src_month WHERE ISNULL(f.sum_duration, -1) <> ISNULL(b.sum_duration, -2);
INSERT @v SELECT N'So với DuckDB', N'theo năm-tháng đón và khu đón: số dòng lệch (chuyến, hành khách, doanh thu; dung sai 1 USD)', 0, COUNT_BIG(*), 0
FROM #fy f FULL JOIN etl.baseline_loc_month b ON b.yr = f.yr AND b.mth = f.mth AND b.pu_location_key = f.pu_location_key
WHERE f.trips IS NULL OR b.trips IS NULL OR f.trips <> b.trips                 -- thiếu một phía hoặc lệch số chuyến
   OR ISNULL(f.passengers, 0) <> ISNULL(b.passengers, 0)                        -- nhóm toàn NULL: SUM = NULL ở SQL Server, 0 ở file chuẩn
   OR ABS(ISNULL(f.revenue, 0) - ISNULL(b.revenue, 0)) > 1;

INSERT #r SELECT nhom, phep_kiem, CAST(ky_vong AS nvarchar(50)), CAST(thuc_te AS nvarchar(50)),
       CASE WHEN ABS(ky_vong - thuc_te) <= tol THEN 'OK' ELSE 'LECH' END FROM @v;
INSERT #r SELECT N'Thời gian', N'chạy bộ kiểm tra (giây)', N'', CAST(DATEDIFF(SECOND, @t0, SYSDATETIME()) AS nvarchar(50)), 'INFO';

SELECT nhom, phep_kiem, ky_vong, thuc_te, trang_thai FROM #r ORDER BY CASE trang_thai WHEN 'LECH' THEN 0 WHEN 'INFO' THEN 2 ELSE 1 END, nhom, phep_kiem;
SELECT COUNT(*) AS tong_dong, SUM(CASE WHEN trang_thai = 'LECH' THEN 1 ELSE 0 END) AS so_dong_lech FROM #r;
DROP TABLE #r, #fm, #fy, #rj;
GO
