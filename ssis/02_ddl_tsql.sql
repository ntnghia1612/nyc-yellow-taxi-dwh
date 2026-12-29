-- BƯỚC 2a - DDL T-SQL cho kho DW_TLC: schema stage / dds / etl, 9 bảng chiều, fact_trip, nhật ký, bảng lỗi.
-- Chuyển từ run_dds.py (DuckDB). Chạy trong SSMS sau 01_env_check.sql. Chạy lại được:
--   * bảng chiều và bảng stage: xóa rồi tạo lại (không mất dữ liệu quan trọng)
--   * fact_trip, dds.etl_run_log, dds.reject_trip, etl.*: chỉ tạo nếu CHƯA có (KHÔNG xóa dữ liệu đã nạp)
-- Hai thiết kế khác DuckDB, có lý do:
--   (1) fact_trip chia partition theo src_month + clustered columnstore: nạp lại một tháng bằng TRUNCATE partition
--       (tức thì, ít log) thay vì DELETE hàng triệu dòng; columnstore nén mạnh.
--   (2) stage.stg_yellow_trips chỉ chứa THÁNG ĐANG NẠP (xóa rồi nạp lại mỗi tháng) để không phải giữ thêm ~90 triệu dòng thô.
--       Dòng bị loại được lưu bền vào dds.reject_trip (thay cho view dds.v_reject_trip của DuckDB).
SET NOCOUNT ON;
USE DW_TLC;
GO

-- ---------------------------------------------------------------- schema
IF SCHEMA_ID(N'stage') IS NULL EXEC (N'CREATE SCHEMA stage');
IF SCHEMA_ID(N'dds')   IS NULL EXEC (N'CREATE SCHEMA dds');
IF SCHEMA_ID(N'etl')   IS NULL EXEC (N'CREATE SCHEMA etl');
GO

-- ---------------------------------------------------------------- partition theo tháng nguồn (24 phân vùng)
-- RANGE RIGHT: '2024-01' vào phân vùng 1, '2024-02' vào phân vùng 2, ..., '2025-12' vào phân vùng 24.
-- Muốn thêm tháng sau 2025-12 phải SPLIT thêm ranh giới (xem README), nếu không tháng mới rơi chung phân vùng 24.
IF NOT EXISTS (SELECT 1 FROM sys.partition_functions WHERE name = N'pf_src_month')
    CREATE PARTITION FUNCTION pf_src_month (char(7)) AS RANGE RIGHT FOR VALUES (
        '2024-02', '2024-03', '2024-04', '2024-05', '2024-06', '2024-07', '2024-08', '2024-09', '2024-10', '2024-11', '2024-12',
        '2025-01', '2025-02', '2025-03', '2025-04', '2025-05', '2025-06', '2025-07', '2025-08', '2025-09', '2025-10', '2025-11', '2025-12');
IF NOT EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name = N'ps_src_month')
    CREATE PARTITION SCHEME ps_src_month AS PARTITION pf_src_month ALL TO ([PRIMARY]);
GO

-- ---------------------------------------------------------------- 9 bảng chiều (xóa và tạo lại)
DROP TABLE IF EXISTS dds.dim_date;
CREATE TABLE dds.dim_date (
    date_key      int          NOT NULL PRIMARY KEY,          -- yyyymmdd; -1 = Unknown
    full_date     date         NULL,
    dow_num       tinyint      NULL,                          -- 0 = Chủ nhật ... 6 = Thứ bảy (giống DuckDB dayofweek)
    day_name      varchar(10)  NOT NULL,
    is_weekend    bit          NULL,
    week_of_year  tinyint      NULL,                          -- tuần ISO (giống DuckDB weekofyear)
    month_num     tinyint      NULL,
    month_name    varchar(10)  NOT NULL,
    [quarter]     tinyint      NULL,
    [year]        smallint     NULL,
    year_month    varchar(10)  NOT NULL,                      -- 'yyyy-mm'
    is_holiday    bit          NOT NULL,
    holiday_name  nvarchar(50) NULL);

DROP TABLE IF EXISTS dds.dim_time;
CREATE TABLE dds.dim_time (
    time_key    smallint     NOT NULL PRIMARY KEY,            -- phút trong ngày 0..1439; -1 = Unknown
    hour_24     tinyint      NULL,
    [minute]    tinyint      NULL,
    hour_label  varchar(10)  NOT NULL,
    day_part    nvarchar(10) NOT NULL);

DROP TABLE IF EXISTS dds.dim_location;
CREATE TABLE dds.dim_location (
    location_key   smallint      NOT NULL PRIMARY KEY,        -- LocationID; -1 = Unknown
    zone           nvarchar(100) NULL,
    borough_raw    nvarchar(50)  NULL,
    borough_group  nvarchar(20)  NOT NULL,
    service_zone   nvarchar(30)  NULL,
    is_airport     bit           NOT NULL,
    has_polygon    bit           NOT NULL);

DROP TABLE IF EXISTS dds.dim_vendor;
CREATE TABLE dds.dim_vendor (
    vendor_key   smallint      NOT NULL PRIMARY KEY,
    vendor_name  nvarchar(100) NOT NULL);

