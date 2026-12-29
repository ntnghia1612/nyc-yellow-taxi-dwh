-- Chạy đủ 24 tháng: fact phải đúng 88.281.614 dòng và bảng loại đúng 1.610.708 dòng (số chuẩn của DDS DuckDB cũ).
-- Khi chỉ chạy một vài tháng (var months khác rỗng) test này bỏ qua.
{% if var('months', []) | length == 0 %}
select 'fact_trip' as bang, count(*) as so_dong, 88281614 as ky_vong from {{ ref('fact_trip') }} having count(*) <> 88281614
union all
select 'reject_trip', count(*), 1610708 from {{ ref('reject_trip') }} having count(*) <> 1610708
{% else %}
select 'bo qua' as bang, 0 as so_dong, 0 as ky_vong where false
{% endif %}
