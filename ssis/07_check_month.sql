-- KIỂM TRA MỘT THÁNG đã nạp (cổng 4). Chạy SAU khi package nạp xong tháng và stage vẫn còn dữ liệu của đúng tháng đó
-- (stage chỉ giữ tháng đang nạp, nên chạy ngay sau lần nạp, trước khi nạp tháng khác).
-- SỬA @m. Kết quả cùng dạng dds_check.csv: nhom, phep_kiem, ky_vong, thuc_te, trang_thai.
-- Ngoài các dòng này, so rows_stage, rows_loaded, rows_rejected của tháng với dòng cùng tháng trong dds_run_log.csv
-- (kết quả run_dds.py bạn đã chạy): phải trùng tuyệt đối.
SET NOCOUNT ON;
USE DW_TLC;
GO
DECLARE @m char(7) = '2024-01';      -- <<< SỬA

DECLARE @r TABLE (nhom nvarchar(30), phep_kiem nvarchar(200), ky_vong decimal(20, 2), thuc_te decimal(20, 2), tol decimal(10, 2));

DECLARE @stage bigint = (SELECT COUNT_BIG(*) FROM stage.stg_yellow_trips WHERE src_month = @m);
DECLARE @view  bigint = (SELECT COUNT_BIG(*) FROM stage.v_yellow_clean WHERE src_month = @m);
DECLARE @fact  bigint = (SELECT COUNT_BIG(*) FROM dds.fact_trip WHERE src_month = @m);
DECLARE @rej   bigint = (SELECT COUNT_BIG(*) FROM dds.reject_trip WHERE src_month = @m);

-- 1. số dòng
INSERT @r VALUES (N'Số dòng', N'fact_trip so với stage.v_yellow_clean', @view, @fact, 0);
INSERT @r VALUES (N'Số dòng', N'reject_trip = stage - view làm sạch', @stage - @view, @rej, 0);
INSERT @r VALUES (N'Số dòng', N'stage = fact + reject', @stage, @fact + @rej, 0);
INSERT @r SELECT N'Số dòng', N'fact_trip chỉ có tháng này trong phân vùng của nó', 0,
       (SELECT COUNT_BIG(*) FROM dds.fact_trip WHERE src_month <> @m AND $PARTITION.pf_src_month(src_month) = $PARTITION.pf_src_month(@m)), 0;
INSERT @r SELECT N'Số dòng', N'số chuyến theo năm đón (fact so với view): lệch tuyệt đối', 0,
       (SELECT ISNULL(SUM(ABS(ISNULL(a.n, 0) - ISNULL(b.n, 0))), 0)
        FROM (SELECT d.[year] AS y, SUM(CAST(f.trip_count AS bigint)) AS n FROM dds.fact_trip f JOIN dds.dim_date d ON d.date_key = f.pickup_date_key WHERE f.src_month = @m GROUP BY d.[year]) a
        FULL JOIN (SELECT YEAR(tpep_pickup_datetime) AS y, COUNT_BIG(*) AS n FROM stage.v_yellow_clean WHERE src_month = @m GROUP BY YEAR(tpep_pickup_datetime)) b ON a.y = b.y), 0;

-- 2. doanh thu (chỉ chuyến có cước hợp lệ), sai số cho phép 1 USD do làm tròn float -> decimal
INSERT @r SELECT N'Doanh thu', N'doanh thu USD của tháng: fact so với view', ROUND(ISNULL(v.s, 0), 2), ROUND(ISNULL(f.s, 0), 2), 1.00
FROM (SELECT SUM(CAST(total_amount AS decimal(20, 2))) AS s FROM stage.v_yellow_clean WHERE src_month = @m AND fare_ok = 1) v
CROSS JOIN (SELECT SUM(f.total_amount) AS s FROM dds.fact_trip f JOIN dds.dim_trip_flag t ON t.trip_flag_key = f.trip_flag_key
            WHERE f.src_month = @m AND t.fare_ok = 1) f;

