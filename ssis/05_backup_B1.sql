-- MỐC B1 - Sao lưu đầy đủ sau khi cổng 2 đạt (schema + 9 dim, chưa có fact). Chạy sau khi 04_check_step2.sql không còn LECH.
-- SỬA @dir thành thư mục TRÊN Ổ ĐĨA KHÁC với ổ chứa dữ liệu SQL Server (nếu có), tài khoản dịch vụ SQL Server phải ghi được.
-- Các mốc sau dùng cùng mẫu, đổi @ten thành B2, B3, B4, B5.
SET NOCOUNT ON;
USE master;
GO
DECLARE @dir nvarchar(300) = N'D:\backup_tlc\';                -- <<< SỬA (thư mục phải tồn tại)
DECLARE @ten nvarchar(20)  = N'B1';
DECLARE @file nvarchar(400) = @dir + N'DW_TLC_' + @ten + N'.bak';

BACKUP DATABASE DW_TLC TO DISK = @file
    WITH COMPRESSION, CHECKSUM, INIT, STATS = 10, NAME = N'DW_TLC mốc B1';

-- Kiểm tra bản sao đọc được và không hỏng
RESTORE VERIFYONLY FROM DISK = @file WITH CHECKSUM;

-- Ghi lại kích thước bản sao (để ước dung lượng các mốc sau)
SELECT @file AS tep_sao_luu, CAST(backup_size / 1048576.0 AS decimal(12, 1)) AS mb, CAST(compressed_backup_size / 1048576.0 AS decimal(12, 1)) AS mb_nen,
       backup_finish_date
FROM msdb.dbo.backupset WHERE database_name = N'DW_TLC' ORDER BY backup_finish_date DESC OFFSET 0 ROWS FETCH NEXT 1 ROWS ONLY;
GO

/* ---- THỬ KHÔI PHỤC MỘT LẦN (chỉ ở mốc B1) sang cơ sở dữ liệu tên khác, để chắc quy trình dùng được.
   1) Xem tên file logic:   RESTORE FILELISTONLY FROM DISK = N'D:\backup_tlc\DW_TLC_B1.bak';
   2) Khôi phục (sửa đường dẫn MOVE cho đúng máy bạn), kiểm tra rồi xóa bản thử:

   RESTORE DATABASE DW_TLC_RESTORETEST FROM DISK = N'D:\backup_tlc\DW_TLC_B1.bak'
       WITH MOVE N'DW_TLC'     TO N'D:\backup_tlc\DW_TLC_RESTORETEST.mdf',
            MOVE N'DW_TLC_log' TO N'D:\backup_tlc\DW_TLC_RESTORETEST_log.ldf', STATS = 10;
   SELECT COUNT(*) FROM DW_TLC_RESTORETEST.dds.dim_date;      -- kỳ vọng 763
   DROP DATABASE DW_TLC_RESTORETEST;

   ---- QUAY LUI THẬT (khi một bước sau B1 hỏng diện rộng): khôi phục đè lên DW_TLC
   ALTER DATABASE DW_TLC SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
   RESTORE DATABASE DW_TLC FROM DISK = N'D:\backup_tlc\DW_TLC_B1.bak' WITH REPLACE, STATS = 10;
   ALTER DATABASE DW_TLC SET MULTI_USER;
   rồi chạy lại 04_check_step2.sql để xác nhận trạng thái.
*/
