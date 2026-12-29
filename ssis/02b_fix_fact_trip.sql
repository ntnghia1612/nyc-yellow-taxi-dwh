-- Sửa nhanh: tạo lại dds.fact_trip (đang RỖNG) với 24 phân vùng và clustered columnstore.
-- KHÔNG chạy lại 02_ddl_tsql.sql, vì file đó xóa và tạo lại 9 dim đã nạp ở 03.
-- Chạy xong, xem tab Messages: không được có dòng đỏ. Sau đó chạy lại 04_check_step2.sql (phải 0 dòng LECH).
USE DW_TLC;
GO
-- chẩn đoán trước khi sửa (chỉ để xem)
SELECT i.index_id, i.type_desc, i.name FROM sys.indexes i WHERE i.object_id = OBJECT_ID(N'dds.fact_trip');
SELECT COUNT_BIG(*) AS so_dong_fact FROM dds.fact_trip;
GO
IF (SELECT COUNT_BIG(*) FROM dds.fact_trip) = 0
BEGIN
    DROP TABLE dds.fact_trip;
    CREATE TABLE dds.fact_trip (
        pickup_date_key int NOT NULL, pickup_time_key smallint NOT NULL,
        dropoff_date_key int NOT NULL, dropoff_time_key smallint NOT NULL,
        pu_location_key smallint NOT NULL, do_location_key smallint NOT NULL,
        vendor_key smallint NOT NULL, ratecode_key smallint NOT NULL, payment_key smallint NOT NULL,
        passenger_group_key smallint NOT NULL, distance_band_key smallint NOT NULL, trip_flag_key smallint NOT NULL,
        pickup_ts datetime2(6) NOT NULL, dropoff_ts datetime2(6) NOT NULL,
        src_month char(7) NOT NULL,
        trip_count smallint NOT NULL CONSTRAINT df_fact_trip_count DEFAULT 1,
        passenger_count smallint NULL, trip_distance float NULL, duration_sec int NULL,
        fare_amount decimal(12, 2) NULL, extra decimal(12, 2) NULL, mta_tax decimal(12, 2) NULL,
        tip_amount decimal(12, 2) NULL, tolls_amount decimal(12, 2) NULL, improvement_surcharge decimal(12, 2) NULL,
        congestion_surcharge decimal(12, 2) NULL, airport_fee decimal(12, 2) NULL, cbd_congestion_fee decimal(12, 2) NULL,
        total_amount decimal(12, 2) NULL)
        ON ps_src_month (src_month);   -- bảng phải chia partition ngay khi tạo, nếu không columnstore báo lỗi 35316
    CREATE CLUSTERED COLUMNSTORE INDEX cci_fact_trip ON dds.fact_trip ON ps_src_month (src_month);
END
ELSE PRINT N'fact_trip đã có dữ liệu, không đụng vào. Gửi kết quả chẩn đoán cho tôi.';
GO
SELECT i.index_id, i.type_desc, i.name FROM sys.indexes i WHERE i.object_id = OBJECT_ID(N'dds.fact_trip');
SELECT COUNT_BIG(*) AS so_phan_vung FROM sys.partitions WHERE object_id = OBJECT_ID(N'dds.fact_trip') AND index_id = 1;
GO
