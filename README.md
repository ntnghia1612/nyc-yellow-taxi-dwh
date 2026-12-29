# Kho dữ liệu NYC Yellow Taxi 2024–2025

Kho dữ liệu hoàn chỉnh cho 24 tháng taxi vàng New York, xây bằng **Mage + dbt + DuckDB**, kèm tầng OLAP, 30 test chất lượng và dashboard Power BI 12 trang trả lời 13 câu hỏi nghiệp vụ. Đồ án môn HTTT Business Intelligence.

| Chỉ số | Giá trị |
| --- | --- |
| Dòng nguồn (24 file Parquet) | 89.892.322 |
| Chuyến hợp lệ trong `fact_trip` | 88.281.614 (98,21%) |
| Dòng bị loại trong `reject_trip` (kèm lý do) | 1.610.708 (1,79%) |
| Bảng chiều / cube OLAP / bảng BI | 9 / 372.104 dòng / 21 |
| Test dbt | 30, đều đạt |
| Thời gian chạy pipeline | khoảng 13 phút |

## Quy trình

```mermaid
flowchart LR
    A[24 file Parquet<br/>NYC TLC] --> B[check_landing]
    B --> C[run_dbt_dims<br/>9 bảng chiều]
    C --> D[run_dbt_fact_month<br/>fact + reject theo tháng]
    D --> E[run_dbt_olap_bi<br/>cube + 21 bảng BI + test]
    E --> F[export_parquet]
    F --> G[Power BI]
```

Quy trình thiên về ELT: DuckDB đọc thẳng file Parquet, mọi phép biến đổi là SQL của dbt chạy trong kho; Mage chỉ điều phối thứ tự các khối và ghi nhật ký (`etl.run_log`). Mô hình dữ liệu là lược đồ sao: bảng sự kiện `fact_trip` với 12 khóa chiều (ngày, giờ, khu vực đóng hai vai trò đón và trả) và 14 số đo.

## Chạy nhanh (Windows, ít đụng terminal)

Cần Docker Desktop, 8 GB RAM trở lên và khoảng 25 GB ổ đĩa trống.

1. Cài [Docker Desktop](https://www.docker.com/products/docker-desktop) và mở nó.
2. Nhấp đúp `TAI_DU_LIEU.bat` (tải 24 file Parquet và bảng khu vực vào `data/landing`), rồi `KHOI_DONG.bat`.
3. Trên trang http://localhost:6789: **Pipelines → `tlc_dwh` → Triggers → Run@once**. Pipeline tự dựng kho, chạy toàn bộ test dbt và xuất Parquet vào `data/export_parquet`.

Hướng dẫn từng bước, cách đọc kết quả, cách xử lý lỗi: [`HUONG_DAN_CHAY_LAI.txt`](HUONG_DAN_CHAY_LAI.txt). Muốn chạy từng lệnh dbt để kiểm từng bước: [`docs/README_mage_dbt.md`](docs/README_mage_dbt.md). Mac hoặc Linux: `docker compose up -d --build`, rồi làm như bước 3 và tải dữ liệu theo [`data/landing/README.md`](data/landing/README.md).

Kết quả đúng khi xong: 88.281.614 dòng trong `fact_trip`, 1.610.708 dòng trong `reject_trip`, mọi test dbt đạt (`ERROR=0`).

## Cấu trúc thư mục

| Thư mục / file | Nội dung |
| --- | --- |
| `docker-compose.yml`, `Dockerfile`, `requirements.txt`, `.env` | Container Mage 0.9.73 trên Python 3.11 kèm dbt-core 1.12.7, dbt-duckdb 1.12.0, duckdb 1.5.5; `requirements.txt` ghim toàn bộ thư viện; `.env` giới hạn bộ nhớ DuckDB |
| `TAI_DU_LIEU.bat`, `KHOI_DONG.bat`, `DUNG.bat` | Tải dữ liệu, bật và tắt Mage |
| `mage_orchestrator/` | Pipeline `tlc_dwh` gồm 5 khối |
| `dbt_transformer/` | Model dbt (`staging`, `dds`, `olap`, `bi`), macro, 8 test riêng trong `tests/`, `profiles.yml` |
| `data/landing/` | Dữ liệu đầu vào; chứa 2 file số chuẩn `baseline_*.csv` để test đối chiếu |
| `powerbi/` | Bộ sinh dashboard 12 trang bằng code (PBIR), truy vấn nạp Parquet, tọa độ khu vực |
| `docs/` | Tài liệu kỹ thuật từng bước |
| `ssis/` | Bản dự phòng cũ bằng SSIS và SQL Server (không cần cho bản chính) |

## Dashboard Power BI

File `TLC_Dashboard.pbix` không nằm trong mã nguồn vì nặng (dữ liệu nằm sẵn bên trong); tải ở mục Releases của repo nếu có, mở bằng Power BI Desktop là xem được ngay. Muốn dựng lại từ đầu: nạp Parquet theo `powerbi/load_parquet_queries.txt`, rồi sinh 12 trang theo `powerbi/pbir/README_dashboard_code.md`.

## Nguồn dữ liệu và giới hạn

- Dữ liệu chuyến đi: [NYC TLC Trip Record Data](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page), file Parquet theo tháng, không được phân phối lại trong repo. Bảng khu vực lấy từ `taxi_zone_lookup.csv` của TLC.
- Chỉ có một hệ thống nguồn; các bảng chiều chưa lưu lịch sử thay đổi (không có SCD).
- Chạy trên một máy bằng DuckDB; chưa thử ở quy mô nhiều máy.
- Dữ liệu cập nhật theo lô: chạy lại pipeline rồi Refresh trong Power BI, không có thời gian thực.

## Giấy phép

Mã nguồn theo giấy phép MIT (xem `LICENSE`). Dữ liệu thuộc NYC TLC.
