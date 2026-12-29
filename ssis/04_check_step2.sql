-- BƯỚC 2c - Kiểm tra cổng 2 ("DDL chạy sạch, dim khớp số dòng"). Chạy sau 02 và 03.
-- Kết quả là một bảng cùng dạng dds_check.csv: nhom, phep_kiem, ky_vong, thuc_te, trang_thai.
-- Gửi lại bảng này (xuất CSV từ SSMS: chuột phải kết quả > Save Results As, hoặc chụp ảnh). Mọi dòng phải OK.
-- Các giá trị kỳ vọng ở nhóm "Chiều" lấy từ dds_check.csv của run_dds.py; nhóm "Lịch" được tính độc lập bằng Python.
SET NOCOUNT ON;
USE DW_TLC;
GO

CREATE TABLE #r (nhom nvarchar(30), phep_kiem nvarchar(200), ky_vong nvarchar(50), thuc_te nvarchar(50), trang_thai varchar(10));

DECLARE @v TABLE (nhom nvarchar(30), phep_kiem nvarchar(200), ky_vong bigint, thuc_te bigint);

-- 1. số dòng các bảng chiều (khớp dds_check.csv)
INSERT @v SELECT N'Chiều', N'dim_date: số dòng',            763, COUNT_BIG(*) FROM dds.dim_date;
INSERT @v SELECT N'Chiều', N'dim_time: số dòng',            1441, COUNT_BIG(*) FROM dds.dim_time;
INSERT @v SELECT N'Chiều', N'dim_location: số dòng',        266, COUNT_BIG(*) FROM dds.dim_location;
INSERT @v SELECT N'Chiều', N'dim_vendor: số dòng',          5, COUNT_BIG(*) FROM dds.dim_vendor;
INSERT @v SELECT N'Chiều', N'dim_ratecode: số dòng',        7, COUNT_BIG(*) FROM dds.dim_ratecode;
INSERT @v SELECT N'Chiều', N'dim_payment_type: số dòng',    7, COUNT_BIG(*) FROM dds.dim_payment_type;
INSERT @v SELECT N'Chiều', N'dim_passenger_group: số dòng', 4, COUNT_BIG(*) FROM dds.dim_passenger_group;
INSERT @v SELECT N'Chiều', N'dim_distance_band: số dòng',   7, COUNT_BIG(*) FROM dds.dim_distance_band;
INSERT @v SELECT N'Chiều', N'dim_trip_flag: số dòng',       48, COUNT_BIG(*) FROM dds.dim_trip_flag;

-- 2. kiểm tra nội dung dim_date / dim_time / dim_location / dim_trip_flag
INSERT @v SELECT N'Lịch', N'dim_date: số ngày thật (không tính Unknown)', 762, COUNT_BIG(*) FROM dds.dim_date WHERE date_key <> -1;
INSERT @v SELECT N'Lịch', N'dim_date: số ngày cuối tuần',                 217, COUNT_BIG(*) FROM dds.dim_date WHERE is_weekend = 1;
INSERT @v SELECT N'Lịch', N'dim_date: số ngày lễ',                        24,  COUNT_BIG(*) FROM dds.dim_date WHERE is_holiday = 1;
INSERT @v SELECT N'Lịch', N'dim_date: số tháng khác nhau (2024-01 đến 2026-01)', 25, COUNT(DISTINCT year_month) FROM dds.dim_date WHERE date_key <> -1;
INSERT @v SELECT N'Lịch', N'dim_date: 01/01/2024 là thứ Hai (dow_num = 1)', 1, COUNT_BIG(*) FROM dds.dim_date WHERE date_key = 20240101 AND dow_num = 1 AND day_name = 'Monday';
INSERT @v SELECT N'Lịch', N'dim_date: 01/01/2025 là thứ Tư (dow_num = 3)', 1, COUNT_BIG(*) FROM dds.dim_date WHERE date_key = 20250101 AND dow_num = 3;
INSERT @v SELECT N'Lịch', N'dim_date: 30/12/2024 thuộc tuần ISO 1',        1, COUNT_BIG(*) FROM dds.dim_date WHERE date_key = 20241230 AND week_of_year = 1;
INSERT @v SELECT N'Lịch', N'dim_date: ngày đầu 2024-01-01, ngày cuối 2026-01-31', 2,
       (SELECT COUNT_BIG(*) FROM dds.dim_date WHERE (date_key = 20240101 AND full_date = '2024-01-01') OR (date_key = 20260131 AND full_date = '2026-01-31'));
