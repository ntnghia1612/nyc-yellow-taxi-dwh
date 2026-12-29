# Triển khai DWH NYC Yellow Taxi bằng Mage + dbt (DuckDB)

Làm theo thứ tự B0 đến B7. **Chỉ sang bước sau khi cổng của bước trước đạt.** Đã chạy thật ngày 15/12/2026 trên Windows với Docker Desktop: các cổng B0 đến B6 đều đạt, pipeline `tlc_dwh` chạy trọn khoảng 13 phút. Tài liệu này dành cho người muốn chạy từng lệnh dbt để kiểm tra từng bước. Muốn chạy trọn pipeline mà ít đụng terminal, xem `HUONG_DAN_CHAY_LAI.txt` ở thư mục gốc.

## Cấu trúc (giống Seminar TH BI2)

```
(thư mục gốc repo)          = /home/src trong container mage
  data/duckdb  data/export_parquet  data/landing
  dbt_transformer/model/{staging,dds,olap,bi}  snapshot  analyses  macros  tests  dbt_project.yml  profiles.yml
  mage_orchestrator/data_loaders  transformers  data_exporters  pipelines/tlc_dwh
  powerbi  docs  ssis
```
Chuẩn bị:

1. Chạy `TAI_DU_LIEU.bat` (hoặc tải tay) để có 24 file parquet và `taxi_zone_lookup.csv` trong `data/landing`. Tên file phải theo mẫu `yellow_tripdata_2024-01.parquet`; nếu khác, sửa `parquet_pattern` trong `dbt_transformer/dbt_project.yml` và biến môi trường `TLC_PARQUET_PATTERN`.
2. Hai file `baseline_month.csv` và `baseline_loc_month.csv` phải nằm trong `data/landing` (có sẵn trong repo).
3. Chạy `KHOI_DONG.bat` (hoặc `docker compose up -d --build`). `docker-compose.yml` gắn thư mục gốc vào `/home/src`; `Dockerfile` cài dbt-core 1.12.7, dbt-duckdb 1.12.0 và duckdb 1.5.5.

Mở một shell trong container cho mọi lệnh bên dưới:
```
docker compose exec mage bash
cd /home/src/dbt_transformer
```
**Đóng mọi kết nối khác tới `dw_tlc.duckdb`** (DuckDB CLI, DBeaver...) khi dbt chạy: DuckDB chỉ cho một tiến trình ghi.

## B0. Kiểm tra môi trường
```
dbt --version
dbt debug --profiles-dir .
```
**Cổng B0:** `All checks passed!`. Nếu không thấy adapter duckdb: cài `dbt-duckdb`.

## B1. Staging
```
dbt show -s check_staging_rows --profiles-dir . --limit 30
```
**Cổng B1:** 24 dòng (mỗi tháng một dòng), cột `tong` = **89.892.322**; tháng 2024-01 = 2.964.624 dòng.
Nếu báo lỗi cột `Airport_fee`/`airport_fee` hoặc `cbd_congestion_fee`: cách sửa là đọc từng file riêng rồi gộp bằng `union all by name`.

## B2. Chín bảng chiều
```
dbt run --select dim_date dim_time dim_location dim_vendor dim_ratecode dim_payment_type dim_passenger_group dim_distance_band dim_trip_flag --profiles-dir .
dbt test --select dim_date dim_time dim_location dim_vendor dim_ratecode dim_payment_type dim_passenger_group dim_distance_band dim_trip_flag assert_dim_row_counts --indirect-selection cautious --profiles-dir .
```
**Cổng B2:** mọi test PASS. Số dòng: date 763, time 1.441, location 266, trip_flag 48, vendor 5, ratecode 7, payment 7, passenger_group 4, distance_band 7.

## B3. Fact và bảng loại theo tháng
Thử một tháng trước:
```
dbt run --select fact_trip reject_trip --vars "{months: ['2024-01']}" --profiles-dir .
dbt test --select assert_stage_eq_fact_plus_reject assert_month_vs_baseline assert_no_orphan_keys --vars "{months: ['2024-01']}" --profiles-dir .
```
**Cổng B3:** tháng 2024-01 có **fact 2.928.327, loại 36.297** (cộng lại 2.964.624); ba test PASS. Chạy lại lệnh `dbt run` lần hai, số dòng không đổi (kiểm bằng `dbt show --inline "select count(*) from dds.fact_trip"`).

Sau đó để Mage chạy đủ 24 tháng (khối 3 lặp từng tháng, dừng ở tháng lỗi, chạy lại chỉ nạp tháng chưa OK):
```
cd /home/src
mage run mage_orchestrator tlc_dwh
```
Lưu ý: `assert_loc_month_vs_baseline` chỉ có nghĩa khi đã nạp đủ 24 tháng (baseline tính theo tháng đón của cả 24 file), nên khi mới nạp một vài tháng nó tự bỏ qua.
Hoặc trong giao diện Mage (`mage start mage_orchestrator`, cổng 6789) chọn pipeline `tlc_dwh`, Run pipeline now. Chạy thử vài tháng: truyền biến `months`, ví dụ `--runtime-vars '{"months": ["2024-01", "2024-02"]}'`. Thời gian đo được: nạp 24 tháng khoảng 8 phút (7 đến 57 giây mỗi tháng), dựng OLAP và BI khoảng 3 phút. `TLC_MEMORY_LIMIT` mặc định 1500MB; tăng nếu máy còn RAM: `export TLC_MEMORY_LIMIT=4GB`.
Nhật ký từng tháng nằm trong bảng `etl.run_log` của DuckDB.

