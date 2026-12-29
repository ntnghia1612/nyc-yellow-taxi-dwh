-- 01/01/2024 đến 31/01/2026 (762 ngày) + dòng Unknown. dow_num: 0 = Chủ nhật (dayofweek của DuckDB).
with hol (d, holiday_name) as (
    values
    (date '2024-01-01', 'New Year'), (date '2024-01-15', 'MLK Day'), (date '2024-02-19', 'Presidents Day'),
    (date '2024-05-27', 'Memorial Day'), (date '2024-06-19', 'Juneteenth'), (date '2024-07-04', 'Independence Day'),
    (date '2024-09-02', 'Labor Day'), (date '2024-10-14', 'Columbus Day'), (date '2024-11-11', 'Veterans Day'),
    (date '2024-11-28', 'Thanksgiving'), (date '2024-12-25', 'Christmas'),
    (date '2025-01-01', 'New Year'), (date '2025-01-20', 'MLK Day'), (date '2025-02-17', 'Presidents Day'),
    (date '2025-05-26', 'Memorial Day'), (date '2025-06-19', 'Juneteenth'), (date '2025-07-04', 'Independence Day'),
    (date '2025-09-01', 'Labor Day'), (date '2025-10-13', 'Columbus Day'), (date '2025-11-11', 'Veterans Day'),
    (date '2025-11-27', 'Thanksgiving'), (date '2025-12-25', 'Christmas'),
    (date '2026-01-01', 'New Year'), (date '2026-01-19', 'MLK Day')
),
cal as (
    select cast(r.range as date) as d from range(date '2024-01-01', date '2026-02-01', interval 1 day) as r
)
select cast(year(c.d) * 10000 + month(c.d) * 100 + day(c.d) as integer) as date_key,
       c.d                                  as full_date,
       cast(dayofweek(c.d) as smallint)     as dow_num,
       dayname(c.d)                         as day_name,
       dayofweek(c.d) in (0, 6)             as is_weekend,
       cast(weekofyear(c.d) as smallint)    as week_of_year,
       cast(month(c.d) as smallint)         as month_num,
       monthname(c.d)                       as month_name,
       cast(quarter(c.d) as smallint)       as quarter,
       cast(year(c.d) as smallint)          as year,
       strftime(c.d, '%Y-%m')               as year_month,
       h.holiday_name is not null           as is_holiday,
       h.holiday_name                       as holiday_name
from cal as c
left join hol as h on h.d = c.d
union all
select -1, cast(null as date), cast(null as smallint), 'Unknown', cast(null as boolean), cast(null as smallint),
       cast(null as smallint), 'Unknown', cast(null as smallint), cast(null as smallint), 'Unknown', false, cast(null as varchar)
