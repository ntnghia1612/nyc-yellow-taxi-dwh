-- BƯỚC 1 - Kiểm tra môi trường SQL Server và tạo cơ sở dữ liệu kho (DW_TLC)
-- Chạy trong SSMS, kết nối vào instance sẽ dùng cho SSIS. Chạy cả file (F5), rồi chụp/gửi lại 2 bảng kết quả.
-- File lưu UTF-8 (có BOM). Nếu dùng sqlcmd: sqlcmd -S . -E -f 65001 -i 01_env_check.sql
SET NOCOUNT ON;

-- 1. Thông tin máy chủ
SELECT N'Phiên bản SQL Server'        AS muc, CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(100)) AS gia_tri
UNION ALL SELECT N'Edition (cần Developer)',        CAST(SERVERPROPERTY('Edition') AS nvarchar(100))
UNION ALL SELECT N'EngineEdition (3 = Developer/Enterprise)', CAST(SERVERPROPERTY('EngineEdition') AS nvarchar(100))
UNION ALL SELECT N'Collation máy chủ',              CAST(SERVERPROPERTY('Collation') AS nvarchar(100))
UNION ALL SELECT N'Tên máy',                         CAST(SERVERPROPERTY('MachineName') AS nvarchar(100))
UNION ALL SELECT N'Thư mục dữ liệu mặc định',        CAST(SERVERPROPERTY('InstanceDefaultDataPath') AS nvarchar(400))
UNION ALL SELECT N'Thư mục log mặc định',            CAST(SERVERPROPERTY('InstanceDefaultLogPath') AS nvarchar(400))
UNION ALL SELECT N'max server memory (MB)',          CAST(value_in_use AS nvarchar(100)) FROM sys.configurations WHERE name = N'max server memory (MB)'
UNION ALL SELECT N'Có catalog SSISDB? (chỉ cần ở bước 6)', CASE WHEN DB_ID(N'SSISDB') IS NULL THEN N'Chưa có' ELSE N'Có' END;

-- 2. Dung lượng trống của các ổ chứa file cơ sở dữ liệu (cần dư dung lượng cho fact_trip và các bản BAK)
SELECT DISTINCT vs.volume_mount_point AS o_dia,
       CAST(vs.available_bytes / 1073741824.0 AS decimal(10, 1)) AS trong_gb,
       CAST(vs.total_bytes / 1073741824.0 AS decimal(10, 1))     AS tong_gb
FROM sys.master_files AS mf
CROSS APPLY sys.dm_os_volume_stats(mf.database_id, mf.file_id) AS vs;
GO

-- 3. Tạo cơ sở dữ liệu kho (chạy lại nhiều lần vẫn an toàn)
IF DB_ID(N'DW_TLC') IS NULL
BEGIN
    CREATE DATABASE DW_TLC;
    -- Cơ sở dữ liệu mới: tên file logic mặc định là DW_TLC và DW_TLC_log. Tăng bước tự mở rộng để nạp 88 triệu dòng
    -- không phải mở rộng file hàng nghìn lần.
    ALTER DATABASE DW_TLC MODIFY FILE (NAME = N'DW_TLC',     FILEGROWTH = 1024MB);
    ALTER DATABASE DW_TLC MODIFY FILE (NAME = N'DW_TLC_log', FILEGROWTH = 512MB);
END
GO
-- Mô hình khôi phục SIMPLE: log không phình khi nạp lớn. Đổi lại, quay lui chỉ dựa vào bản BAK đầy đủ (mốc B1..B5).
ALTER DATABASE DW_TLC SET RECOVERY SIMPLE;
GO
SELECT name AS co_so_du_lieu, recovery_model_desc AS mo_hinh_khoi_phuc, collation_name
FROM sys.databases WHERE name = N'DW_TLC';
GO
