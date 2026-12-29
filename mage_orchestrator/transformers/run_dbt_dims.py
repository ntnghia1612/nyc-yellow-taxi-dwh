"""Block 2 - dựng 9 bảng chiều bằng dbt rồi chạy test của chiều (khóa duy nhất, số dòng chuẩn)."""
import os
import subprocess

if 'transformer' not in globals():
    from mage_ai.data_preparation.decorators import transformer
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test

DBT_DIR = os.getenv('TLC_DBT_DIR', '/home/src/dbt_transformer')
DIMS = ['dim_date', 'dim_time', 'dim_location', 'dim_vendor', 'dim_ratecode',
        'dim_payment_type', 'dim_passenger_group', 'dim_distance_band', 'dim_trip_flag']


def run_dbt(args):
    cmd = ['dbt'] + args + ['--project-dir', DBT_DIR, '--profiles-dir', DBT_DIR]
    print('>>', ' '.join(cmd))
    p = subprocess.run(cmd, capture_output=True, text=True)
    print(p.stdout[-8000:])
    if p.returncode != 0:
        print(p.stderr[-4000:])
        raise RuntimeError(f"dbt {args[0]} lỗi (mã {p.returncode}); xem log ở trên")


@transformer
def transform(data, *args, **kwargs):
    run_dbt(['run', '--select'] + DIMS)
    run_dbt(['test', '--select'] + DIMS + ['assert_dim_row_counts', '--indirect-selection', 'cautious'])   # cautious: không kéo theo test của fact
    return data


@test
def test_output(output, *args) -> None:
    assert output is not None
