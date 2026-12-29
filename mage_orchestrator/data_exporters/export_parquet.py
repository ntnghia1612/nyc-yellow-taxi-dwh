"""Block 5 - xuất bảng BI, cube và hai chiều cho Power BI ra data/export_parquet (Parquet, nén ZSTD)."""
import os

import duckdb

if 'data_exporter' not in globals():
    from mage_ai.data_preparation.decorators import data_exporter

DB = os.getenv('TLC_DUCKDB', '/home/src/data/duckdb/dw_tlc.duckdb')
OUT = os.getenv('TLC_EXPORT_DIR', '/home/src/data/export_parquet')


@data_exporter
def export_data(data, *args, **kwargs):
    if data.get('skip_export'):
        print('Bỏ qua xuất Parquet (chưa đủ 24 tháng).')
        return data
    os.makedirs(OUT, exist_ok=True)
    con = duckdb.connect(DB, read_only=True)
    try:
        bi = [r[0] for r in con.execute(
            "select table_name from information_schema.tables where table_schema = 'bi' and table_type = 'BASE TABLE' order by 1").fetchall()]
        jobs = [(f'bi.{t}', f'bi_{t}') for t in bi] + [('olap.cube_trip', 'olap_cube_trip'),
                                                         ('dds.dim_location', 'dim_location'), ('dds.dim_date', 'dim_date')]
        for table, name in jobs:
            path = os.path.join(OUT, f'{name}.parquet')
            con.execute(f"copy (select * from {table}) to '{path}' (format parquet, compression zstd)")
            n = con.execute(f'select count(*) from {table}').fetchone()[0]
            print(f'{name}.parquet: {n:,} dòng')
        print(f'Xong {len(jobs)} file trong {OUT}')
    finally:
        con.close()
    return data
