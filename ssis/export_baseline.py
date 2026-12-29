"""
Xuất số liệu chuẩn từ DDS DuckDB (đã qua 49 kiểm tra) ra CSV, để đối chiếu với DDS SQL Server ở bước 6.
Chạy trong container (cạnh run_sql.py):
    docker compose exec mage python /home/src/export_baseline.py
Thư mục đầu ra: TLC_CSV_DIR (mặc định /home/src/ssis_csv, tức D:\\tlc_csv trên máy bạn).
Kết quả: baseline_month.csv (theo tháng nguồn) và baseline_loc_month.csv (theo năm-tháng đón và khu đón).
Chỉ có số, không có chữ tiếng Việt, nên BULK INSERT không vướng bảng mã.
"""
import csv
import os
import pathlib

import duckdb

db = pathlib.Path(os.getenv('DUCKDB_DATABASE_PATH', 'warehouse.duckdb')).resolve()
out_dir = pathlib.Path(os.getenv('TLC_CSV_DIR', '/home/src/ssis_csv'))
out_dir.mkdir(parents=True, exist_ok=True)

con = duckdb.connect(str(db), read_only=True)
con.execute(f"SET memory_limit = '{os.getenv('TLC_MEMORY_LIMIT', '1500MB')}';")
con.execute('SET threads = 2;')

rej = dict(con.execute('SELECT src_month, count(*) FROM dds.v_reject_trip GROUP BY 1').fetchall())
rows = con.execute("""
    SELECT f.src_month, count(*) AS rows_loaded,
           coalesce(round(sum(f.total_amount) FILTER (WHERE t.fare_ok), 2), 0) AS rev_fare_ok,
           coalesce(round(sum(f.total_amount), 2), 0) AS sum_total,
           coalesce(sum(f.passenger_count), 0)::BIGINT AS sum_passengers,
           coalesce(round(sum(f.trip_distance), 2), 0) AS sum_distance,
           coalesce(sum(f.duration_sec), 0)::BIGINT AS sum_duration
    FROM dds.fact_trip f JOIN dds.dim_trip_flag t ON t.trip_flag_key = f.trip_flag_key
    GROUP BY 1 ORDER BY 1""").fetchall()
with open(out_dir / 'baseline_month.csv', 'w', newline='', encoding='utf-8') as fh:
    w = csv.writer(fh, lineterminator='\n')
    w.writerow(['src_month', 'rows_loaded', 'rows_rejected', 'rev_fare_ok', 'sum_total', 'sum_passengers', 'sum_distance', 'sum_duration'])
    for m, n, rev, tot, pax, dist, dur in rows:
        w.writerow([m, n, rej.get(m, 0), rev, tot, pax, dist, dur])
print(f'baseline_month.csv: {len(rows)} dòng')

loc = con.execute("""
    SELECT d.year, d.month_num, f.pu_location_key, sum(f.trip_count)::BIGINT AS trips,
           coalesce(sum(f.passenger_count), 0)::BIGINT AS passengers,
           coalesce(round(sum(f.total_amount) FILTER (WHERE t.fare_ok), 2), 0) AS revenue
    FROM dds.fact_trip f
    JOIN dds.dim_date d ON d.date_key = f.pickup_date_key
    JOIN dds.dim_trip_flag t ON t.trip_flag_key = f.trip_flag_key
    GROUP BY 1, 2, 3 ORDER BY 1, 2, 3""").fetchall()
with open(out_dir / 'baseline_loc_month.csv', 'w', newline='', encoding='utf-8') as fh:
    w = csv.writer(fh, lineterminator='\n')
    w.writerow(['yr', 'mth', 'pu_location_key', 'trips', 'passengers', 'revenue'])
    w.writerows(loc)
print(f'baseline_loc_month.csv: {len(loc)} dòng')
con.close()
