-- BƯỚC 7b - Kiểm tra lớp BI (bi.a01 ... bi.a14) so với kết quả DuckDB đã có (reports/bi_a*.csv, đã dùng cho bài giải).
-- Chạy sau 11_bi_layer.sql. Kết quả cùng dạng: nhom, phep_kiem, ky_vong, thuc_te, trang_thai; mọi dòng phải OK.
-- Bảng nhỏ (<= 30 dòng): so TỪNG DÒNG theo khóa; bảng lớn: so số dòng và tổng các cột số.
-- Dung sai: số chuyến, hành khách, ngày: chính xác; tiền làm tròn 0 chữ số: 1; tỷ lệ và trung bình làm tròn: 0,011 mỗi giá trị.
SET NOCOUNT ON;
USE DW_TLC;
GO
CREATE TABLE #r (nhom nvarchar(30), phep_kiem nvarchar(200), ky_vong nvarchar(50), thuc_te nvarchar(50), trang_thai varchar(10));
DECLARE @v TABLE (nhom nvarchar(30), phep_kiem nvarchar(200), ky_vong decimal(24, 3), thuc_te decimal(24, 3), tol decimal(24, 3));

-- a01_year: 2 dòng, so từng dòng
INSERT @v SELECT N'a01_year', N'số dòng', 2, COUNT_BIG(*), 0 FROM bi.a01_year;
INSERT @v SELECT N'a01_year', N'số dòng lệch theo từng dòng (kể cả thiếu một phía)', 0, COUNT_BIG(*), 0
FROM bi.a01_year AS t FULL JOIN (VALUES
  (2024, 40548366, 48599716),
  (2025, 47733248, 46937007)
) AS e(yr, trips, passengers) ON t.yr = e.yr
WHERE t.yr IS NULL OR e.yr IS NULL
   OR 
ABS(ISNULL(CAST(t.trips AS float), -999999) - ISNULL(CAST(e.trips AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.passengers AS float), -999999) - ISNULL(CAST(e.passengers AS float), -999999)) > 0;

-- a01_month: 24 dòng, so từng dòng
INSERT @v SELECT N'a01_month', N'số dòng', 24, COUNT_BIG(*), 0 FROM bi.a01_month;
INSERT @v SELECT N'a01_month', N'số dòng lệch theo từng dòng (kể cả thiếu một phía)', 0, COUNT_BIG(*), 0
FROM bi.a01_month AS t FULL JOIN (VALUES
  (2024, 1, 2928334, 3734472, 31),
  (2024, 2, 2970773, 3693055, 29),
  (2024, 3, 3537377, 4160754, 31),
  (2024, 4, 3469680, 4082397, 30),
  (2024, 5, 3673986, 4324595, 31),
  (2024, 6, 3489513, 4116170, 30),
  (2024, 7, 3025755, 3716292, 31),
  (2024, 8, 2925434, 3620791, 31),
  (2024, 9, 3575869, 4027057, 30),
  (2024, 10, 3771401, 4415066, 31),
  (2024, 11, 3583781, 4259698, 30),
  (2024, 12, 3596463, 4449369, 31),
  (2025, 1, 3411036, 3726074, 31),
  (2025, 2, 3521229, 3460217, 28),
  (2025, 3, 4075241, 4073054, 31),
  (2025, 4, 3896684, 4114461, 30),
  (2025, 5, 4477825, 4289292, 31),
  (2025, 6, 4247137, 3933704, 30),
  (2025, 7, 3821592, 3652610, 31),
  (2025, 8, 3485279, 3461905, 31),
  (2025, 9, 4171454, 3917982, 30),
  (2025, 10, 4318915, 4287588, 31),
  (2025, 11, 4052088, 4006615, 30),
  (2025, 12, 4254768, 4013505, 31)
) AS e(yr, mth, trips, passengers, days) ON t.yr = e.yr AND t.mth = e.mth
WHERE t.yr IS NULL OR e.yr IS NULL
   OR 
ABS(ISNULL(CAST(t.trips AS float), -999999) - ISNULL(CAST(e.trips AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.passengers AS float), -999999) - ISNULL(CAST(e.passengers AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.days AS float), -999999) - ISNULL(CAST(e.days AS float), -999999)) > 0;

