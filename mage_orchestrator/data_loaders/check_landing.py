"""Block 1 - kiểm tra nguồn trước khi chạy: đủ 24 file parquet, taxi_zone_lookup.csv, còn đủ ổ đĩa.

Biến pipeline (tùy chọn):
    months  danh sách tháng cần chạy, ví dụ ["2024-01"]; bỏ trống = đủ 24 tháng
Biến môi trường (tùy chọn): TLC_LANDING_DIR, TLC_PARQUET_PATTERN (mặc định yellow_tripdata_{month}.parquet)
"""
import json
import os
import shutil

if 'data_loader' not in globals():
    from mage_ai.data_preparation.decorators import data_loader
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test

LANDING = os.getenv('TLC_LANDING_DIR', '/home/src/data/landing')
PATTERN = os.getenv('TLC_PARQUET_PATTERN', 'yellow_tripdata_{month}.parquet')
ALL_MONTHS = [f'{y}-{m:02d}' for y in (2024, 2025) for m in range(1, 13)]
MIN_FREE_GB = 15


def _parse_months(value):
    if not value:
        return ALL_MONTHS
    if isinstance(value, str):
        value = json.loads(value) if value.strip().startswith('[') else [v.strip() for v in value.split(',') if v.strip()]
    bad = [m for m in value if m not in ALL_MONTHS]
    if bad:
        raise ValueError(f'Tháng ngoài 2024-01 đến 2025-12: {bad}')
    return list(value)


@data_loader
def check_landing(*args, **kwargs):
    months = _parse_months(kwargs.get('months'))
    missing = [m for m in months if not os.path.exists(os.path.join(LANDING, PATTERN.replace('{month}', m)))]
    if missing:
        raise FileNotFoundError(f'Thiếu {len(missing)} file parquet trong {LANDING}: {missing[:5]} ... (kiểm tra TLC_PARQUET_PATTERN)')
    if not os.path.exists(os.path.join(LANDING, 'taxi_zone_lookup.csv')):
        raise FileNotFoundError(f'Thiếu taxi_zone_lookup.csv trong {LANDING}')
    free_gb = shutil.disk_usage(LANDING).free / 1e9
    if free_gb < MIN_FREE_GB:
        raise RuntimeError(f'Ổ đĩa chỉ còn {free_gb:.1f} GB, cần ít nhất {MIN_FREE_GB} GB')
    baseline = [f for f in ('baseline_month.csv', 'baseline_loc_month.csv') if not os.path.exists(os.path.join(LANDING, f))]
    if baseline:
        print(f'CẢNH BÁO: thiếu {baseline} trong {LANDING}; test đối chiếu baseline sẽ lỗi (chép hai file này vào landing).')
    print(f'Nguồn OK: {len(months)} tháng, còn {free_gb:.0f} GB')
    return {'months': months, 'rerun': bool(kwargs.get('rerun', False))}


@test
def test_output(output, *args) -> None:
    assert output is not None and len(output['months']) > 0, 'Không có tháng nào để chạy'
