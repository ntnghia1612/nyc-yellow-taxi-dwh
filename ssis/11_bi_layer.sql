-- BƯỚC 7a - Lớp BI trên DDS SQL Server: 21 bảng bi.a01_* ... bi.a14_* (14 nhóm) trả lời Cơ bản 1-8 và Nâng cao 1-5.
-- Chuyển từ analysis_tlc.sql (DuckDB, đọc profile.v_yellow_clean) sang T-SQL đọc dds.fact_trip + các chiều.
-- Chạy sau khi cổng 6 đạt. Tạo view bi.v_trip và thủ tục bi.usp_refresh_bi (dựng lại cả 21 bảng; SSIS gọi thủ tục này ở package RefreshBI).
-- Quy ước giữ nguyên: số chuyến đếm mọi dòng giữ lại; doanh thu chỉ tính fare_ok; quãng đường chỉ tính dist_ok;
--   tốc độ: speed_ok (dist_ok, VendorID <> 7, thời lượng 60 đến 10800 giây).
-- Khác biệt đã biết so với DuckDB: 2 chuyến có payment_type gốc = 5 mang khóa 9 trong DDS (thiết kế của dim_payment_type),
--   nên ở bi.a03 chúng nằm ở nhãn '9 Other' thay vì '5 Unknown'. Tổng số chuyến không đổi.
SET NOCOUNT ON;
USE DW_TLC;
GO
IF SCHEMA_ID(N'bi') IS NULL EXEC (N'CREATE SCHEMA bi');
GO

CREATE OR ALTER VIEW bi.v_trip AS
SELECT f.vendor_key                         AS VendorID,
       f.pickup_ts                          AS pu_ts,
       f.dropoff_ts                         AS do_ts,
       CAST(f.pickup_ts AS date)            AS d,
       dd.[year]                            AS yr,
       dd.month_num                         AS mth,
       f.pickup_time_key / 60               AS hr,
       dd.dow_num                           AS dow,              -- 0 = Chủ nhật (giống dayofweek của DuckDB)
       f.passenger_count, f.trip_distance, f.duration_sec AS dur,
       f.fare_amount, f.extra, f.mta_tax, f.tip_amount, f.tolls_amount, f.improvement_surcharge,
       f.congestion_surcharge, f.airport_fee AS Airport_fee, f.cbd_congestion_fee, f.total_amount,
       f.pu_location_key AS PULocationID, f.do_location_key AS DOLocationID, f.payment_key,
       tf.fare_ok, tf.dist_ok, tf.speed_ok, tf.passenger_known,
       lp.borough_group AS pu_borough, ld.borough_group AS do_borough,
       lp.zone AS pu_zone, ld.zone AS do_zone,
       CASE f.ratecode_key WHEN 1 THEN N'1 Standard' WHEN 2 THEN N'2 JFK' WHEN 3 THEN N'3 Newark'
            WHEN 4 THEN N'4 Nassau/Westchester' WHEN 5 THEN N'5 Negotiated' WHEN 6 THEN N'6 Group ride'
            ELSE N'99 Unknown' END AS ratecode,
       CASE f.payment_key WHEN 0 THEN N'0 Flex Fare' WHEN 1 THEN N'1 Credit card' WHEN 2 THEN N'2 Cash'
            WHEN 3 THEN N'3 No charge' WHEN 4 THEN N'4 Dispute' WHEN 5 THEN N'5 Unknown'
            ELSE N'9 Other' END AS payment,
       CASE f.passenger_group_key WHEN 1 THEN N'1 Solo' WHEN 2 THEN N'2 Nhóm 2-4' WHEN 3 THEN N'3 Nhóm >=5'
            ELSE N'4 Không rõ' END AS passenger_group,
       CASE f.distance_band_key WHEN 1 THEN N'1 0-1 mi' WHEN 2 THEN N'2 1-3 mi' WHEN 3 THEN N'3 3-5 mi'
            WHEN 4 THEN N'4 5-10 mi' WHEN 5 THEN N'5 10-20 mi' WHEN 6 THEN N'6 >20 mi'
            ELSE N'7 Lỗi đồng hồ' END AS distance_band