-- a02_vendor_year: 24 dòng, so từng dòng
INSERT @v SELECT N'a02_vendor_year', N'số dòng', 24, COUNT_BIG(*), 0 FROM bi.a02_vendor_year;
INSERT @v SELECT N'a02_vendor_year', N'số dòng lệch theo từng dòng (kể cả thiếu một phía)', 0, COUNT_BIG(*), 0
FROM bi.a02_vendor_year AS t FULL JOIN (VALUES
  (2024, N'Bronx', N'CMT', 74697, 2867733),
  (2024, N'Bronx', N'VTS', 50569, 1641579),
  (2024, N'Brooklyn', N'CMT', 255254, 8241900),
  (2024, N'Brooklyn', N'VTS', 337962, 10727938),
  (2024, N'Khác', N'CMT', 69159, 2314273),
  (2024, N'Khác', N'VTS', 78486, 4272714),
  (2024, N'Manhattan', N'CMT', 8552306, 199813075),
  (2024, N'Manhattan', N'VTS', 27363178, 660913787),
  (2024, N'Queens', N'CMT', 757745, 49961881),
  (2024, N'Queens', N'VTS', 3005375, 221551155),
  (2024, N'Staten Island', N'CMT', 233, 12164),
  (2024, N'Staten Island', N'VTS', 1530, 72595),
  (2025, N'Bronx', N'CMT', 160867, 5861640),
  (2025, N'Bronx', N'VTS', 208770, 5361951),
  (2025, N'Brooklyn', N'CMT', 487283, 15452639),
  (2025, N'Brooklyn', N'VTS', 1242580, 31723917),
  (2025, N'Khác', N'CMT', 45685, 1668917),
  (2025, N'Khác', N'VTS', 60229, 3689265),
  (2025, N'Manhattan', N'CMT', 8105487, 195089093),
  (2025, N'Manhattan', N'VTS', 32462116, 765684871),
  (2025, N'Queens', N'CMT', 779985, 48325313),
  (2025, N'Queens', N'VTS', 3616569, 239840737),
  (2025, N'Staten Island', N'CMT', 494, 23485),
  (2025, N'Staten Island', N'VTS', 4050, 161277)
) AS e(yr, borough, vendor, trips, revenue_usd) ON t.yr = e.yr AND t.borough = e.borough AND t.vendor = e.vendor
WHERE t.yr IS NULL OR e.yr IS NULL
   OR 
ABS(ISNULL(CAST(t.trips AS float), -999999) - ISNULL(CAST(e.trips AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.revenue_usd AS float), -999999) - ISNULL(CAST(e.revenue_usd AS float), -999999)) > 1;

-- a06_borough_kpi: 6 dòng, so từng dòng
INSERT @v SELECT N'a06_borough_kpi', N'số dòng', 6, COUNT_BIG(*), 0 FROM bi.a06_borough_kpi;
INSERT @v SELECT N'a06_borough_kpi', N'số dòng lệch theo từng dòng (kể cả thiếu một phía)', 0, COUNT_BIG(*), 0
FROM bi.a06_borough_kpi AS t FULL JOIN (VALUES
  (N'Manhattan', 76998052, 1833629737, 24.35, 2.47, 10.11),
  (N'Queens', 8195066, 562032652, 69.44, 11.94, 19.91),
  (N'Brooklyn', 2329995, 66351395, 30.97, 5.59, 12.13),
  (N'Bronx', 497354, 15806827, 32.94, 7.3, 13.54),
  (N'Khác', 254806, 12019680, 47.23, 4.12, 14.27),
  (N'Staten Island', 6341, 271104, 47.45, 9.78, 22.09)
) AS e(borough, trips, revenue_usd, avg_total_usd, avg_distance_mi, avg_speed_mph) ON t.borough = e.borough
WHERE t.borough IS NULL OR e.borough IS NULL
   OR 
ABS(ISNULL(CAST(t.trips AS float), -999999) - ISNULL(CAST(e.trips AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.revenue_usd AS float), -999999) - ISNULL(CAST(e.revenue_usd AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.avg_total_usd AS float), -999999) - ISNULL(CAST(e.avg_total_usd AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.avg_distance_mi AS float), -999999) - ISNULL(CAST(e.avg_distance_mi AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.avg_speed_mph AS float), -999999) - ISNULL(CAST(e.avg_speed_mph AS float), -999999)) > 0.011;

