-- BƯỚC 2b - Nạp 9 bảng chiều (cùng nội dung với run_dds.py). Chạy sau 02_ddl_tsql.sql. Chạy lại được (xóa rồi nạp lại).
-- Phần A: 8 chiều tự sinh bằng T-SQL (không cần tệp ngoài).
-- Phần B: dim_location đọc từ stage.taxi_zone_lookup - cần nạp tệp taxi_zone_lookup.csv bằng BULK INSERT
--         (SỬA đường dẫn ở biến @csv). Nếu BULK INSERT báo lỗi quyền, xem README (cách nạp bằng Import Flat File / SSIS).
SET NOCOUNT ON;
USE DW_TLC;
GO

-- ================================================================ PHẦN A
TRUNCATE TABLE dds.dim_date;
TRUNCATE TABLE dds.dim_time;
TRUNCATE TABLE dds.dim_vendor;
TRUNCATE TABLE dds.dim_ratecode;
TRUNCATE TABLE dds.dim_payment_type;
TRUNCATE TABLE dds.dim_passenger_group;
TRUNCATE TABLE dds.dim_distance_band;
TRUNCATE TABLE dds.dim_trip_flag;
GO

-- ---- dim_date: 01/01/2024 đến 31/01/2026 (762 ngày) + Unknown
DECLARE @hol TABLE (d date NOT NULL PRIMARY KEY, name nvarchar(50) NOT NULL);
INSERT @hol (d, name) VALUES
 ('2024-01-01', N'New Year'), ('2024-01-15', N'MLK Day'), ('2024-02-19', N'Presidents Day'),
 ('2024-05-27', N'Memorial Day'), ('2024-06-19', N'Juneteenth'), ('2024-07-04', N'Independence Day'),
 ('2024-09-02', N'Labor Day'), ('2024-10-14', N'Columbus Day'), ('2024-11-11', N'Veterans Day'),
 ('2024-11-28', N'Thanksgiving'), ('2024-12-25', N'Christmas'),
 ('2025-01-01', N'New Year'), ('2025-01-20', N'MLK Day'), ('2025-02-17', N'Presidents Day'),
 ('2025-05-26', N'Memorial Day'), ('2025-06-19', N'Juneteenth'), ('2025-07-04', N'Independence Day'),
 ('2025-09-01', N'Labor Day'), ('2025-10-13', N'Columbus Day'), ('2025-11-11', N'Veterans Day'),
 ('2025-11-27', N'Thanksgiving'), ('2025-12-25', N'Christmas'),
 ('2026-01-01', N'New Year'), ('2026-01-19', N'MLK Day');

WITH dg (n) AS (SELECT n FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) v (n)),
     t  (i) AS (SELECT a.n + 10 * b.n + 100 * c.n FROM dg a CROSS JOIN dg b CROSS JOIN dg c),
     cal (d) AS (SELECT DATEADD(DAY, i, CAST('2024-01-01' AS date)) FROM t WHERE i < 762)
INSERT dds.dim_date (date_key, full_date, dow_num, day_name, is_weekend, week_of_year, month_num, month_name,
                     [quarter], [year], year_month, is_holiday, holiday_name)
SELECT YEAR(c.d) * 10000 + MONTH(c.d) * 100 + DAY(c.d), c.d, x.dow,
       CHOOSE(x.dow + 1, 'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'),
       CASE WHEN x.dow IN (0, 6) THEN 1 ELSE 0 END,
       DATEPART(ISO_WEEK, c.d), MONTH(c.d),
       CHOOSE(MONTH(c.d), 'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
              'September', 'October', 'November', 'December'),
       DATEPART(QUARTER, c.d), YEAR(c.d), CONVERT(char(7), c.d, 120),
       CASE WHEN h.d IS NOT NULL THEN 1 ELSE 0 END, h.name
