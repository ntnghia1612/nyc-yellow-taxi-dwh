{{ config(
    materialized = 'incremental',
    incremental_strategy = 'append',
    on_schema_change = 'fail',
    pre_hook = "{% if is_incremental() %}delete from {{ this }} where src_month in ({{ months_in_list() }}){% endif %}"
) }}
-- Dòng bị loại theo quy tắc nghiệp vụ, cùng cột với staging và thêm lý do (thứ tự lý do như dds.v_reject_trip của DuckDB cũ).
select s.*,
       case when s.tpep_pickup_datetime < timestamp '2024-01-01' or s.tpep_pickup_datetime >= timestamp '2026-01-01' then 'ngoài 2024-2025'
            when s.tpep_dropoff_datetime < s.tpep_pickup_datetime then 'trả trước đón'
            when s.total_amount < 0 then 'tổng tiền âm'
            when s.payment_type = 6 then 'chuyến hủy'
            else 'cước <= 0 (không phải Flex Fare) hoặc thiếu giá trị' end as reject_reason
from {{ ref('stg_yellow_trips') }} as s
where not coalesce({{ clean_condition('s') }}, false)