-- a08_revenue_components: 12 dòng, so từng dòng
INSERT @v SELECT N'a08_revenue_components', N'số dòng', 12, COUNT_BIG(*), 0 FROM bi.a08_revenue_components;
INSERT @v SELECT N'a08_revenue_components', N'số dòng lệch theo từng dòng (kể cả thiếu một phía)', 0, COUNT_BIG(*), 0
FROM bi.a08_revenue_components AS t FULL JOIN (VALUES
  (2024, N'Bronx', 124839, 4070266, 10040, 61104, 46461, 204792, 87863, 5323, 107, NULL, 4510602),
  (2024, N'Brooklyn', 589513, 16699599, 124230, 287970, 683538, 374578, 464064, 118248, 541, NULL, 18973513),
  (2024, N'Khác', 148638, 5206704, 245929, 61683, 709786, 154929, 147129, 237773, 5735, NULL, 6636610),
  (2024, N'Manhattan', 35794080, 581740347, 45419743, 17754038, 102795891, 8699123, 35698248, 78715960, 5007, 0, 860742859),
  (2024, N'Queens', 3761048, 199384045, 11863802, 1810908, 31882405, 14060149, 3716457, 4916534, 5611671, 0, 271518122),
  (2024, N'Staten Island', 1729, 62896, 218, 553, 3533, 15372, 1705, 158, 12, NULL, 85213),
  (2025, N'Bronx', 354985, 10189450, 10508, 176059, 60888, 439339, 234986, 6360, 135, 18203, 11296225),
  (2025, N'Brooklyn', 1552656, 41905405, 143528, 766806, 873163, 913730, 1250248, 129733, 421, 246084, 47377882),
  (2025, N'Khác', 105872, 4258172, 182728, 40879, 567862, 137178, 105353, 157116, 2326, 37064, 5383069),
  (2025, N'Manhattan', 39500303, 652693691, 45895653, 19599661, 104679091, 8875780, 39246300, 77628129, 23646, 23503677, 972886878),
  (2025, N'Queens', 4332432, 216367222, 11363189, 2043815, 32268416, 13822051, 4209854, 4670705, 5652725, 1226782, 290514530),
  (2025, N'Staten Island', 3984, 143775, 216, 1610, 4893, 27483, 3919, 158, 4, 371, 185891)
) AS e(yr, borough, trips, fare, extra, mta_tax, tip, tolls, improvement, congestion, airport, cbd, total) ON t.yr = e.yr AND t.borough = e.borough
WHERE t.yr IS NULL OR e.yr IS NULL
   OR 
ABS(ISNULL(CAST(t.trips AS float), -999999) - ISNULL(CAST(e.trips AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.fare AS float), -999999) - ISNULL(CAST(e.fare AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.extra AS float), -999999) - ISNULL(CAST(e.extra AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.mta_tax AS float), -999999) - ISNULL(CAST(e.mta_tax AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.tip AS float), -999999) - ISNULL(CAST(e.tip AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.tolls AS float), -999999) - ISNULL(CAST(e.tolls AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.improvement AS float), -999999) - ISNULL(CAST(e.improvement AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.congestion AS float), -999999) - ISNULL(CAST(e.congestion AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.airport AS float), -999999) - ISNULL(CAST(e.airport AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.cbd AS float), -999999) - ISNULL(CAST(e.cbd AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.total AS float), -999999) - ISNULL(CAST(e.total AS float), -999999)) > 1;

-- a09_ratecode_tip_speed: 7 dòng, so từng dòng
INSERT @v SELECT N'a09_ratecode_tip_speed', N'số dòng', 7, COUNT_BIG(*), 0 FROM bi.a09_ratecode_tip_speed;
INSERT @v SELECT N'a09_ratecode_tip_speed', N'số dòng lệch theo từng dòng (kể cả thiếu một phía)', 0, COUNT_BIG(*), 0
FROM bi.a09_ratecode_tip_speed AS t FULL JOIN (VALUES
  (N'1 Standard', 67680939, 84.38, 23.7, 10.78, 14.8),
  (N'2 JFK', 2609423, 82.41, 20.03, 20.52, 52.6),
  (N'3 Newark', 256381, 74.12, 19.39, 24.29, 38.5),
  (N'4 Nassau/Westchester', 205538, 74.87, 15.02, 28.69, 43.3),
  (N'5 Negotiated', 728768, 86.48, 14.94, 20.21, 30.7),
  (N'6 Group ride', 109, 6.42, 267.07, 9.05, 9.5),
  (N'99 Unknown', 16800456, 7.54, 0, 11.8, 20.4)
) AS e(ratecode, trips, pct_card, tip_pct_of_fare, avg_speed_mph, avg_minutes) ON t.ratecode = e.ratecode
WHERE t.ratecode IS NULL OR e.ratecode IS NULL
   OR 