## B4. Kiểm toàn bộ
Đã nằm trong khối 4 của pipeline (`dbt test`). Chạy riêng khi cần:
```
dbt test --profiles-dir .
```
**Cổng B4:** `assert_fact_totals` PASS (fact **88.281.614**, loại **1.610.708**), `assert_month_vs_baseline` và `assert_loc_month_vs_baseline` PASS (24 tháng và từng khu theo tháng khớp baseline), không khóa mồ côi.

## B5. Tầng OLAP
```
dbt run --select path:model/olap --profiles-dir .
dbt test --select assert_cube_consistency --profiles-dir .
dbt show -s olap_1_roll_up --profiles-dir . --limit 100
dbt show -s olap_2_drill_down --profiles-dir . --limit 100
dbt show -s olap_3_slice --profiles-dir . --limit 100
dbt show -s olap_4_dice --profiles-dir . --limit 100
dbt show -s olap_5_pivot --profiles-dir . --limit 100
```
**Cổng B5:** `assert_cube_consistency` PASS. Roll-up: dòng Year = 40.548.366 (2024) và 47.733.248 (2025). Hãy chụp kết quả năm phép để đưa vào báo cáo.

## B6. Lớp BI và xuất Parquet
Đã gồm trong khối 4 và 5 của pipeline. Chạy riêng:
```
dbt run --select path:model/bi --profiles-dir .
dbt test --select assert_bi_row_counts --profiles-dir .
```
Khối 5 ghi 21 file `bi_*.parquet`, `olap_cube_trip.parquet`, `dim_location.parquet`, `dim_date.parquet` vào `data\export_parquet`.
**Cổng B6:** `assert_bi_row_counts` PASS (a01_day 731, a01_month 24, a11 874, a13 265, a14 144...) và thư mục `export_parquet` có đủ 24 file `.parquet`.

## B7. Power BI (12 trang sinh bằng code)
1. Nạp dữ liệu: Get data, Parquet, từng file trong `data\export_parquet` của thư mục dự án; hoặc dán các truy vấn trong `powerbi\load_parquet_queries.txt` (tên bảng bỏ tiền tố `bi_`; `dim_date`, `dim_location`, `olap_cube_trip` giữ tên). Thêm `powerbi\taxi_zone_centroids.csv`.
2. Làm mục 2 và 3 của `ssis\README_buoc8.md` (cột `ym`, `a08_long`, `a10_long`, DimMonth, DimBorough, DimRatecode, quan hệ, bảng `_Do_luong` chứa các measure).
3. Dashboard: lưu `.pbip` rồi chép `definition` và `StaticResources` từ `powerbi\pbir\out\TLC_Dashboard.Report` (cách làm chi tiết trong `powerbi\pbir\README_dashboard_code.md`). Sửa bố cục hoặc màu: sửa `gen_report.py`, chạy lại, kiểm bằng `validate_report.py`.

**Cổng B7:** số trên dashboard khớp mục 6 của `README_buoc8.md` (2024: 40.548.366 chuyến; 2025: 47.733.248; Manhattan 76.998.052; tuyến đông nhất 576.091 chuyến); trang 12 mức All bằng 88.281.614; có ảnh chụp từng trang và bản PDF.

## Các điểm có thể phát sinh lỗi (chưa chạy thử)

| Triệu chứng | Nguyên nhân thường gặp | Cách xử lý |
| --- | --- | --- |
| `No files found` ở B1 | Tên file parquet khác mẫu | Sửa `parquet_pattern` |
| Lỗi cột `Airport_fee` hoặc lệch kiểu giữa các file | Tên cột khác hoa thường, kiểu số khác nhau giữa năm | Gửi lỗi, đọc từng file rồi `union all by name` |
| `database is locked` | Tiến trình khác đang mở `dw_tlc.duckdb` | Đóng DuckDB CLI, DBeaver, Mage notebook |
| `Out of Memory` | `TLC_MEMORY_LIMIT` thấp | Đặt `export TLC_MEMORY_LIMIT=3GB` (hoặc cao hơn) |
| `delete+insert`/`pre_hook` báo lỗi | dbt-duckdb quá cũ | `pip install -U dbt-duckdb` |
| Mage không thấy block | Mage khởi động ở thư mục khác | `mage start mage_orchestrator` từ `/home/src`; hoặc chép các block vào dự án Mage hiện có |
| Test baseline lệch ở vài tháng | Khác biệt làm tròn hoặc quy tắc nhãn | Chạy `dbt show --inline` để xem dòng lệch rồi đối chiếu với quy tắc nhãn |

## Quay lại phương án SSIS
Thư mục `ssis\` giữ nguyên các script T-SQL và README của bản SSIS + SQL Server (cổng 1 đến 6 đã đạt). Hai phiên bản dùng chung số chuẩn nên Power BI chỉ cần đổi nguồn dữ liệu.
