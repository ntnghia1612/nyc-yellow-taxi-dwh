{# Danh sách 24 tháng nguồn #}
{% macro all_months() %}
    {%- set out = [] -%}
    {%- for y in [2024, 2025] -%}
        {%- for m in range(1, 13) -%}
            {%- do out.append("{}-{:02d}".format(y, m)) -%}
        {%- endfor -%}
    {%- endfor -%}
    {{ return(out) }}
{% endmacro %}

{# Tháng được chọn: biến months, rỗng thì lấy đủ 24 tháng #}
{% macro selected_months() %}
    {%- set v = var('months', []) -%}
    {%- if v | length == 0 -%}{{ return(all_months()) }}{%- else -%}{{ return(v) }}{%- endif -%}
{% endmacro %}

{# 'yyyy-mm','yyyy-mm',... dùng cho mệnh đề IN #}
{% macro months_in_list() %}
    {%- set q = [] -%}
    {%- for m in selected_months() -%}{%- do q.append("'" ~ m ~ "'") -%}{%- endfor -%}
    {{ return(q | join(', ')) }}
{% endmacro %}

{# Danh sách đường dẫn parquet của các tháng được chọn #}
{% macro parquet_files() %}
    {%- set files = [] -%}
    {%- for m in selected_months() -%}
        {%- do files.append("'" ~ var('landing_dir') ~ "/" ~ var('parquet_pattern').replace('{month}', m) ~ "'") -%}
    {%- endfor -%}
    {{ return(files | join(', ')) }}
{% endmacro %}

{# Quy tắc GIỮ LẠI một dòng (cùng quy tắc stage.v_yellow_clean của bản SSIS và profile.v_yellow_clean của DuckDB cũ) #}
{% macro clean_condition(a) %}
(    {{ a }}.tpep_pickup_datetime >= timestamp '2024-01-01'
 and {{ a }}.tpep_pickup_datetime <  timestamp '2026-01-01'
 and {{ a }}.tpep_dropoff_datetime >= {{ a }}.tpep_pickup_datetime
 and {{ a }}.total_amount >= 0
 and coalesce({{ a }}.payment_type, -1) <> 6
 and ({{ a }}.fare_amount > 0 or {{ a }}.payment_type = 0))
{% endmacro %}