ABS(ISNULL(CAST(t.trips AS float), -999999) - ISNULL(CAST(e.trips AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.pct_card AS float), -999999) - ISNULL(CAST(e.pct_card AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.tip_pct_of_fare AS float), -999999) - ISNULL(CAST(e.tip_pct_of_fare AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.avg_speed_mph AS float), -999999) - ISNULL(CAST(e.avg_speed_mph AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.avg_minutes AS float), -999999) - ISNULL(CAST(e.avg_minutes AS float), -999999)) > 0.011;

-- a10_month_components: 24 dòng, so từng dòng
INSERT @v SELECT N'a10_month_components', N'số dòng', 24, COUNT_BIG(*), 0 FROM bi.a10_month_components;
INSERT @v SELECT N'a10_month_components', N'số dòng lệch theo từng dòng (kể cả thiếu một phía)', 0, COUNT_BIG(*), 0
FROM bi.a10_month_components AS t FULL JOIN (VALUES
  (2024, 1, 2928334, 2926220, 31, 8, 80340377, 18.657, 1.482, 0.495, 3.378, 0.54, 1, 2.311, 0.146, NULL, 27.455, 3.293, 15.01),
  (2024, 2, 2970773, 2966028, 29, 8, 80979055, 18.549, 1.477, 0.495, 3.348, 0.521, 0.999, 2.323, 0.134, NULL, 27.302, 3.219, 15.4),
  (2024, 3, 3537377, 3522738, 31, 10, 98291440, 19.271, 1.399, 0.495, 3.244, 0.558, 0.999, 2.314, 0.148, NULL, 27.902, 3.359, 16.15),
  (2024, 4, 3469680, 3455349, 30, 8, 97766209, 19.576, 1.438, 0.495, 3.284, 0.571, 1, 2.307, 0.153, NULL, 28.294, 3.393, 16.49),
  (2024, 5, 3673986, 3661235, 31, 8, 106982920, 20.381, 1.462, 0.495, 3.378, 0.594, 0.99, 2.307, 0.156, NULL, 29.22, 3.428, 17.52),
  (2024, 6, 3489513, 3476120, 30, 10, 100168760, 20.094, 1.418, 0.494, 3.31, 0.583, 0.99, 2.307, 0.156, NULL, 28.816, 3.424, 17.05),
  (2024, 7, 3025755, 3017141, 31, 8, 87870220, 20.323, 1.446, 0.494, 3.326, 0.616, 0.987, 2.273, 0.177, NULL, 29.124, 3.59, 16.69),
  (2024, 8, 2925434, 2919795, 31, 9, 85791927, 20.566, 1.436, 0.493, 3.329, 0.641, 0.987, 2.257, 0.182, NULL, 29.383, 3.666, 16.82),
  (2024, 9, 3575869, 3558204, 30, 9, 105261621, 20.804, 1.377, 0.494, 3.377, 0.599, 0.991, 2.297, 0.165, NULL, 29.583, 3.534, 18.24),
  (2024, 10, 3771401, 3756865, 31, 8, 110700792, 20.506, 1.446, 0.494, 3.493, 0.608, 0.989, 2.309, 0.159, NULL, 29.466, 3.486, 17.86),
  (2024, 11, 3583781, 3572376, 30, 9, 102460750, 19.977, 1.354, 0.494, 3.382, 0.561, 0.989, 2.319, 0.142, NULL, 28.681, 3.338, 17.34),
  (2024, 12, 3596463, 3587776, 31, 9, 105852848, 20.558, 1.406, 0.493, 3.535, 0.583, 0.989, 2.313, 0.136, 0, 29.504, 3.324, 18.25),
  (2025, 1, 3411036, 3329597, 31, 8, 90331214, 18.332, 1.393, 0.495, 3.088, 0.478, 0.989, 2.314, 0.133, 0.492, 27.13, 3.164, 14.75),
  (2025, 2, 3521229, 3393354, 28, 8, 90511933, 18.167, 1.322, 0.496, 2.877, 0.433, 0.99, 2.319, 0.131, 0.553, 26.673, 3.119, 15.16),
  (2025, 3, 4075241, 3934773, 31, 10, 110174109, 19.291, 1.304, 0.495, 3.011, 0.508, 0.99, 2.312, 0.145, 0.555, 28, 3.33, 15.8),
  (2025, 4, 3896684, 3782244, 30, 8, 107203810, 19.43, 1.365, 0.494, 3.127, 0.521, 0.989, 2.311, 0.146, 0.553, 28.344, 3.361, 16.47),
  (2025, 5, 4477825, 4264371, 31, 9, 124978603, 20.471, 1.274, 0.494, 3.076, 0.546, 0.99, 2.297, 0.165, 0.548, 29.308, 3.534, 17.93),
  (2025, 6, 4247137, 4045204, 30, 9, 119658335, 20.944, 1.227, 0.494, 2.941, 0.546, 0.988, 2.283, 0.172, 0.551, 29.58, 3.598, 17.51),
  (2025, 7, 3821592, 3650511, 31, 8, 106180896, 20.535, 1.206, 0.495, 2.869, 0.538, 0.984, 2.258, 0.174, 0.556, 29.087, 3.619, 17.22),
  (2025, 8, 3485279, 3311444, 31, 10, 96036654, 20.339, 1.223, 0.492, 2.933, 0.584, 0.978, 2.216, 0.186, 0.551, 29.001, 3.817, 17.32),
  (2025, 9, 4171454, 3996595, 30, 8, 119446679, 21.121, 1.226, 0.492, 3.04, 0.553, 0.978, 2.256, 0.164, 0.553, 29.887, 3.623, 18.69),
  (2025, 10, 4318915, 4105324, 31, 8, 120836436, 20.372, 1.287, 0.492, 3.227, 0.557, 0.974, 2.258, 0.158, 0.55, 29.434, 3.572, 18.78),
  (2025, 11, 4052088, 3782536, 30, 10, 107842084, 19.623, 1.184, 0.493, 3.163, 0.531, 0.97, 2.25, 0.151, 0.545, 28.511, 3.522, 18.41),
  (2025, 12, 4254768, 4254279, 31, 8, 134443724, 22.772, 1.098, 0.493, 2.862, 0.528, 0.972, 2.233, 0.156, 0.539, 31.602, 3.512, 19.01)
) AS e(yr, mth, trips, trips_fare, days, weekend_days, revenue_usd, fare_pt, extra_pt, mta_tax_pt, tip_pt, tolls_pt, improvement_pt, congestion_pt, airport_pt, cbd_pt, total_pt, distance_pt, minutes_pt) ON t.yr = e.yr AND t.mth = e.mth
WHERE t.yr IS NULL OR e.yr IS NULL
   OR 
