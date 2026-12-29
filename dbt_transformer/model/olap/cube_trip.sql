-- Cube OLAP theo mẫu seminar 3: ROLLUP trên thời gian (Năm > Quý > Tháng > Ngày), CUBE trên bốn chiều còn lại.
--   * date_level: All | Year | Quarter | Month | Day
--   * chiều không dùng ở dòng đó nhận 'ALL' (thời gian: yr/qtr/mth/d để NULL ở cấp cao hơn)
--   * grouping_id: bitmask của 8 cột (1 = cột đã gộp), dùng để lọc đúng một tổ hợp
-- KHI ĐỌC CUBE phải ghim date_level và đặt chiều không dùng về 'ALL', nếu không các dòng khác cấp bị cộng trùng.
with c as (
    select
        yr, qtr, mth, d, borough, ratecode, payment_group, vendor,
        grouping(yr) as g_yr, grouping(qtr) as g_qtr, grouping(mth) as g_mth, grouping(d) as g_d,
        grouping(borough) as g_borough, grouping(ratecode) as g_ratecode,
        grouping(payment_group) as g_payment, grouping(vendor) as g_vendor,
        sum(trips)           as trips,
        sum(trips_fare)      as trips_fare,
        sum(passengers)      as passengers,
        sum(revenue_fare_ok) as revenue_fare_ok,
        sum(fare_sum)        as fare_sum,
        sum(tip_card)        as tip_card,
        sum(fare_card)       as fare_card,
        sum(distance_sum)    as distance_sum,
        sum(trips_dist)      as trips_dist,
        sum(speed_miles)     as speed_miles,
        sum(speed_hours)     as speed_hours,
        sum(minutes_sum)     as minutes_sum,
        sum(trips_minutes)   as trips_minutes
    from {{ ref('cube_base') }}
    group by rollup (yr, qtr, mth, d), cube (borough, ratecode, payment_group, vendor)
)
select
    case when g_d = 0 then 'Day' when g_mth = 0 then 'Month' when g_qtr = 0 then 'Quarter'
         when g_yr = 0 then 'Year' else 'All' end                         as date_level,
    yr, qtr, mth, d,
    case when g_borough = 1   then 'ALL' else borough       end          as borough,
    case when g_ratecode = 1  then 'ALL' else ratecode      end          as ratecode,
    case when g_payment = 1   then 'ALL' else payment_group end          as payment_group,
    case when g_vendor = 1    then 'ALL' else vendor        end          as vendor,
    g_yr * 128 + g_qtr * 64 + g_mth * 32 + g_d * 16 + g_borough * 8 + g_ratecode * 4 + g_payment * 2 + g_vendor as grouping_id,
    trips, trips_fare, passengers, revenue_fare_ok, fare_sum, tip_card, fare_card,
    distance_sum, trips_dist, speed_miles, speed_hours, minutes_sum, trips_minutes
from c
