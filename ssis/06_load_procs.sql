-- BƯỚC 3 và 4 - Stored procedure nạp MỘT THÁNG: chuyển từ LOAD_SQL trong run_dds.py sang T-SQL.
-- Chạy sau khi cổng 2 đạt (02, 03, 04 xong). Chạy lại được (CREATE OR ALTER).
-- Luồng cho một tháng (package LoadMonth gọi theo thứ tự):
--   1. dds.usp_load_month_begin      kiểm tra tháng hợp lệ, xóa stage, ghi nhật ký STARTED, đặt cet
--   2. Data Flow                     đọc DuckDB (ODBC) -> stage.stg_yellow_trips   (làm trong SSIS)
--   3. dds.usp_load_month_transform  một giao dịch: TRUNCATE partition của tháng, ghi dòng bị loại, nạp fact; lỗi thì ROLLBACK
--   4. dds.usp_run_fail              (Event Handler OnError) ghi FAILED nếu lỗi xảy ra ở bước 2
-- Nguyên tắc: không xóa dữ liệu cũ của tháng trước khi stage đã có đủ số dòng của nguồn.
SET NOCOUNT ON;
USE DW_TLC;
GO

-- ---------------------------------------------------------------- view làm sạch (cùng quy tắc profile.v_yellow_clean của DuckDB)
CREATE OR ALTER VIEW stage.v_yellow_clean AS
SELECT s.*,
       CAST(CASE WHEN s.fare_amount > 0 THEN 1 ELSE 0 END AS bit)                           AS fare_ok,
       CAST(CASE WHEN s.trip_distance > 0 AND s.trip_distance <= 100 THEN 1 ELSE 0 END AS bit) AS dist_ok,
       CAST(CASE WHEN s.passenger_count IS NOT NULL THEN 1 ELSE 0 END AS bit)               AS passenger_known
FROM stage.stg_yellow_trips AS s
WHERE s.tpep_pickup_datetime >= '2024-01-01'
  AND s.tpep_pickup_datetime <  '2026-01-01'
  AND s.tpep_dropoff_datetime >= s.tpep_pickup_datetime
  AND s.total_amount >= 0
  AND ISNULL(s.payment_type, -1) <> 6
  AND (s.fare_amount > 0 OR s.payment_type = 0);
GO

-- ---------------------------------------------------------------- 1. bắt đầu một tháng
CREATE OR ALTER PROCEDURE dds.usp_load_month_begin
    @src_month char(7), @package nvarchar(100) = NULL, @run_id int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    -- Chặn tháng ngoài 24 phân vùng: tháng ngoài phạm vi sẽ rơi vào phân vùng cuối và TRUNCATE nhầm dữ liệu 2025-12.
    IF @src_month NOT LIKE '[0-9][0-9][0-9][0-9]-[0-1][0-9]' OR @src_month < '2024-01' OR @src_month > '2025-12'
        THROW 50001, N'src_month phải có dạng yyyy-mm trong khoảng 2024-01 đến 2025-12', 1;

    TRUNCATE TABLE stage.stg_yellow_trips;          -- stage chỉ chứa tháng đang nạp

    INSERT dds.etl_run_log (package_name, src_month, status) VALUES (@package, @src_month, 'STARTED');
    SET @run_id = CAST(SCOPE_IDENTITY() AS int);

    UPDATE etl.metadata SET cet = SYSDATETIME() WHERE source_name = 'yellow_taxi';   -- current extraction time
END
GO

