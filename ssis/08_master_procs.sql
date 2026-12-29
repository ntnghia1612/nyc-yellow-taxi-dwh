-- BƯỚC 5 - Stored procedure cho package Master: kiểm tra trước khi chạy 24 tháng và ghi lỗi ở mức Master.
-- Chạy sau khi cổng 4 đạt. Chạy lại được (CREATE OR ALTER). Cũng chạy lại 06_load_procs.sql (usp_months_to_load có thêm tham số).
SET NOCOUNT ON;
USE DW_TLC;
GO

-- ---------------------------------------------------------------- kiểm tra trước khi nạp (Execute SQL Task đầu Master)
-- Sai điều kiện nào thì THROW và Master dừng, chưa đụng vào dữ liệu.
CREATE OR ALTER PROCEDURE dds.usp_precheck @min_free_gb int = 15
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @free_gb decimal(10, 1);

    IF DATABASEPROPERTYEX(N'DW_TLC', 'Status') <> N'ONLINE'
        THROW 50010, N'Cơ sở dữ liệu DW_TLC không ở trạng thái ONLINE', 1;
    IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = N'DW_TLC' AND recovery_model_desc = N'SIMPLE')
        THROW 50011, N'DW_TLC phải ở recovery model SIMPLE (nếu không log sẽ phình khi nạp 88 triệu dòng)', 1;

    SELECT @free_gb = CAST(MIN(v.available_bytes) / 1073741824.0 AS decimal(10, 1))
    FROM sys.master_files f CROSS APPLY sys.dm_os_volume_stats(f.database_id, f.file_id) v
    WHERE f.database_id = DB_ID(N'DW_TLC');
    IF @free_gb < @min_free_gb
    BEGIN
        DECLARE @m1 nvarchar(200) = CONCAT(N'Ổ chứa DW_TLC chỉ còn ', @free_gb, N' GB trống, cần ít nhất ', @min_free_gb, N' GB');
        THROW 50012, @m1, 1;
    END

    -- 9 chiều phải đủ dòng (đã đạt ở cổng 2); thiếu là dim bị xóa hoặc nạp lại dở
    IF (SELECT COUNT(*) FROM dds.dim_date) <> 763 OR (SELECT COUNT(*) FROM dds.dim_time) <> 1441
       OR (SELECT COUNT(*) FROM dds.dim_location) <> 266 OR (SELECT COUNT(*) FROM dds.dim_trip_flag) <> 48
        THROW 50013, N'Các bảng chiều không đủ số dòng kỳ vọng (763 / 1441 / 266 / 48): chạy lại 03_load_dims.sql và 04_check_step2.sql', 1;

    -- fact_trip phải có columnstore và 24 phân vùng
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dds.fact_trip') AND type = 5)
       OR (SELECT COUNT(*) FROM sys.partitions WHERE object_id = OBJECT_ID(N'dds.fact_trip') AND index_id = 1) <> 24
        THROW 50014, N'dds.fact_trip thiếu clustered columnstore hoặc không đủ 24 phân vùng', 1;

    SELECT N'OK' AS precheck, @free_gb AS free_gb;
END
GO

-- ---------------------------------------------------------------- lỗi ở mức Master (xuất CSV hỏng, gọi package con hỏng, xóa CSV hỏng)
-- Ghi một dòng FAILED cho tháng đang xử lý. Event Handler có thể kích hoạt nhiều lần cho cùng một lỗi nên chống ghi trùng trong 5 phút.
CREATE OR ALTER PROCEDURE dds.usp_master_fail @src_month char(7) = NULL, @message nvarchar(4000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @src_month IS NULL OR @src_month = '' RETURN;     -- lỗi xảy ra trước khi vào vòng lặp (ví dụ kiểm tra trước)
    IF NOT EXISTS (SELECT 1 FROM dds.etl_run_log
                   WHERE package_name = N'00_Master' AND src_month = @src_month AND status = 'FAILED'
                     AND finished_at > DATEADD(MINUTE, -5, SYSDATETIME()))
        INSERT dds.etl_run_log (package_name, src_month, status, finished_at, message)
        VALUES (N'00_Master', @src_month, 'FAILED', SYSDATETIME(), LEFT(@message, 4000));
END
GO

SELECT name AS thu_tuc FROM sys.procedures WHERE schema_id = SCHEMA_ID(N'dds') ORDER BY name;
GO
