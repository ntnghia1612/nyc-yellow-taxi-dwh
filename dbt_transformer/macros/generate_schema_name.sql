{# Dùng đúng tên schema khai báo (stage/dds/olap/bi), không ghép thêm tiền tố của target #}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}{{ target.schema }}{%- else -%}{{ custom_schema_name | trim }}{%- endif -%}
{%- endmacro %}