-- ---------------------------------------------------------------- 3. biến đổi và nạp fact (một giao dịch)
CREATE OR ALTER PROCEDURE dds.usp_load_month_transform
    @src_month char(7), @run_id int, @expected_rows bigint = NULL      -- @expected_rows: số dòng đếm ở nguồn DuckDB
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @t0 datetime2(3) = SYSDATETIME(), @rows_stage bigint, @rows_loaded bigint, @rows_rej bigint,
            @p int, @sql nvarchar(200);

    BEGIN TRY
        -- Kiểm tra TRƯỚC khi xóa bất cứ thứ gì
        SELECT @rows_stage = COUNT_BIG(*) FROM stage.stg_yellow_trips WHERE src_month = @src_month;
        IF @rows_stage = 0
            THROW 50002, N'Stage rỗng cho tháng này: dừng để không xóa nhầm dữ liệu đã nạp', 1;
        IF EXISTS (SELECT 1 FROM stage.stg_yellow_trips WHERE src_month <> @src_month)
            THROW 50003, N'Stage có dòng của tháng khác', 1;
        IF @expected_rows IS NOT NULL AND @rows_stage <> @expected_rows
            THROW 50004, N'Số dòng stage khác số dòng nguồn: lần nạp stage chưa đủ', 1;

        BEGIN TRANSACTION;

        -- Xóa tháng cũ: TRUNCATE đúng phân vùng của tháng (tức thì, ít log)
        SET @p = $PARTITION.pf_src_month(@src_month);
        SET @sql = N'TRUNCATE TABLE dds.fact_trip WITH (PARTITIONS (' + CAST(@p AS nvarchar(10)) + N'))';
        EXEC (@sql);
        DELETE FROM dds.reject_trip WHERE src_month = @src_month;

        -- Dòng bị loại (cùng điều kiện và thứ tự lý do với dds.v_reject_trip của DuckDB)
        INSERT dds.reject_trip (VendorID, tpep_pickup_datetime, tpep_dropoff_datetime, passenger_count, trip_distance,
               RatecodeID, store_and_fwd_flag, PULocationID, DOLocationID, payment_type, fare_amount, extra, mta_tax,
               tip_amount, tolls_amount, improvement_surcharge, total_amount, congestion_surcharge, Airport_fee,
               cbd_congestion_fee, src_month, reject_reason)
        SELECT s.VendorID, s.tpep_pickup_datetime, s.tpep_dropoff_datetime, s.passenger_count, s.trip_distance,
               s.RatecodeID, s.store_and_fwd_flag, s.PULocationID, s.DOLocationID, s.payment_type, s.fare_amount, s.extra, s.mta_tax,
               s.tip_amount, s.tolls_amount, s.improvement_surcharge, s.total_amount, s.congestion_surcharge, s.Airport_fee,
               s.cbd_congestion_fee, s.src_month,
               CASE WHEN s.tpep_pickup_datetime < '2024-01-01' OR s.tpep_pickup_datetime >= '2026-01-01' THEN N'ngoài 2024-2025'
                    WHEN s.tpep_dropoff_datetime < s.tpep_pickup_datetime THEN N'trả trước đón'
                    WHEN s.total_amount < 0 THEN N'tổng tiền âm'
                    WHEN s.payment_type = 6 THEN N'chuyến hủy'
                    ELSE N'cước <= 0 (không phải Flex Fare) hoặc thiếu giá trị' END
        FROM stage.stg_yellow_trips AS s
        WHERE s.src_month = @src_month
          AND CASE WHEN s.tpep_pickup_datetime >= '2024-01-01' AND s.tpep_pickup_datetime < '2026-01-01'
                    AND s.tpep_dropoff_datetime >= s.tpep_pickup_datetime AND s.total_amount >= 0
                    AND ISNULL(s.payment_type, -1) <> 6 AND (s.fare_amount > 0 OR s.payment_type = 0)
                   THEN 1 ELSE 0 END = 0
        OPTION (MAXDOP 1);   -- tránh deadlock "communication buffer resources" của kế hoạch song song (lỗi 1205)
        SET @rows_rej = @@ROWCOUNT;

        -- Fact: cùng logic LOAD_SQL của run_dds.py (khóa mồ côi và giá trị thiếu thành khóa Unknown)
        INSERT dds.fact_trip WITH (TABLOCK)
              (pickup_date_key, pickup_time_key, dropoff_date_key, dropoff_time_key, pu_location_key, do_location_key,
               vendor_key, ratecode_key, payment_key, passenger_group_key, distance_band_key, trip_flag_key,
               pickup_ts, dropoff_ts, src_month, trip_count, passenger_count, trip_distance, duration_sec,
               fare_amount, extra, mta_tax, tip_amount, tolls_amount, improvement_surcharge, congestion_surcharge,
               airport_fee, cbd_congestion_fee, total_amount)
        SELECT YEAR(f.tpep_pickup_datetime) * 10000 + MONTH(f.tpep_pickup_datetime) * 100 + DAY(f.tpep_pickup_datetime),
               DATEPART(HOUR, f.tpep_pickup_datetime) * 60 + DATEPART(MINUTE, f.tpep_pickup_datetime),
               ISNULL(dd.date_key, -1),
               DATEPART(HOUR, f.tpep_dropoff_datetime) * 60 + DATEPART(MINUTE, f.tpep_dropoff_datetime),
               ISNULL(pu.location_key, -1), ISNULL(dl.location_key, -1),
               ISNULL(v.vendor_key, -1),
               CASE WHEN f.RatecodeID IN (1, 2, 3, 4, 5, 6) THEN f.RatecodeID ELSE 99 END,
               CASE WHEN f.payment_type IN (0, 1, 2, 3, 4) THEN f.payment_type WHEN f.payment_type IS NULL THEN 5 ELSE 9 END,
               CASE WHEN f.passenger_count = 1 THEN 1 WHEN f.passenger_count BETWEEN 2 AND 4 THEN 2
                    WHEN f.passenger_count >= 5 THEN 3 ELSE 4 END,
               CASE WHEN f.dist_ok = 0 THEN 7 WHEN f.trip_distance <= 1 THEN 1 WHEN f.trip_distance <= 3 THEN 2
                    WHEN f.trip_distance <= 5 THEN 3 WHEN f.trip_distance <= 10 THEN 4
                    WHEN f.trip_distance <= 20 THEN 5 ELSE 6 END,
               tf.trip_flag_key,
               f.tpep_pickup_datetime, f.tpep_dropoff_datetime, f.src_month, 1,
               f.passenger_count, f.trip_distance, CAST(a.dur AS int),
               CAST(f.fare_amount AS decimal(12, 2)), CAST(f.extra AS decimal(12, 2)), CAST(f.mta_tax AS decimal(12, 2)),
               CAST(f.tip_amount AS decimal(12, 2)), CAST(f.tolls_amount AS decimal(12, 2)),
               CAST(f.improvement_surcharge AS decimal(12, 2)), CAST(f.congestion_surcharge AS decimal(12, 2)),
               CAST(f.Airport_fee AS decimal(12, 2)), CAST(f.cbd_congestion_fee AS decimal(12, 2)),
               CAST(f.total_amount AS decimal(12, 2))
        FROM stage.v_yellow_clean AS f
        CROSS APPLY (SELECT DATEDIFF_BIG(SECOND, f.tpep_pickup_datetime, f.tpep_dropoff_datetime) AS dur) AS a
        CROSS APPLY (SELECT CASE WHEN f.dist_ok = 1 AND f.VendorID <> 7 AND a.dur BETWEEN 60 AND 10800 THEN 1 ELSE 0 END AS speed_ok,
                            CASE WHEN f.store_and_fwd_flag COLLATE Latin1_General_100_BIN2 IN ('Y', 'N')
                                 THEN f.store_and_fwd_flag ELSE 'Unknown' END AS sf_clean) AS b
        LEFT JOIN dds.dim_date dd     ON dd.date_key = YEAR(f.tpep_dropoff_datetime) * 10000 + MONTH(f.tpep_dropoff_datetime) * 100 + DAY(f.tpep_dropoff_datetime)
        LEFT JOIN dds.dim_location pu ON pu.location_key = f.PULocationID
        LEFT JOIN dds.dim_location dl ON dl.location_key = f.DOLocationID
        LEFT JOIN dds.dim_vendor v    ON v.vendor_key = f.VendorID
        JOIN dds.dim_trip_flag tf     ON tf.fare_ok = f.fare_ok AND tf.dist_ok = f.dist_ok AND tf.speed_ok = b.speed_ok
                                     AND tf.passenger_known = f.passenger_known AND tf.store_and_fwd = b.sf_clean
        WHERE f.src_month = @src_month
        OPTION (MAXDOP 1);   -- tránh deadlock song song (lỗi 1205); đo thời gian rồi mới thử MAXDOP 2 hoặc 4
        SET @rows_loaded = @@ROWCOUNT;

        -- Đối chiếu: mọi dòng stage phải thành fact hoặc dòng bị loại; lệch thì ROLLBACK (nhờ CATCH bên dưới)
        IF @rows_stage <> @rows_loaded + @rows_rej
            THROW 50005, N'rows_stage khác rows_loaded + rows_rejected: có dòng bị rơi khi nối chiều', 1;

        COMMIT TRANSACTION;

        UPDATE dds.etl_run_log
           SET status = 'OK', rows_stage = @rows_stage, rows_loaded = @rows_loaded, rows_rejected = @rows_rej,
               seconds = DATEDIFF_BIG(MILLISECOND, @t0, SYSDATETIME()) / 1000.0, finished_at = SYSDATETIME(), message = NULL
         WHERE run_id = @run_id;
        UPDATE etl.metadata SET lset = cet, last_src_month = @src_month WHERE source_name = 'yellow_taxi';   -- lset <- cet sau khi nạp xong
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        DECLARE @msg nvarchar(4000) = CONCAT(N'[', ERROR_NUMBER(), N'] ', ERROR_MESSAGE());
        UPDATE dds.etl_run_log SET status = 'FAILED', rows_stage = @rows_stage, finished_at = SYSDATETIME(), message = @msg
         WHERE run_id = @run_id;
        THROW;
    END CATCH
