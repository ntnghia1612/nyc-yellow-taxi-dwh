# data/landing: dữ liệu đầu vào

Thư mục này cần đủ 27 file trước khi chạy pipeline:

| File | Số lượng | Lấy từ đâu |
| --- | --- | --- |
| `yellow_tripdata_2024-01.parquet` ... `yellow_tripdata_2025-12.parquet` | 24 | Chạy `TAI_DU_LIEU.bat` ở thư mục gốc (tải từ NYC TLC) |
| `taxi_zone_lookup.csv` | 1 | Chạy `TAI_DU_LIEU.bat` |
| `baseline_month.csv`, `baseline_loc_month.csv` | 2 | Có sẵn trong repo; là số chuẩn để các test dbt đối chiếu |

Các file `.parquet` và `taxi_zone_lookup.csv` bị `.gitignore` loại, nên không đưa lên GitHub.
Tên file parquet phải đúng mẫu `yellow_tripdata_yyyy-mm.parquet`.