ABS(ISNULL(CAST(t.trips AS float), -999999) - ISNULL(CAST(e.trips AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.trips_fare AS float), -999999) - ISNULL(CAST(e.trips_fare AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.days AS float), -999999) - ISNULL(CAST(e.days AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.weekend_days AS float), -999999) - ISNULL(CAST(e.weekend_days AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.revenue_usd AS float), -999999) - ISNULL(CAST(e.revenue_usd AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.fare_pt AS float), -999999) - ISNULL(CAST(e.fare_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.extra_pt AS float), -999999) - ISNULL(CAST(e.extra_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.mta_tax_pt AS float), -999999) - ISNULL(CAST(e.mta_tax_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.tip_pt AS float), -999999) - ISNULL(CAST(e.tip_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.tolls_pt AS float), -999999) - ISNULL(CAST(e.tolls_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.improvement_pt AS float), -999999) - ISNULL(CAST(e.improvement_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.congestion_pt AS float), -999999) - ISNULL(CAST(e.congestion_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.airport_pt AS float), -999999) - ISNULL(CAST(e.airport_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.cbd_pt AS float), -999999) - ISNULL(CAST(e.cbd_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.total_pt AS float), -999999) - ISNULL(CAST(e.total_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.distance_pt AS float), -999999) - ISNULL(CAST(e.distance_pt AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.minutes_pt AS float), -999999) - ISNULL(CAST(e.minutes_pt AS float), -999999)) > 0.011;