DROP TABLE IF EXISTS dds.dim_ratecode;
CREATE TABLE dds.dim_ratecode (
    ratecode_key    smallint     NOT NULL PRIMARY KEY,
    ratecode_name   nvarchar(50) NOT NULL,
    ratecode_group  nvarchar(30) NOT NULL);

DROP TABLE IF EXISTS dds.dim_payment_type;
CREATE TABLE dds.dim_payment_type (
    payment_key    smallint     NOT NULL PRIMARY KEY,
    payment_name   nvarchar(50) NOT NULL,
    payment_group  nvarchar(30) NOT NULL,
    tip_recorded   bit          NOT NULL);

DROP TABLE IF EXISTS dds.dim_passenger_group;
CREATE TABLE dds.dim_passenger_group (
    passenger_group_key  smallint     NOT NULL PRIMARY KEY,
    group_name           nvarchar(30) NOT NULL,
    min_passengers       smallint     NULL,
    max_passengers       smallint     NULL);

DROP TABLE IF EXISTS dds.dim_distance_band;
CREATE TABLE dds.dim_distance_band (
    distance_band_key  smallint     NOT NULL PRIMARY KEY,
    band_name          nvarchar(30) NOT NULL,
    lower_mi           smallint     NULL,
    upper_mi           smallint     NULL);

DROP TABLE IF EXISTS dds.dim_trip_flag;                       -- chiều rác: 2 x 2 x 2 x 2 x 3 = 48 dòng
CREATE TABLE dds.dim_trip_flag (
    trip_flag_key    smallint    NOT NULL PRIMARY KEY,
    fare_ok          bit         NOT NULL,
    dist_ok          bit         NOT NULL,
    speed_ok         bit         NOT NULL,
    passenger_known  bit         NOT NULL,
    store_and_fwd    varchar(10) NOT NULL);
GO

-- ---------------------------------------------------------------- fact_trip (chỉ tạo nếu chưa có)
-- Nếu bảng đã có nhưng thiếu columnstore (do lần tạo trước dở dang) và còn RỖNG thì bỏ đi tạo lại; có dữ liệu thì không đụng vào.
IF OBJECT_ID(N'dds.fact_trip', N'U') IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dds.fact_trip') AND type = 5)
   AND NOT EXISTS (SELECT 1 FROM dds.fact_trip)
    DROP TABLE dds.fact_trip;
GO
IF OBJECT_ID(N'dds.fact_trip', N'U') IS NULL
BEGIN
    CREATE TABLE dds.fact_trip (
        pickup_date_key      int      NOT NULL,
        pickup_time_key      smallint NOT NULL,
        dropoff_date_key     int      NOT NULL,
        dropoff_time_key     smallint NOT NULL,
        pu_location_key      smallint NOT NULL,
        do_location_key      smallint NOT NULL,
        vendor_key           smallint NOT NULL,
        ratecode_key         smallint NOT NULL,
        payment_key          smallint NOT NULL,
        passenger_group_key  smallint NOT NULL,
        distance_band_key    smallint NOT NULL,
        trip_flag_key        smallint NOT NULL,
        pickup_ts            datetime2(6) NOT NULL,
        dropoff_ts           datetime2(6) NOT NULL,
        src_month            char(7)  NOT NULL,                -- 'yyyy-mm', cột chia partition
        trip_count           smallint NOT NULL CONSTRAINT df_fact_trip_count DEFAULT 1,
        passenger_count      smallint NULL,
        trip_distance        float    NULL,                    -- dặm
        duration_sec         int      NULL,
        fare_amount          decimal(12, 2) NULL,
        extra                decimal(12, 2) NULL,
        mta_tax              decimal(12, 2) NULL,
        tip_amount           decimal(12, 2) NULL,
        tolls_amount         decimal(12, 2) NULL,
        improvement_surcharge decimal(12, 2) NULL,
        congestion_surcharge decimal(12, 2) NULL,
        airport_fee          decimal(12, 2) NULL,
        cbd_congestion_fee   decimal(12, 2) NULL,
        total_amount         decimal(12, 2) NULL)
        ON ps_src_month (src_month);                           -- bảng phải chia partition NGAY KHI TẠO, nếu không columnstore báo lỗi 35316
    CREATE CLUSTERED COLUMNSTORE INDEX cci_fact_trip ON dds.fact_trip ON ps_src_month (src_month);
END
GO

-- ---------------------------------------------------------------- nhật ký nạp, bảng lỗi, metadata (chỉ tạo nếu chưa có)
IF OBJECT_ID(N'dds.etl_run_log', N'U') IS NULL
    CREATE TABLE dds.etl_run_log (
        run_id         int IDENTITY(1, 1) NOT NULL PRIMARY KEY,
        package_name   nvarchar(100)  NULL,
        src_month      char(7)        NOT NULL,
        status         varchar(10)    NOT NULL,                -- STARTED | OK | FAILED
        rows_stage     bigint         NULL,                    -- số dòng đọc vào stage
        rows_loaded    bigint         NULL,                    -- số dòng vào fact_trip
        rows_rejected  bigint         NULL,                    -- số dòng vào dds.reject_trip
        seconds        float          NULL,
        started_at     datetime2(0)   NOT NULL CONSTRAINT df_run_log_started DEFAULT SYSDATETIME(),
        finished_at    datetime2(0)   NULL,
        message        nvarchar(4000) NULL);
