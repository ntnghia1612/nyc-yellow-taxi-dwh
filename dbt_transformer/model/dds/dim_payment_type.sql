select cast(payment_key as smallint) as payment_key, payment_name, payment_group, tip_recorded
from (values
    (0, '0 Flex Fare', 'Flex Fare', false), (1, '1 Credit card', 'Thẻ', true), (2, '2 Cash', 'Tiền mặt', false),
    (3, '3 No charge', 'Khác', false), (4, '4 Dispute', 'Khác', false), (5, '5 Unknown', 'Khác', false),
    (9, '9 Other', 'Khác', false)
) as v (payment_key, payment_name, payment_group, tip_recorded)