-- a12_mom_yoy: 24 dòng, so từng dòng
INSERT @v SELECT N'a12_mom_yoy', N'số dòng', 24, COUNT_BIG(*), 0 FROM bi.a12_mom_yoy;
INSERT @v SELECT N'a12_mom_yoy', N'số dòng lệch theo từng dòng (kể cả thiếu một phía)', 0, COUNT_BIG(*), 0
FROM bi.a12_mom_yoy AS t FULL JOIN (VALUES
  (2024, 1, 2928334, 80340377, NULL, NULL, NULL, NULL),
  (2024, 2, 2970773, 80979055, 1.45, 0.79, NULL, NULL),
  (2024, 3, 3537377, 98291440, 19.07, 21.38, NULL, NULL),
  (2024, 4, 3469680, 97766209, -1.91, -0.53, NULL, NULL),
  (2024, 5, 3673986, 106982920, 5.89, 9.43, NULL, NULL),
  (2024, 6, 3489513, 100168760, -5.02, -6.37, NULL, NULL),
  (2024, 7, 3025755, 87870220, -13.29, -12.28, NULL, NULL),
  (2024, 8, 2925434, 85791927, -3.32, -2.37, NULL, NULL),
  (2024, 9, 3575869, 105261621, 22.23, 22.69, NULL, NULL),
  (2024, 10, 3771401, 110700792, 5.47, 5.17, NULL, NULL),
  (2024, 11, 3583781, 102460750, -4.97, -7.44, NULL, NULL),
  (2024, 12, 3596463, 105852848, 0.35, 3.31, NULL, NULL),
  (2025, 1, 3411036, 90331214, -5.16, -14.66, 16.48, 12.44),
  (2025, 2, 3521229, 90511933, 3.23, 0.2, 18.53, 11.77),
  (2025, 3, 4075241, 110174109, 15.73, 21.72, 15.21, 12.09),
  (2025, 4, 3896684, 107203810, -4.38, -2.7, 12.31, 9.65),
  (2025, 5, 4477825, 124978603, 14.91, 16.58, 21.88, 16.82),
  (2025, 6, 4247137, 119658335, -5.15, -4.26, 21.71, 19.46),
  (2025, 7, 3821592, 106180896, -10.02, -11.26, 26.3, 20.84),
  (2025, 8, 3485279, 96036654, -8.8, -9.55, 19.14, 11.94),
  (2025, 9, 4171454, 119446679, 19.69, 24.38, 16.66, 13.48),
  (2025, 10, 4318915, 120836436, 3.54, 1.16, 14.52, 9.16),
  (2025, 11, 4052088, 107842084, -6.18, -10.75, 13.07, 5.25),
  (2025, 12, 4254768, 134443724, 5, 24.67, 18.3, 27.01)
) AS e(yr, mth, trips, revenue_usd, trips_mom_pct, revenue_mom_pct, trips_yoy_pct, revenue_yoy_pct) ON t.yr = e.yr AND t.mth = e.mth
WHERE t.yr IS NULL OR e.yr IS NULL
   OR 
ABS(ISNULL(CAST(t.trips AS float), -999999) - ISNULL(CAST(e.trips AS float), -999999)) > 0   OR ABS(ISNULL(CAST(t.revenue_usd AS float), -999999) - ISNULL(CAST(e.revenue_usd AS float), -999999)) > 1   OR ABS(ISNULL(CAST(t.trips_mom_pct AS float), -999999) - ISNULL(CAST(e.trips_mom_pct AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.revenue_mom_pct AS float), -999999) - ISNULL(CAST(e.revenue_mom_pct AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.trips_yoy_pct AS float), -999999) - ISNULL(CAST(e.trips_yoy_pct AS float), -999999)) > 0.011   OR ABS(ISNULL(CAST(t.revenue_yoy_pct AS float), -999999) - ISNULL(CAST(e.revenue_yoy_pct AS float), -999999)) > 0.011;

