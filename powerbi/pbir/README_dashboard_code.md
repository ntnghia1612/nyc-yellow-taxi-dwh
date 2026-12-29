# Dashboard Power BI bằng code (PBIR)

Gói này tạo sẵn 12 trang dashboard (bộ lọc Năm/Tháng/Quận ở cột trái, thẻ số, biểu đồ, bảng, ma trận có tô màu, bản đồ bong bóng, trang OLAP) cùng một theme màu riêng (nền xám nhạt, thẻ trắng bo góc, một màu xanh nhấn cùng các sắc xanh nhạt và xám, chỉ thêm một màu cam nhạt cho chuỗi thứ hai).
JSON của mọi trang đã được kiểm với schema chính thức của Microsoft (`validate_report.py`) và đã mở, xuất PDF trong Power BI Desktop. Nếu Desktop báo lỗi, mở một issue kèm ảnh chụp màn hình.

## Cách dùng (khoảng 5 phút)

1. Power BI Desktop: File, Options and settings, Options, Preview features. Bật "Power BI Project (.pbip) save option" và "Store reports using enhanced metadata format (PBIR)". Khởi động lại Desktop.
2. Mở file báo cáo hiện có (đã nạp Parquet, đã tạo DimMonth, DimBorough, DimRatecode và các quan hệ). File, Save as, chọn kiểu `.pbip`, tạo thư mục trống `<thư mục dự án>\powerbi\TLC_Dashboard`, tên `TLC_Dashboard`. Đóng Desktop.
3. Trong thư mục vừa tạo sẽ có `TLC_Dashboard.Report` và `TLC_Dashboard.SemanticModel`. Mở `TLC_Dashboard.Report`: xóa thư mục `definition`, rồi chép vào đó `definition` và `StaticResources` từ `TLC_Dashboard.Report` trong gói này (thư mục `out`). Giữ nguyên `definition.pbir` và `.platform` của Desktop (nếu `definition.pbir` của bạn có tên mô hình khác thì giữ của bạn). Lần cập nhật sau cũng làm đúng như vậy: xóa hẳn `definition` cũ trước khi chép, nếu không các hình cũ còn sót lại sẽ đè lên bản mới.
4. Mở `TLC_Dashboard.pbip` bằng Desktop. Các thẻ giá trung bình (trang 1) và tách hiệu ứng lượng, giá (trang 10) dùng measure có sẵn trong bảng `_Do_luong` của mô hình (Gia_moi_chuyen, Doanh_thu_thang, Doanh_thu_doi, Hieu_ung_luong, Hieu_ung_gia). Nếu thiếu measure nào hoặc tên khác, dùng bản `out_noext` (không phụ thuộc measure).
5. File, Save as `.pbix` khi muốn có file thường; xuất PDF: File, Export, Export to PDF.

Chỉ muốn đổi giao diện trang hiện có: View, Themes, Browse for themes, chọn `StaticResources\RegisteredResources\TLC_theme.json`.

## Tên bảng, cột mà dashboard dùng (phải khớp mô hình dữ liệu)

| Bảng | Cột dùng |
| --- | --- |
| DimMonth | year, month_num, Nhan (sắp theo ym), ym, mi |
| DimBorough | borough |
| a01_day, a01_month | d, trips, passengers |
| a02_vendor_year/month/day/hour | borough, vendor, revenue_usd, yr/ym/d/hr |
| a03_payment_borough_month | borough, payment, trips |
| a04_events | hr, dow, pickups, dropoffs (có ym) |
| a05_group_rate_distance | passenger_group, ratecode, distance_band, trips |
| a06_borough_kpi, a06_borough_month | borough, trips, revenue_usd, avg_total_usd, avg_distance_mi, avg_speed_mph |
| a07_top_routes, a07_top_routes_by_borough | pu_zone, do_zone, pu_borough, trips, revenue_usd, avg_distance_mi, rk |
| a08_revenue_components, a08_long | total, trips; borough, yr, thanh_phan, so_tien |
| a09_ratecode_tip_speed | ratecode, pct_card, tip_pct_of_fare, avg_speed_mph, avg_minutes |
| a10_month_components, a10_long | trips_fare, revenue_usd, total_pt; thanh_phan, tien_moi_chuyen |
| a11_month_mix, a12_mom_yoy | ratecode, trips; *_mom_pct, *_yoy_pct |
| a13_zone_volume, taxi_zone_centroids | LocationID, Zone, Borough, pickups, dropoffs; zone, lat, lon |
| olap_cube_trip | date_level, yr, qtr, borough, ratecode, payment_group, vendor, trips, revenue_fare_ok |

Quan hệ cần có (một chiều, từ chiều sang bảng bi): DimMonth[ym] tới cột `ym` của a02_vendor_month, a03, a04_events, a06_borough_month, a10_month_components, a10_long, a11, a12, a01_month; DimBorough[borough] tới `borough`/`pu_borough` của các bảng a02, a03, a06, a08, a08_long, a11, a07_by_borough; taxi_zone_centroids[LocationID] tới a13[LocationID]. Thiếu quan hệ nào thì biểu đồ đó hiện cùng một số cho mọi tháng hoặc quận: thêm quan hệ là hết.

## Bộ lọc nào áp dụng cho trang nào

Trang 1, 2, 3, 4, 6, 8, 10 có ba bộ lọc bên trái (đồng bộ giữa các trang). Các biểu đồ lấy từ bảng theo ngày (a01_day, a02_vendor_day) hoặc bảng theo năm không đổi theo bộ lọc Tháng; ghi chú từng trang ở khung "Cách đọc". Trang 5, 7, 9, 11, 12 là toàn kỳ, không có bộ lọc.

## Cổng đối chiếu (B7)

Trang 1 khi chưa lọc: tổng chuyến 88.281.614. Trang 12 thẻ "Tổng số chuyến (cấp All)" cũng phải bằng số này. Chọn Năm 2024: 40.548.366; 2025: 47.733.248. Trang 6: Manhattan 76.998.052 chuyến. Trang 7: tuyến đầu bảng Upper East Side South đến Upper East Side North 576.091 chuyến.

## Sửa bố cục, màu, thêm biểu đồ bằng code

`python gen_report.py <thư_mục_ra>` sinh lại toàn bộ; sửa hàm `pages()` (mỗi hàng là danh sách biểu đồ với tỷ lệ rộng) và `PALETTE`/`theme()` cho màu. `python validate_report.py <thư_mục_ra>` kiểm JSON (cần `pip install jsonschema referencing`, có mạng).