FROM cal c
CROSS APPLY (SELECT DATEDIFF(DAY, CAST('1900-01-07' AS date), c.d) % 7 AS dow) x   -- 07/01/1900 là Chủ nhật
LEFT JOIN @hol h ON h.d = c.d;

INSERT dds.dim_date (date_key, full_date, dow_num, day_name, is_weekend, week_of_year, month_num, month_name,
                     [quarter], [year], year_month, is_holiday, holiday_name)
VALUES (-1, NULL, NULL, 'Unknown', NULL, NULL, NULL, 'Unknown', NULL, NULL, 'Unknown', 0, NULL);
GO

-- ---- dim_time: 1.440 phút + Unknown
WITH dg (n) AS (SELECT n FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) v (n)),
     t  (i) AS (SELECT a.n + 10 * b.n + 100 * c.n + 1000 * e.n FROM dg a CROSS JOIN dg b CROSS JOIN dg c CROSS JOIN dg e)
INSERT dds.dim_time (time_key, hour_24, [minute], hour_label, day_part)
SELECT CAST(i AS smallint), CAST(i / 60 AS tinyint), CAST(i % 60 AS tinyint),
       CAST(i / 60 AS varchar(2)) + 'h',
       CASE WHEN i / 60 < 6 THEN N'Đêm' WHEN i / 60 < 12 THEN N'Sáng' WHEN i / 60 < 18 THEN N'Chiều' ELSE N'Tối' END
FROM t WHERE i < 1440;
INSERT dds.dim_time (time_key, hour_24, [minute], hour_label, day_part) VALUES (-1, NULL, NULL, 'Unknown', N'Unknown');
GO

-- ---- các chiều nhỏ
INSERT dds.dim_vendor (vendor_key, vendor_name) VALUES
 (1, N'Creative Mobile Technologies (CMT)'), (2, N'Curb Mobility (VTS)'), (6, N'Myle Technologies'),
 (7, N'Helix'), (-1, N'Unknown');

INSERT dds.dim_ratecode (ratecode_key, ratecode_name, ratecode_group) VALUES
 (1, N'1 Standard rate', N'Nội thành'), (2, N'2 JFK', N'Sân bay'), (3, N'3 Newark', N'Sân bay'),
 (4, N'4 Nassau or Westchester', N'Ngoại thành'), (5, N'5 Negotiated fare', N'Thỏa thuận'),
 (6, N'6 Group ride', N'Chia sẻ'), (99, N'99 Unknown', N'Không rõ');

INSERT dds.dim_payment_type (payment_key, payment_name, payment_group, tip_recorded) VALUES
 (0, N'0 Flex Fare', N'Flex Fare', 0), (1, N'1 Credit card', N'Thẻ', 1), (2, N'2 Cash', N'Tiền mặt', 0),
 (3, N'3 No charge', N'Khác', 0), (4, N'4 Dispute', N'Khác', 0), (5, N'5 Unknown', N'Khác', 0),
 (9, N'9 Other', N'Khác', 0);

INSERT dds.dim_passenger_group (passenger_group_key, group_name, min_passengers, max_passengers) VALUES
 (1, N'Solo', 1, 1), (2, N'Nhóm 2-4', 2, 4), (3, N'Nhóm >=5', 5, NULL), (4, N'Không rõ', NULL, NULL);

INSERT dds.dim_distance_band (distance_band_key, band_name, lower_mi, upper_mi) VALUES
 (1, N'0-1 dặm', 0, 1), (2, N'1-3 dặm', 1, 3), (3, N'3-5 dặm', 3, 5), (4, N'5-10 dặm', 5, 10),
 (5, N'10-20 dặm', 10, 20), (6, N'Trên 20 dặm', 20, 100), (7, N'Lỗi đồng hồ', NULL, NULL);

