"""Block 4 - dựng tầng OLAP (cube) và 21 bảng BI, rồi chạy TOÀN BỘ test của dbt (đối chiếu baseline, cube, số dòng BI).
Chỉ chạy sau khi đủ 24 tháng (không truyền biến months)."""
import os
import subprocess

if 'transformer' not in globals():
    from mage_ai.data_preparation.decorators import transformer
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test

DBT_DIR = os.getenv('TLC_DBT_DIR', '/home/src/dbt_transformer')


def run_dbt(args):
    cmd = ['dbt'] + args + ['--project-dir', DBT_DIR, '--profiles-dir', DBT_DIR]
    print('>>', ' '.join(cmd))
    p = subprocess.run(cmd, capture_output=True, text=True)
    print(p.stdout[-10000:])
    if p.returncode != 0:
        print(p.stderr[-4000:])
        raise RuntimeError(f"dbt {args[0]} lỗi (mã {p.returncode}); xem log ở trên")


@transformer
def transform(data, *args, **kwargs):
    if len(data['months']) != 24:
        print('CHỈ CHẠY MỘT PHẦN THÁNG: bỏ qua OLAP, BI và test toàn bộ (cần đủ 24 tháng).')
        data['skip_export'] = True
        return data
    run_dbt(['run', '--select', 'path:model/olap', 'path:model/bi'])
    run_dbt(['test'])
    return data


@test
def test_output(output, *args) -> None:
    assert output is not None