-- a01_day: 731 dòng, so số dòng và tổng
INSERT @v SELECT N'a01_day', N'số dòng', 731, COUNT_BIG(*), 0 FROM bi.a01_day;
INSERT @v SELECT N'a01_day', N'tổng trips', 88281614.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a01_day;
INSERT @v SELECT N'a01_day', N'tổng passengers', 95536723.000, ISNULL(SUM(CAST(passengers AS decimal(24, 3))), 0), 0 FROM bi.a01_day;
-- a02_vendor_day: 8410 dòng, so số dòng và tổng
INSERT @v SELECT N'a02_vendor_day', N'số dòng', 8410, COUNT_BIG(*), 0 FROM bi.a02_vendor_day;
INSERT @v SELECT N'a02_vendor_day', N'tổng trips', 87720609.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a02_vendor_day;
INSERT @v SELECT N'a02_vendor_day', N'tổng revenue_usd', 2475273947.000, ISNULL(SUM(CAST(revenue_usd AS decimal(24, 3))), 0), 5 FROM bi.a02_vendor_day;
-- a02_vendor_hour: 288 dòng, so số dòng và tổng
INSERT @v SELECT N'a02_vendor_hour', N'số dòng', 288, COUNT_BIG(*), 0 FROM bi.a02_vendor_hour;
INSERT @v SELECT N'a02_vendor_hour', N'tổng trips', 87720609.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a02_vendor_hour;
INSERT @v SELECT N'a02_vendor_hour', N'tổng revenue_usd', 2475273891.000, ISNULL(SUM(CAST(revenue_usd AS decimal(24, 3))), 0), 5 FROM bi.a02_vendor_hour;
-- a02_vendor_month: 288 dòng, so số dòng và tổng
INSERT @v SELECT N'a02_vendor_month', N'số dòng', 288, COUNT_BIG(*), 0 FROM bi.a02_vendor_month;
INSERT @v SELECT N'a02_vendor_month', N'tổng trips', 87720609.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a02_vendor_month;
INSERT @v SELECT N'a02_vendor_month', N'tổng revenue_usd', 2475273900.000, ISNULL(SUM(CAST(revenue_usd AS decimal(24, 3))), 0), 5 FROM bi.a02_vendor_month;
-- a03_payment_borough_month: 722 dòng, so số dòng và tổng
INSERT @v SELECT N'a03_payment_borough_month', N'số dòng', 722, COUNT_BIG(*), 0 FROM bi.a03_payment_borough_month;
INSERT @v SELECT N'a03_payment_borough_month', N'tổng trips', 88281614.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a03_payment_borough_month;
-- a04_events: 4032 dòng, so số dòng và tổng
INSERT @v SELECT N'a04_events', N'số dòng', 4032, COUNT_BIG(*), 0 FROM bi.a04_events;
INSERT @v SELECT N'a04_events', N'tổng pickups', 88281614.000, ISNULL(SUM(CAST(pickups AS decimal(24, 3))), 0), 0 FROM bi.a04_events;
INSERT @v SELECT N'a04_events', N'tổng dropoffs', 88280855.000, ISNULL(SUM(CAST(dropoffs AS decimal(24, 3))), 0), 0 FROM bi.a04_events;
-- a05_group_rate_distance: 174 dòng, so số dòng và tổng
INSERT @v SELECT N'a05_group_rate_distance', N'số dòng', 174, COUNT_BIG(*), 0 FROM bi.a05_group_rate_distance;
INSERT @v SELECT N'a05_group_rate_distance', N'tổng trips', 88281614.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a05_group_rate_distance;
-- a06_borough_month: 144 dòng, so số dòng và tổng
INSERT @v SELECT N'a06_borough_month', N'số dòng', 144, COUNT_BIG(*), 0 FROM bi.a06_borough_month;
INSERT @v SELECT N'a06_borough_month', N'tổng trips', 88281614.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a06_borough_month;
INSERT @v SELECT N'a06_borough_month', N'tổng revenue_usd', 2490111394.000, ISNULL(SUM(CAST(revenue_usd AS decimal(24, 3))), 0), 5 FROM bi.a06_borough_month;
INSERT @v SELECT N'a06_borough_month', N'tổng avg_total_usd', 6133.490, ISNULL(SUM(CAST(avg_total_usd AS decimal(24, 3))), 0), 1.584 FROM bi.a06_borough_month;
-- a07_top_routes: 50 dòng, so số dòng và tổng
INSERT @v SELECT N'a07_top_routes', N'số dòng', 50, COUNT_BIG(*), 0 FROM bi.a07_top_routes;
INSERT @v SELECT N'a07_top_routes', N'tổng trips', 9515929.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a07_top_routes;
INSERT @v SELECT N'a07_top_routes', N'tổng revenue_usd', 210581735.000, ISNULL(SUM(CAST(revenue_usd AS decimal(24, 3))), 0), 5 FROM bi.a07_top_routes;
INSERT @v SELECT N'a07_top_routes', N'tổng avg_distance_mi', 104.110, ISNULL(SUM(CAST(avg_distance_mi AS decimal(24, 3))), 0), 0.55 FROM bi.a07_top_routes;
-- a07_top_routes_by_borough: 60 dòng, so số dòng và tổng
INSERT @v SELECT N'a07_top_routes_by_borough', N'số dòng', 60, COUNT_BIG(*), 0 FROM bi.a07_top_routes_by_borough;
INSERT @v SELECT N'a07_top_routes_by_borough', N'tổng trips', 4646891.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a07_top_routes_by_borough;
INSERT @v SELECT N'a07_top_routes_by_borough', N'tổng revenue_usd', 167220331.000, ISNULL(SUM(CAST(revenue_usd AS decimal(24, 3))), 0), 5 FROM bi.a07_top_routes_by_borough;
-- a11_month_mix: 874 dòng, so số dòng và tổng
INSERT @v SELECT N'a11_month_mix', N'số dòng', 874, COUNT_BIG(*), 0 FROM bi.a11_month_mix;
INSERT @v SELECT N'a11_month_mix', N'tổng trips', 88281614.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a11_month_mix;
INSERT @v SELECT N'a11_month_mix', N'tổng revenue_usd', 2490111407.000, ISNULL(SUM(CAST(revenue_usd AS decimal(24, 3))), 0), 5 FROM bi.a11_month_mix;
-- a13_zone_volume: 265 dòng, so số dòng và tổng
INSERT @v SELECT N'a13_zone_volume', N'số dòng', 265, COUNT_BIG(*), 0 FROM bi.a13_zone_volume;
INSERT @v SELECT N'a13_zone_volume', N'tổng pickups', 88281614.000, ISNULL(SUM(CAST(pickups AS decimal(24, 3))), 0), 0 FROM bi.a13_zone_volume;
INSERT @v SELECT N'a13_zone_volume', N'tổng dropoffs', 88281614.000, ISNULL(SUM(CAST(dropoffs AS decimal(24, 3))), 0), 0 FROM bi.a13_zone_volume;
-- a14_borough_hour: 144 dòng, so số dòng và tổng
INSERT @v SELECT N'a14_borough_hour', N'số dòng', 144, COUNT_BIG(*), 0 FROM bi.a14_borough_hour;
INSERT @v SELECT N'a14_borough_hour', N'tổng trips', 88281614.000, ISNULL(SUM(CAST(trips AS decimal(24, 3))), 0), 0 FROM bi.a14_borough_hour;
INSERT @v SELECT N'a14_borough_hour', N'tổng revenue_usd', 2490111395.000, ISNULL(SUM(CAST(revenue_usd AS decimal(24, 3))), 0), 5 FROM bi.a14_borough_hour;
INSERT @v SELECT N'a14_borough_hour', N'tổng avg_total_usd', 6040.840, ISNULL(SUM(CAST(avg_total_usd AS decimal(24, 3))), 0), 1.584 FROM bi.a14_borough_hour;

INSERT #r SELECT nhom, phep_kiem, CAST(ky_vong AS nvarchar(50)), CAST(thuc_te AS nvarchar(50)),
       CASE WHEN ABS(ky_vong - thuc_te) <= tol THEN 'OK' ELSE 'LECH' END FROM @v;
SELECT nhom, phep_kiem, ky_vong, thuc_te, trang_thai FROM #r ORDER BY CASE trang_thai WHEN 'LECH' THEN 0 ELSE 1 END, nhom, phep_kiem;
SELECT COUNT(*) AS tong_dong, SUM(CASE WHEN trang_thai = 'LECH' THEN 1 ELSE 0 END) AS so_dong_lech FROM #r;
DROP TABLE #r;
GO