-- 3. khóa mồ côi: mỗi khóa ngoại phải có trong bảng chiều
INSERT @r SELECT N'Khóa mồ côi', N'pickup_date_key không có trong dim_date',       0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_date x WHERE x.date_key = f.pickup_date_key);
INSERT @r SELECT N'Khóa mồ côi', N'pickup_time_key không có trong dim_time',       0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_time x WHERE x.time_key = f.pickup_time_key);
INSERT @r SELECT N'Khóa mồ côi', N'dropoff_date_key không có trong dim_date',      0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_date x WHERE x.date_key = f.dropoff_date_key);
INSERT @r SELECT N'Khóa mồ côi', N'dropoff_time_key không có trong dim_time',      0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_time x WHERE x.time_key = f.dropoff_time_key);
INSERT @r SELECT N'Khóa mồ côi', N'pu_location_key không có trong dim_location',   0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_location x WHERE x.location_key = f.pu_location_key);
INSERT @r SELECT N'Khóa mồ côi', N'do_location_key không có trong dim_location',   0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_location x WHERE x.location_key = f.do_location_key);
INSERT @r SELECT N'Khóa mồ côi', N'vendor_key không có trong dim_vendor',          0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_vendor x WHERE x.vendor_key = f.vendor_key);
INSERT @r SELECT N'Khóa mồ côi', N'ratecode_key không có trong dim_ratecode',      0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_ratecode x WHERE x.ratecode_key = f.ratecode_key);
INSERT @r SELECT N'Khóa mồ côi', N'payment_key không có trong dim_payment_type',   0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_payment_type x WHERE x.payment_key = f.payment_key);
INSERT @r SELECT N'Khóa mồ côi', N'passenger_group_key không có trong dim_passenger_group', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_passenger_group x WHERE x.passenger_group_key = f.passenger_group_key);
INSERT @r SELECT N'Khóa mồ côi', N'distance_band_key không có trong dim_distance_band', 0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_distance_band x WHERE x.distance_band_key = f.distance_band_key);
INSERT @r SELECT N'Khóa mồ côi', N'trip_flag_key không có trong dim_trip_flag',    0, COUNT_BIG(*), 0 FROM dds.fact_trip f WHERE f.src_month = @m AND NOT EXISTS (SELECT 1 FROM dds.dim_trip_flag x WHERE x.trip_flag_key = f.trip_flag_key);
INSERT @r SELECT N'Khóa Unknown', N'pickup_date_key = -1 (kỳ vọng 0)', 0, COUNT_BIG(*), 0 FROM dds.fact_trip WHERE src_month = @m AND pickup_date_key = -1;

-- 4. nhật ký
INSERT @r SELECT N'Nhật ký', N'dòng nhật ký mới nhất có status OK', 1,
       (SELECT COUNT_BIG(*) FROM (SELECT TOP (1) status FROM dds.etl_run_log WHERE src_month = @m ORDER BY run_id DESC) x WHERE x.status = 'OK'), 0;
INSERT @r SELECT N'Nhật ký', N'rows_stage = rows_loaded + rows_rejected', 0,
       (SELECT COUNT_BIG(*) FROM (SELECT TOP (1) * FROM dds.etl_run_log WHERE src_month = @m ORDER BY run_id DESC) l WHERE l.rows_stage <> l.rows_loaded + l.rows_rejected), 0;

SELECT nhom, phep_kiem, ky_vong, thuc_te, CASE WHEN ABS(ky_vong - thuc_te) <= tol THEN 'OK' ELSE 'LECH' END AS trang_thai
FROM @r ORDER BY CASE WHEN ABS(ky_vong - thuc_te) <= tol THEN 1 ELSE 0 END, nhom, phep_kiem;

-- Số liệu của tháng để đối chiếu với dds_run_log.csv của run_dds.py
SELECT @m AS src_month, @stage AS rows_stage, @fact AS rows_loaded, @rej AS rows_rejected;
GO
