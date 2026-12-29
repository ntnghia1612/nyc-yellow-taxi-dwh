"""Block 3 - nạp fact_trip và reject_trip từng THÁNG, dừng ở tháng đầu tiên lỗi.

* Mỗi tháng: dbt run --select fact_trip reject_trip --vars '{"months": ["yyyy-mm"]}' (hook xóa đúng tháng đó rồi chèn lại).
* Đối chiếu ngay sau mỗi tháng: số dòng parquet = fact + loại. Lệch thì ghi FAILED và dừng.
* Nhật ký etl.run_log nằm trong DuckDB; chạy lại pipeline chỉ nạp các tháng chưa OK (đặt biến rerun=true để nạp lại tất cả).
"""
import json
import os
import subprocess
import time

import duckdb

if 'transformer' not in globals():
    from mage_ai.data_preparation.decorators import transformer
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test

DBT_DIR = os.getenv('TLC_DBT_DIR', '/home/src/dbt_transformer')
DB = os.getenv('TLC_DUCKDB', '/home/src/data/duckdb/dw_tlc.duckdb')
LANDING = os.getenv('TLC_LANDING_DIR', '/home/src/data/landing')
PATTERN = os.getenv('TLC_PARQUET_PATTERN', 'yellow_tripdata_{month}.parquet')


def _sql(query, params=None):
    con = duckdb.connect(DB)          # mở rồi đóng ngay để không giữ khóa file khi dbt chạy
    try:
        return con.execute(query, params or []).fetchall()
    finally:
        con.close()


def _init_log():
    _sql('create schema if not exists etl')
    _sql("""create table if not exists etl.run_log (
                src_month varchar, status varchar, rows_stage bigint, rows_loaded bigint,
                rows_rejected bigint, seconds double, started_at timestamp, message varchar)""")


def _log(month, status, started, **kw):
    _sql('insert into etl.run_log values (?, ?, ?, ?, ?, ?, ?, ?)',
         [month, status, kw.get('stage'), kw.get('loaded'), kw.get('rejected'), time.time() - started, started_dt(started), kw.get('message')])


def started_dt(ts):
    import datetime
    return datetime.datetime.fromtimestamp(ts)


def _done_months():
    rows = _sql("""select src_month from etl.run_log
                   qualify row_number() over (partition by src_month order by started_at desc) = 1 and status = 'OK'""")
    return {r[0] for r in rows}


def _dbt_month(month):
    cmd = ['dbt', 'run', '--select', 'fact_trip', 'reject_trip', '--vars', json.dumps({'months': [month]}),
           '--project-dir', DBT_DIR, '--profiles-dir', DBT_DIR]
    p = subprocess.run(cmd, capture_output=True, text=True)
    print(p.stdout[-3000:])
    if p.returncode != 0:
        print(p.stderr[-3000:])
        raise RuntimeError((p.stdout + p.stderr)[-1500:])


@transformer
def transform(data, *args, **kwargs):
    months = data['months']
    _init_log()
    done = set() if data.get('rerun') else _done_months()
    pending = [m for m in months if m not in done]
    print(f'{len(months)} tháng được chọn, {len(done & set(months))} đã OK, còn {len(pending)} tháng cần nạp')
    for m in pending:
        t0 = time.time()
        print(f'=== Tháng {m} ===')
        try:
            _dbt_month(m)
            path = os.path.join(LANDING, PATTERN.replace('{month}', m))
            stage = _sql(f"select count(*) from read_parquet('{path}')")[0][0]
            loaded = _sql('select count(*) from dds.fact_trip where src_month = ?', [m])[0][0]
            rejected = _sql('select count(*) from dds.reject_trip where src_month = ?', [m])[0][0]
            if stage != loaded + rejected:
                raise RuntimeError(f'Lệch: parquet {stage} <> fact {loaded} + loại {rejected}')
        except Exception as exc:
            _log(m, 'FAILED', t0, message=str(exc)[:1500])
            raise RuntimeError(f'Dừng ở tháng {m}: {exc}') from exc
        _log(m, 'OK', t0, stage=stage, loaded=loaded, rejected=rejected)
        print(f'{m}: parquet {stage:,} = fact {loaded:,} + loại {rejected:,} ({time.time() - t0:.0f} giây)')
    return data


@test
def test_output(output, *args) -> None:
    assert output is not None