END
GO

-- ---------------------------------------------------------------- 4. ghi lỗi từ Event Handler (lỗi xảy ra ở Data Flow, trước khi vào transform)
CREATE OR ALTER PROCEDURE dds.usp_run_fail @run_id int, @message nvarchar(4000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE dds.etl_run_log SET status = 'FAILED', finished_at = SYSDATETIME(), message = @message
     WHERE run_id = @run_id AND status = 'STARTED';
END
GO

-- ---------------------------------------------------------------- 5. danh sách tháng còn phải nạp (cho Master package)
CREATE OR ALTER PROCEDURE dds.usp_months_to_load @max_months int = 0      -- 0 = tất cả tháng còn thiếu; n > 0 = chỉ n tháng đầu (để thử Master)
AS
BEGIN
    SET NOCOUNT ON;
    WITH dg (n) AS (SELECT n FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) v (n)),
         m (src_month) AS (SELECT CONVERT(char(7), DATEADD(MONTH, a.n + 10 * b.n, CAST('2024-01-01' AS date)), 120)
                           FROM dg a CROSS JOIN dg b WHERE a.n + 10 * b.n < 24)
    SELECT TOP (CASE WHEN @max_months > 0 THEN @max_months ELSE 24 END) m.src_month
    FROM m
    WHERE NOT EXISTS (SELECT 1 FROM (SELECT TOP (1) status FROM dds.etl_run_log l WHERE l.src_month = m.src_month ORDER BY l.run_id DESC) x
                      WHERE x.status = 'OK')
    ORDER BY m.src_month;
END
GO

SELECT name AS thu_tuc FROM sys.procedures WHERE schema_id IN (SCHEMA_ID(N'dds'), SCHEMA_ID(N'stage')) ORDER BY name;
GO
