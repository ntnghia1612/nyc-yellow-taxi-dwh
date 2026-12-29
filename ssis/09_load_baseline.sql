-- BƯỚC 6a - Nạp số liệu chuẩn (xuất từ DDS DuckDB bằng export_baseline.py) vào SQL Server để đối chiếu.
-- Cần chạy trước: docker compose exec mage python /home/src/export_baseline.py  (tạo hai file CSV trong D:\tlc_csv)
-- Dịch vụ SQL Server phải đọc được thư mục này (cùng điều kiện như khi nạp taxi_zone_lookup.csv ở file 03).
SET NOCOUNT ON;
USE DW_TLC;
GO
DECLARE @dir nvarchar(300) = N'D:\tlc_csv\';        -- <<< SỬA nếu khác

DROP TABLE IF EXISTS etl.baseline_month;
CREATE TABLE etl.baseline_month (
    src_month char(7) NOT NULL PRIMARY KEY, rows_loaded bigint NOT NULL, rows_rejected bigint NOT NULL,
    rev_fare_ok decimal(18, 2) NOT NULL, sum_total decimal(18, 2) NOT NULL, sum_passengers bigint NOT NULL,
    sum_distance decimal(18, 2) NOT NULL, sum_duration bigint NOT NULL);
DROP TABLE IF EXISTS etl.baseline_loc_month;
CREATE TABLE etl.baseline_loc_month (
    yr smallint NOT NULL, mth tinyint NOT NULL, pu_location_key smallint NOT NULL,
    trips bigint NOT NULL, passengers bigint NOT NULL, revenue decimal(18, 2) NOT NULL,
    PRIMARY KEY (yr, mth, pu_location_key));

DECLARE @sql nvarchar(max);
SET @sql = N'BULK INSERT etl.baseline_month FROM ''' + @dir + N'baseline_month.csv'' WITH (FIRSTROW = 2, FIELDTERMINATOR = '','', ROWTERMINATOR = ''0x0a'', TABLOCK);';
EXEC (@sql);
SET @sql = N'BULK INSERT etl.baseline_loc_month FROM ''' + @dir + N'baseline_loc_month.csv'' WITH (FIRSTROW = 2, FIELDTERMINATOR = '','', ROWTERMINATOR = ''0x0a'', TABLOCK);';
EXEC (@sql);

SELECT (SELECT COUNT(*) FROM etl.baseline_month) AS so_thang_chuan,           -- phải 24
       (SELECT SUM(rows_loaded) FROM etl.baseline_month) AS tong_fact_chuan,   -- phải 88.281.614
       (SELECT SUM(rows_rejected) FROM etl.baseline_month) AS tong_reject_chuan, -- phải 1.610.708
       (SELECT COUNT(*) FROM etl.baseline_loc_month) AS so_dong_theo_khu;
GO
