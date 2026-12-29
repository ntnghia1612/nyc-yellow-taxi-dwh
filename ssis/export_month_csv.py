"""
Xuất từng tháng của stage.stg_yellow_trips (DuckDB) ra CSV để SSIS (Flat File Source) nạp vào SQL Server.

Chạy trong container Docker (đặt file cạnh run_sql.py):
    docker compose exec mage python /home/src/export_month_csv.py 2024-01            # một tháng
    docker compose exec mage python /home/src/export_month_csv.py 2024-01 2024-02    # nhiều tháng
    docker compose exec mage python /home/src/export_month_csv.py --all              # đủ 24 tháng (khoảng vài chục GB, nên xuất từng tháng khi nạp)
    thêm --force để ghi đè file đã có

Thư mục đầu ra: biến môi trường TLC_CSV_DIR, mặc định /home/src/ssis_csv.
Trong docker-compose.yml, thêm vào mục volumes của dịch vụ mage để thư mục này nằm ở ổ D:
    - D:/tlc_csv:/home/src/ssis_csv
(rồi chạy `docker compose up -d` để tạo lại container).

Kết quả: yellow_<tháng>.csv (cột và thứ tự khớp bảng stage.stg_yellow_trips) và export_log.csv (tháng, số dòng, dung lượng, giây).
Số dòng in ra phải bằng cột rows_stage của tháng đó trong reports/dds_run_log.csv.
"""
import os
import pathlib
import re
import sys
import time

import duckdb

db = pathlib.Path(os.getenv('DUCKDB_DATABASE_PATH', 'warehouse.duckdb')).resolve()
out_dir = pathlib.Path(os.getenv('TLC_CSV_DIR', '/home/src/ssis_csv'))
out_dir.mkdir(parents=True, exist_ok=True)

FORCE = '--force' in sys.argv
ALL = '--all' in sys.argv
months = [a for a in sys.argv[1:] if not a.startswith('--')]
if ALL:
    months = [f'{y}-{m:02d}' for y in (2024, 2025) for m in range(1, 13)]
if not months:
    sys.exit('Cần ít nhất một tháng (vd 2024-01) hoặc --all')
for m in months:
    if not re.fullmatch(r'(2024|2025)-(0[1-9]|1[0-2])', m):
        sys.exit(f'Tháng không hợp lệ: {m} (cần dạng 2024-01 đến 2025-12)')

# Ép kiểu tường minh theo đúng bảng stage của SQL Server
SELECT = """
SELECT CAST(VendorID AS BIGINT) AS VendorID,
       CAST(tpep_pickup_datetime AS TIMESTAMP) AS tpep_pickup_datetime,
       CAST(tpep_dropoff_datetime AS TIMESTAMP) AS tpep_dropoff_datetime,
       CAST(passenger_count AS BIGINT) AS passenger_count,
       CAST(trip_distance AS DOUBLE) AS trip_distance,
       CAST(RatecodeID AS BIGINT) AS RatecodeID,
       CAST(store_and_fwd_flag AS VARCHAR) AS store_and_fwd_flag,
       CAST(PULocationID AS INTEGER) AS PULocationID,
       CAST(DOLocationID AS INTEGER) AS DOLocationID,
       CAST(payment_type AS BIGINT) AS payment_type,
       CAST(fare_amount AS DOUBLE) AS fare_amount, CAST(extra AS DOUBLE) AS extra, CAST(mta_tax AS DOUBLE) AS mta_tax,
       CAST(tip_amount AS DOUBLE) AS tip_amount, CAST(tolls_amount AS DOUBLE) AS tolls_amount,
       CAST(improvement_surcharge AS DOUBLE) AS improvement_surcharge, CAST(total_amount AS DOUBLE) AS total_amount,
       CAST(congestion_surcharge AS DOUBLE) AS congestion_surcharge, CAST(Airport_fee AS DOUBLE) AS Airport_fee,
       CAST(cbd_congestion_fee AS DOUBLE) AS cbd_congestion_fee, src_month
FROM stage.stg_yellow_trips WHERE src_month = '{m}'
"""

con = duckdb.connect(str(db), read_only=True)
con.execute(f"SET memory_limit = '{os.getenv('TLC_MEMORY_LIMIT', '1500MB')}';")
con.execute('SET threads = 2;')

log = out_dir / 'export_log.csv'
if not log.exists():
    log.write_text('src_month,rows,bytes,seconds,exported_at\n', encoding='utf-8')

for m in months:
    target = out_dir / f'yellow_{m}.csv'
    if target.exists() and not FORCE:
        print(f'{m}: đã có {target.name}, bỏ qua (thêm --force để ghi đè)')
        continue
    tmp = out_dir / f'yellow_{m}.csv.part'
    if tmp.exists():
        tmp.unlink()
    t0 = time.time()
    n_src = con.execute(f"SELECT COUNT(*) FROM stage.stg_yellow_trips WHERE src_month = '{m}'").fetchone()[0]
    if n_src == 0:
        sys.exit(f'{m}: stage.stg_yellow_trips không có dòng nào cho tháng này, dừng.')
    # Ghi ra file tạm rồi đổi tên, để SSIS không bao giờ đọc phải file dang dở
    n = con.execute(
        f"COPY ({SELECT.format(m=m)}) TO '{tmp.as_posix()}' "
        "(FORMAT CSV, HEADER, DELIMITER ',', TIMESTAMPFORMAT '%Y-%m-%d %H:%M:%S.%f')").fetchone()[0]
    if n != n_src:
        tmp.unlink()
        sys.exit(f'{m}: số dòng ghi ({n}) khác số dòng nguồn ({n_src}), đã xóa file tạm.')
    tmp.replace(target)
    secs = time.time() - t0
    size = target.stat().st_size
    with log.open('a', encoding='utf-8') as f:
        f.write(f'{m},{n},{size},{secs:.0f},{time.strftime("%Y-%m-%d %H:%M:%S")}\n')
    print(f'{m}: {n:,} dòng, {size / 1024 ** 2:,.0f} MB, {secs:.0f} giây -> {target}')

con.close()