FROM dds.fact_trip AS f
JOIN dds.dim_date      AS dd ON dd.date_key     = f.pickup_date_key
JOIN dds.dim_trip_flag AS tf ON tf.trip_flag_key = f.trip_flag_key
JOIN dds.dim_location  AS lp ON lp.location_key = f.pu_location_key
JOIN dds.dim_location  AS ld ON ld.location_key = f.do_location_key;
GO

CREATE OR ALTER PROCEDURE bi.usp_refresh_bi
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t0 datetime2 = SYSDATETIME(), @msg nvarchar(200);

    DROP TABLE IF EXISTS bi.a01_day;
    SELECT d, COUNT_BIG(*) AS trips, SUM(CAST(passenger_count AS bigint)) AS passengers
    INTO bi.a01_day FROM bi.v_trip GROUP BY d
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a01_day: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (1/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a01_month;
    SELECT yr, mth, COUNT_BIG(*) AS trips, SUM(CAST(passenger_count AS bigint)) AS passengers, COUNT(DISTINCT d) AS days
    INTO bi.a01_month FROM bi.v_trip GROUP BY yr, mth
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a01_month: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (2/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a01_year;
    SELECT yr, COUNT_BIG(*) AS trips, SUM(CAST(passenger_count AS bigint)) AS passengers
    INTO bi.a01_year FROM bi.v_trip GROUP BY yr
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a01_year: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (3/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a02_vendor_day;
    SELECT d, pu_borough AS borough, CASE VendorID WHEN 1 THEN N'CMT' ELSE N'VTS' END AS vendor, COUNT_BIG(*) AS trips, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd
    INTO bi.a02_vendor_day FROM bi.v_trip WHERE VendorID IN (1, 2) GROUP BY d, pu_borough, CASE VendorID WHEN 1 THEN N'CMT' ELSE N'VTS' END
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a02_vendor_day: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (4/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a02_vendor_hour;
    SELECT hr, pu_borough AS borough, CASE VendorID WHEN 1 THEN N'CMT' ELSE N'VTS' END AS vendor, COUNT_BIG(*) AS trips, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd
    INTO bi.a02_vendor_hour FROM bi.v_trip WHERE VendorID IN (1, 2) GROUP BY hr, pu_borough, CASE VendorID WHEN 1 THEN N'CMT' ELSE N'VTS' END
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a02_vendor_hour: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (5/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a02_vendor_month;
    SELECT yr, mth, pu_borough AS borough, CASE VendorID WHEN 1 THEN N'CMT' ELSE N'VTS' END AS vendor, COUNT_BIG(*) AS trips, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd
    INTO bi.a02_vendor_month FROM bi.v_trip WHERE VendorID IN (1, 2) GROUP BY yr, mth, pu_borough, CASE VendorID WHEN 1 THEN N'CMT' ELSE N'VTS' END
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a02_vendor_month: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (6/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a02_vendor_year;
    SELECT yr, pu_borough AS borough, CASE VendorID WHEN 1 THEN N'CMT' ELSE N'VTS' END AS vendor, COUNT_BIG(*) AS trips, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd
    INTO bi.a02_vendor_year FROM bi.v_trip WHERE VendorID IN (1, 2) GROUP BY yr, pu_borough, CASE VendorID WHEN 1 THEN N'CMT' ELSE N'VTS' END
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a02_vendor_year: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (7/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a03_payment_borough_month;
    SELECT yr, mth, pu_borough AS borough, payment, COUNT_BIG(*) AS trips
    INTO bi.a03_payment_borough_month FROM bi.v_trip GROUP BY yr, mth, pu_borough, payment
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a03_payment_borough_month: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (8/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a04_events;
    SELECT hr, dow, yr, mth, SUM(pickups) AS pickups, SUM(dropoffs) AS dropoffs
    INTO bi.a04_events
    FROM (SELECT f.pickup_time_key / 60 AS hr, dd.dow_num AS dow, dd.[year] AS yr, dd.month_num AS mth,
                 COUNT_BIG(*) AS pickups, CAST(0 AS bigint) AS dropoffs
          FROM dds.fact_trip AS f JOIN dds.dim_date AS dd ON dd.date_key = f.pickup_date_key
          WHERE f.pickup_ts >= '2024-01-01' AND f.pickup_ts < '2026-01-01'
          GROUP BY f.pickup_time_key / 60, dd.dow_num, dd.[year], dd.month_num
          UNION ALL
          SELECT f.dropoff_time_key / 60, dd.dow_num, dd.[year], dd.month_num, CAST(0 AS bigint), COUNT_BIG(*)
          FROM dds.fact_trip AS f JOIN dds.dim_date AS dd ON dd.date_key = f.dropoff_date_key
          WHERE f.dropoff_ts >= '2024-01-01' AND f.dropoff_ts < '2026-01-01'
          GROUP BY f.dropoff_time_key / 60, dd.dow_num, dd.[year], dd.month_num) AS ev
    GROUP BY hr, dow, yr, mth
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a04_events: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (9/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a05_group_rate_distance;
    SELECT passenger_group, ratecode, distance_band, COUNT_BIG(*) AS trips
    INTO bi.a05_group_rate_distance FROM bi.v_trip GROUP BY passenger_group, ratecode, distance_band
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a05_group_rate_distance: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (10/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a06_borough_kpi;
    SELECT pu_borough AS borough, COUNT_BIG(*) AS trips, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd,
           ROUND(AVG(CASE WHEN fare_ok = 1 THEN total_amount END), 2) AS avg_total_usd,
           ROUND(AVG(CASE WHEN dist_ok = 1 THEN trip_distance END), 2) AS avg_distance_mi,
           ROUND(SUM(CASE WHEN speed_ok = 1 THEN trip_distance END) / NULLIF(SUM(CASE WHEN speed_ok = 1 THEN dur / 3600.0 END), 0), 2) AS avg_speed_mph
    INTO bi.a06_borough_kpi FROM bi.v_trip GROUP BY pu_borough
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a06_borough_kpi: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (11/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a06_borough_month;
    SELECT yr, mth, pu_borough AS borough, COUNT_BIG(*) AS trips, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd,
           ROUND(AVG(CASE WHEN fare_ok = 1 THEN total_amount END), 2) AS avg_total_usd
    INTO bi.a06_borough_month FROM bi.v_trip GROUP BY yr, mth, pu_borough
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a06_borough_month: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (12/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a07_top_routes;
    SELECT TOP (50) pu_zone, pu_borough, do_zone, do_borough, COUNT_BIG(*) AS trips, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd,
           ROUND(AVG(CASE WHEN dist_ok = 1 THEN trip_distance END), 2) AS avg_distance_mi
    INTO bi.a07_top_routes FROM bi.v_trip WHERE pu_zone IS NOT NULL AND do_zone IS NOT NULL
    GROUP BY pu_zone, pu_borough, do_zone, do_borough ORDER BY COUNT_BIG(*) DESC
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a07_top_routes: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (13/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a07_top_routes_by_borough;
    SELECT pu_borough, pu_zone, do_zone, trips, revenue_usd, rk
    INTO bi.a07_top_routes_by_borough
    FROM (SELECT pu_borough, pu_zone, do_zone, COUNT_BIG(*) AS trips, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd,
                 ROW_NUMBER() OVER (PARTITION BY pu_borough ORDER BY COUNT_BIG(*) DESC) AS rk
          FROM bi.v_trip WHERE pu_zone IS NOT NULL AND do_zone IS NOT NULL
          GROUP BY pu_borough, pu_zone, do_zone) AS x
    WHERE rk <= 10
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a07_top_routes_by_borough: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (14/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a08_revenue_components;
    SELECT yr, pu_borough AS borough, COUNT_BIG(CASE WHEN fare_ok = 1 THEN 1 END) AS trips,
           ROUND(SUM(CASE WHEN fare_ok = 1 THEN fare_amount END), 0) AS fare, ROUND(SUM(CASE WHEN fare_ok = 1 THEN extra END), 0) AS extra, ROUND(SUM(CASE WHEN fare_ok = 1 THEN mta_tax END), 0) AS mta_tax, ROUND(SUM(CASE WHEN fare_ok = 1 THEN tip_amount END), 0) AS tip,
           ROUND(SUM(CASE WHEN fare_ok = 1 THEN tolls_amount END), 0) AS tolls, ROUND(SUM(CASE WHEN fare_ok = 1 THEN improvement_surcharge END), 0) AS improvement,
           ROUND(SUM(CASE WHEN fare_ok = 1 THEN congestion_surcharge END), 0) AS congestion, ROUND(SUM(CASE WHEN fare_ok = 1 THEN Airport_fee END), 0) AS airport,
           ROUND(SUM(CASE WHEN fare_ok = 1 THEN cbd_congestion_fee END), 0) AS cbd, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS total
    INTO bi.a08_revenue_components FROM bi.v_trip GROUP BY yr, pu_borough
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a08_revenue_components: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (15/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a09_ratecode_tip_speed;
    SELECT ratecode, COUNT_BIG(*) AS trips,
           ROUND(100.0 * COUNT_BIG(CASE WHEN payment_key = 1 THEN 1 END) / COUNT_BIG(*), 2) AS pct_card,
           ROUND(100.0 * SUM(CASE WHEN payment_key = 1 AND fare_ok = 1 THEN tip_amount END)
                 / NULLIF(SUM(CASE WHEN payment_key = 1 AND fare_ok = 1 THEN fare_amount END), 0), 2) AS tip_pct_of_fare,
           ROUND(SUM(CASE WHEN speed_ok = 1 THEN trip_distance END) / NULLIF(SUM(CASE WHEN speed_ok = 1 THEN dur / 3600.0 END), 0), 2) AS avg_speed_mph,
           ROUND(AVG(CASE WHEN VendorID <> 7 AND dur BETWEEN 60 AND 10800 THEN dur / 60.0 END), 1) AS avg_minutes
    INTO bi.a09_ratecode_tip_speed FROM bi.v_trip GROUP BY ratecode
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a09_ratecode_tip_speed: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (16/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a10_month_components;
    SELECT yr, mth, COUNT_BIG(*) AS trips, COUNT_BIG(CASE WHEN fare_ok = 1 THEN 1 END) AS trips_fare,
           COUNT(DISTINCT d) AS days, COUNT(DISTINCT CASE WHEN dow IN (0, 6) THEN d END) AS weekend_days,
           ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd,
           ROUND(AVG(CASE WHEN fare_ok = 1 THEN fare_amount END), 3) AS fare_pt, ROUND(AVG(CASE WHEN fare_ok = 1 THEN extra END), 3) AS extra_pt, ROUND(AVG(CASE WHEN fare_ok = 1 THEN mta_tax END), 3) AS mta_tax_pt, ROUND(AVG(CASE WHEN fare_ok = 1 THEN tip_amount END), 3) AS tip_pt,
           ROUND(AVG(CASE WHEN fare_ok = 1 THEN tolls_amount END), 3) AS tolls_pt, ROUND(AVG(CASE WHEN fare_ok = 1 THEN improvement_surcharge END), 3) AS improvement_pt,
           ROUND(AVG(CASE WHEN fare_ok = 1 THEN congestion_surcharge END), 3) AS congestion_pt, ROUND(AVG(CASE WHEN fare_ok = 1 THEN Airport_fee END), 3) AS airport_pt,
           ROUND(AVG(CASE WHEN fare_ok = 1 THEN cbd_congestion_fee END), 3) AS cbd_pt, ROUND(AVG(CASE WHEN fare_ok = 1 THEN total_amount END), 3) AS total_pt,
           ROUND(AVG(CASE WHEN dist_ok = 1 THEN trip_distance END), 3) AS distance_pt,
           ROUND(SUM(CASE WHEN VendorID <> 7 AND dur BETWEEN 60 AND 10800 THEN dur / 60.0 END)
                 / NULLIF(COUNT_BIG(CASE WHEN VendorID <> 7 AND dur BETWEEN 60 AND 10800 THEN 1 END), 0), 2) AS minutes_pt
    INTO bi.a10_month_components FROM bi.v_trip GROUP BY yr, mth
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a10_month_components: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (17/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a11_month_mix;
    SELECT yr, mth, ratecode, pu_borough AS borough, COUNT_BIG(*) AS trips, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd
    INTO bi.a11_month_mix FROM bi.v_trip GROUP BY yr, mth, ratecode, pu_borough
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a11_month_mix: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (18/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a12_mom_yoy;
    SELECT yr, mth, trips, ROUND(revenue_usd, 0) AS revenue_usd,
           ROUND(100.0 * (CAST(trips AS float) / LAG(trips, 1) OVER (ORDER BY yr, mth) - 1), 2) AS trips_mom_pct,
           ROUND(100.0 * (CAST(revenue_usd AS float) / LAG(revenue_usd, 1) OVER (ORDER BY yr, mth) - 1), 2) AS revenue_mom_pct,
           ROUND(100.0 * (CAST(trips AS float) / LAG(trips, 12) OVER (ORDER BY yr, mth) - 1), 2) AS trips_yoy_pct,
           ROUND(100.0 * (CAST(revenue_usd AS float) / LAG(revenue_usd, 12) OVER (ORDER BY yr, mth) - 1), 2) AS revenue_yoy_pct
    INTO bi.a12_mom_yoy
    FROM (SELECT yr, mth, COUNT_BIG(*) AS trips, SUM(CASE WHEN fare_ok = 1 THEN total_amount END) AS revenue_usd
          FROM bi.v_trip GROUP BY yr, mth) AS m
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a12_mom_yoy: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (19/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a13_zone_volume;
    SELECT l.location_key AS LocationID, l.borough_raw AS Borough, l.zone AS Zone,
           ISNULL(p.pickups, 0) AS pickups, ISNULL(o.dropoffs, 0) AS dropoffs
    INTO bi.a13_zone_volume
    FROM dds.dim_location AS l
    LEFT JOIN (SELECT pu_location_key AS id, COUNT_BIG(*) AS pickups  FROM dds.fact_trip GROUP BY pu_location_key) AS p ON p.id = l.location_key
    LEFT JOIN (SELECT do_location_key AS id, COUNT_BIG(*) AS dropoffs FROM dds.fact_trip GROUP BY do_location_key) AS o ON o.id = l.location_key
    WHERE l.location_key <> -1
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a13_zone_volume: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (20/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
    DROP TABLE IF EXISTS bi.a14_borough_hour;
    SELECT pu_borough AS borough, hr, COUNT_BIG(*) AS trips, ROUND(SUM(CASE WHEN fare_ok = 1 THEN total_amount END), 0) AS revenue_usd,
           ROUND(AVG(CASE WHEN fare_ok = 1 THEN total_amount END), 2) AS avg_total_usd
    INTO bi.a14_borough_hour FROM bi.v_trip GROUP BY pu_borough, hr
    OPTION (MAXDOP 1);
    SET @msg = CONCAT(N'a14_borough_hour: xong sau ', DATEDIFF(SECOND, @t0, SYSDATETIME()), N' giây (21/21)');
    RAISERROR (@msg, 0, 1) WITH NOWAIT;
END
GO

-- Dựng lại toàn bộ lớp BI (khoảng 10 đến 25 phút với MAXDOP 1; tiến độ hiện ở tab Messages)
EXEC bi.usp_refresh_bi;
GO
SELECT s.name + N'.' + t.name AS bang, SUM(p.rows) AS so_dong
FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
WHERE s.name = N'bi' GROUP BY s.name, t.name ORDER BY 1;
GO