-- ---- dim_trip_flag: 48 tổ hợp; khóa đánh số theo thứ tự (FALSE < TRUE, 'N' < 'Unknown' < 'Y') như run_dds.py
INSERT dds.dim_trip_flag (trip_flag_key, fare_ok, dist_ok, speed_ok, passenger_known, store_and_fwd)
SELECT CAST(ROW_NUMBER() OVER (ORDER BY a.v, b.v, c.v, d.v, e.v) AS smallint), a.v, b.v, c.v, d.v, e.v
FROM (VALUES (CAST(1 AS bit)), (CAST(0 AS bit))) a (v)
CROSS JOIN (VALUES (CAST(1 AS bit)), (CAST(0 AS bit))) b (v)
CROSS JOIN (VALUES (CAST(1 AS bit)), (CAST(0 AS bit))) c (v)
CROSS JOIN (VALUES (CAST(1 AS bit)), (CAST(0 AS bit))) d (v)
CROSS JOIN (VALUES (CAST('Y' AS varchar(10))), ('N'), ('Unknown')) e (v);
GO

-- ================================================================ PHẦN B: dim_location
-- B1. Nạp tệp taxi_zone_lookup.csv vào stage.taxi_zone_lookup.
--     SỬA đường dẫn dưới đây thành đường dẫn THẬT của tệp trên máy chạy SQL Server (thường là data\tlc\taxi_zone_lookup.csv
--     trong thư mục dự án). Tài khoản dịch vụ SQL Server (hoặc đăng nhập Windows của bạn) phải đọc được tệp.
DECLARE @csv nvarchar(400) = N'C:\project_Demo\data\tlc\taxi_zone_lookup.csv';   -- <<< SỬA
TRUNCATE TABLE stage.taxi_zone_lookup;
DECLARE @sql nvarchar(max) = N'BULK INSERT stage.taxi_zone_lookup FROM ''' + REPLACE(@csv, '''', '''''') +
    N''' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDQUOTE = ''"'', CODEPAGE = ''65001'', TABLOCK)';
EXEC (@sql);
GO

-- B2. Dựng dim_location (265 khu + Unknown), cùng quy tắc với run_dds.py
TRUNCATE TABLE dds.dim_location;
INSERT dds.dim_location (location_key, zone, borough_raw, borough_group, service_zone, is_airport, has_polygon)
SELECT CAST(LocationID AS smallint), Zone, Borough,
       CASE WHEN Borough IN (N'Manhattan', N'Brooklyn', N'Queens', N'Bronx', N'Staten Island') THEN Borough ELSE N'Khác' END,
       service_zone,
       CASE WHEN Zone IN (N'JFK Airport', N'LaGuardia Airport', N'Newark Airport') THEN 1 ELSE 0 END,
       CASE WHEN LocationID IN (264, 265) THEN 0 ELSE 1 END
FROM stage.taxi_zone_lookup;
INSERT dds.dim_location (location_key, zone, borough_raw, borough_group, service_zone, is_airport, has_polygon)
VALUES (-1, N'Unknown', N'Unknown', N'Khác', N'Unknown', 0, 0);
GO

SELECT N'dim_date' AS bang, COUNT(*) AS so_dong FROM dds.dim_date
UNION ALL SELECT N'dim_time', COUNT(*) FROM dds.dim_time
UNION ALL SELECT N'dim_location', COUNT(*) FROM dds.dim_location
UNION ALL SELECT N'dim_vendor', COUNT(*) FROM dds.dim_vendor
UNION ALL SELECT N'dim_ratecode', COUNT(*) FROM dds.dim_ratecode
UNION ALL SELECT N'dim_payment_type', COUNT(*) FROM dds.dim_payment_type
UNION ALL SELECT N'dim_passenger_group', COUNT(*) FROM dds.dim_passenger_group
UNION ALL SELECT N'dim_distance_band', COUNT(*) FROM dds.dim_distance_band
UNION ALL SELECT N'dim_trip_flag', COUNT(*) FROM dds.dim_trip_flag;
GO