GO

-- Dòng bị loại theo quy tắc nghiệp vụ (cùng cột với stage + lý do); điền bởi stored procedure ở bước 4
IF OBJECT_ID(N'dds.reject_trip', N'U') IS NULL
BEGIN
    CREATE TABLE dds.reject_trip (
        VendorID bigint NULL, tpep_pickup_datetime datetime2(6) NULL, tpep_dropoff_datetime datetime2(6) NULL,
        passenger_count bigint NULL, trip_distance float NULL, RatecodeID bigint NULL, store_and_fwd_flag varchar(10) NULL,
        PULocationID int NULL, DOLocationID int NULL, payment_type bigint NULL,
        fare_amount float NULL, extra float NULL, mta_tax float NULL, tip_amount float NULL, tolls_amount float NULL,
        improvement_surcharge float NULL, total_amount float NULL, congestion_surcharge float NULL,
        Airport_fee float NULL, cbd_congestion_fee float NULL,
        src_month char(7) NOT NULL, reject_reason nvarchar(100) NOT NULL);
    CREATE CLUSTERED COLUMNSTORE INDEX cci_reject_trip ON dds.reject_trip;
END
GO

-- Dòng lỗi kỹ thuật (chuyển kiểu, cắt chuỗi) do Error Output của Data Flow chuyển sang
IF OBJECT_ID(N'etl.reject_row', N'U') IS NULL
    CREATE TABLE etl.reject_row (
        reject_id     bigint IDENTITY(1, 1) NOT NULL PRIMARY KEY,
        src_month     char(7)        NULL,
        package_name  nvarchar(100)  NULL,
        component     nvarchar(100)  NULL,
        error_code    int            NULL,
        error_column  int            NULL,
        error_desc    nvarchar(500)  NULL,
        rejected_at   datetime2(0)   NOT NULL CONSTRAINT df_reject_row_at DEFAULT SYSDATETIME());

-- Metadata nạp tăng dần theo mẫu seminar: lset = last extraction start time, cet = current extraction time.
-- Dữ liệu TLC chia theo tháng nên thêm last_src_month để biết tháng nào nạp xong gần nhất.
IF OBJECT_ID(N'etl.metadata', N'U') IS NULL
BEGIN
    CREATE TABLE etl.metadata (
        source_name     varchar(50)  NOT NULL PRIMARY KEY,
        lset            datetime2(0) NULL,
        cet             datetime2(0) NULL,
        last_src_month  char(7)      NULL);
    INSERT etl.metadata (source_name) VALUES ('yellow_taxi');
END
GO

-- ---------------------------------------------------------------- bảng stage (xóa và tạo lại: chỉ chứa THÁNG ĐANG NẠP)
DROP TABLE IF EXISTS stage.stg_yellow_trips;
CREATE TABLE stage.stg_yellow_trips (
    VendorID bigint NULL, tpep_pickup_datetime datetime2(6) NULL, tpep_dropoff_datetime datetime2(6) NULL,
    passenger_count bigint NULL, trip_distance float NULL, RatecodeID bigint NULL, store_and_fwd_flag varchar(10) NULL,
    PULocationID int NULL, DOLocationID int NULL, payment_type bigint NULL,
    fare_amount float NULL, extra float NULL, mta_tax float NULL, tip_amount float NULL, tolls_amount float NULL,
    improvement_surcharge float NULL, total_amount float NULL, congestion_surcharge float NULL,
    Airport_fee float NULL, cbd_congestion_fee float NULL,
    src_month char(7) NOT NULL);

-- Bảng tra khu vực (265 dòng): giữ nếu đã có để không phải nạp lại
IF OBJECT_ID(N'stage.taxi_zone_lookup', N'U') IS NULL
    CREATE TABLE stage.taxi_zone_lookup (
        LocationID    int           NOT NULL,
        Borough       nvarchar(50)  NULL,
        Zone          nvarchar(100) NULL,
        service_zone  nvarchar(30)  NULL);

-- Bảng thử kết nối của bước 1 (SSIS ghi 1 dòng vào đây để chứng minh nguồn đọc được và đích ghi được)
IF OBJECT_ID(N'etl.connect_test', N'U') IS NULL
    CREATE TABLE etl.connect_test (
        id int NOT NULL, msg varchar(50) NULL,       -- ODBC DuckDB trả chuỗi dạng non-Unicode (DT_STR) nên dùng varchar
        tested_at datetime2(0) NOT NULL CONSTRAINT df_connect_test_at DEFAULT SYSDATETIME());
GO

SELECT s.name + N'.' + t.name AS bang FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE s.name IN (N'stage', N'dds', N'etl') ORDER BY 1;
GO