INSERT @v SELECT N'Lịch', N'dim_time: 1.440 phút thật',                    1440, COUNT_BIG(*) FROM dds.dim_time WHERE time_key BETWEEN 0 AND 1439;
INSERT @v SELECT N'Lịch', N'dim_time: mỗi buổi 360 phút (Đêm/Sáng/Chiều/Tối)', 1,
       (SELECT CASE WHEN COUNT(*) = 4 AND MIN(n) = 360 AND MAX(n) = 360 THEN 1 ELSE 0 END
        FROM (SELECT day_part, COUNT(*) AS n FROM dds.dim_time WHERE time_key >= 0 GROUP BY day_part) g);
INSERT @v SELECT N'Lịch', N'dim_location: số sân bay (JFK, LaGuardia, Newark)', 3, COUNT_BIG(*) FROM dds.dim_location WHERE is_airport = 1;
INSERT @v SELECT N'Lịch', N'dim_location: khu không có polygon (264, 265, Unknown)', 3, COUNT_BIG(*) FROM dds.dim_location WHERE has_polygon = 0;
INSERT @v SELECT N'Lịch', N'dim_trip_flag: dòng 1 = (0,0,0,0,N)', 1, COUNT_BIG(*) FROM dds.dim_trip_flag
       WHERE trip_flag_key = 1 AND fare_ok = 0 AND dist_ok = 0 AND speed_ok = 0 AND passenger_known = 0 AND store_and_fwd = 'N';
INSERT @v SELECT N'Lịch', N'dim_trip_flag: dòng 48 = (1,1,1,1,Y)', 1, COUNT_BIG(*) FROM dds.dim_trip_flag
       WHERE trip_flag_key = 48 AND fare_ok = 1 AND dist_ok = 1 AND speed_ok = 1 AND passenger_known = 1 AND store_and_fwd = 'Y';

-- 3. cấu trúc DDL
INSERT @v SELECT N'DDL', N'số bảng trong schema stage, dds, etl', 17,
       (SELECT COUNT_BIG(*) FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE s.name IN (N'stage', N'dds', N'etl'));
INSERT @v SELECT N'DDL', N'fact_trip: số cột', 29, COUNT_BIG(*) FROM sys.columns WHERE object_id = OBJECT_ID(N'dds.fact_trip');
INSERT @v SELECT N'DDL', N'fact_trip: có clustered columnstore', 1, COUNT_BIG(*) FROM sys.indexes WHERE object_id = OBJECT_ID(N'dds.fact_trip') AND type = 5;
INSERT @v SELECT N'DDL', N'fact_trip: số phân vùng', 24, COUNT_BIG(*) FROM sys.partitions WHERE object_id = OBJECT_ID(N'dds.fact_trip') AND index_id = 1;
INSERT @v SELECT N'DDL', N'phân vùng của tháng 2024-01', 1,  $PARTITION.pf_src_month('2024-01');
INSERT @v SELECT N'DDL', N'phân vùng của tháng 2024-02', 2,  $PARTITION.pf_src_month('2024-02');
INSERT @v SELECT N'DDL', N'phân vùng của tháng 2025-12', 24, $PARTITION.pf_src_month('2025-12');
INSERT @v SELECT N'DDL', N'etl.metadata: có dòng yellow_taxi', 1, COUNT_BIG(*) FROM etl.metadata WHERE source_name = 'yellow_taxi';
INSERT @v SELECT N'DDL', N'mô hình khôi phục SIMPLE', 1, COUNT_BIG(*) FROM sys.databases WHERE name = N'DW_TLC' AND recovery_model_desc = N'SIMPLE';

INSERT #r SELECT nhom, phep_kiem, CAST(ky_vong AS nvarchar(50)), CAST(thuc_te AS nvarchar(50)),
       CASE WHEN ky_vong = thuc_te THEN 'OK' ELSE 'LECH' END FROM @v;

-- 4. chỉ để biết (không có kỳ vọng cứng)
INSERT #r SELECT N'Thông tin', N'fact_trip: số dòng hiện có', N'', CAST(COUNT_BIG(*) AS nvarchar(50)), 'INFO' FROM dds.fact_trip;
INSERT #r SELECT N'Thông tin', N'stage.taxi_zone_lookup: số dòng (kỳ vọng 265)', N'265', CAST(COUNT_BIG(*) AS nvarchar(50)),
       CASE WHEN COUNT_BIG(*) = 265 THEN 'OK' ELSE 'LECH' END FROM stage.taxi_zone_lookup;

SELECT nhom, phep_kiem, ky_vong, thuc_te, trang_thai FROM #r ORDER BY CASE trang_thai WHEN 'LECH' THEN 0 ELSE 1 END, nhom, phep_kiem;
SELECT COUNT(*) AS tong_dong, SUM(CASE WHEN trang_thai = 'LECH' THEN 1 ELSE 0 END) AS so_dong_lech FROM #r;
DROP TABLE #r;
GO
