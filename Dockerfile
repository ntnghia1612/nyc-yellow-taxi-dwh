# Python 3.11 + DuckDB + Mage 0.9.73 + dbt, dựng từ danh sách phiên bản đã chạy thật.
#
# Bước 1: cài đúng từng gói theo requirements.txt (bản pip freeze của môi trường cũ: Mage chạy ổn,
#         --no-deps để pip không tự đổi phiên bản nào).
# Bước 2: nâng dbt-duckdb lên 1.12.0 (bản đã dùng để chạy pipeline) và typing_extensions lên bản mới.
#         Giữ click dưới 8.2: Mage dùng typer 0.9.0 và lỗi
#         "TypeError: Secondary flag is not valid for non-boolean flag" nếu click bị nâng lên.
# Bước 3: kiểm tra ngay lúc dựng để lỗi môi trường dừng ở đây, không đợi đến lúc chạy pipeline.
FROM python:3.11-slim

WORKDIR /home/src

RUN apt-get update && apt-get install -y git build-essential && rm -rf /var/lib/apt/lists/*
RUN pip install "pip<24.1" setuptools wheel

COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir --no-deps -r /tmp/requirements.txt

RUN pip install --no-cache-dir "dbt-duckdb==1.12.0" "typing_extensions>=4.13" "click<8.2.0" "duckdb==1.5.5"

RUN dbt --version \
 && mage --help > /dev/null \
 && python -c "import mage_ai, duckdb, pandas, pyarrow; print('moi truong OK, duckdb', duckdb.__version__)"
