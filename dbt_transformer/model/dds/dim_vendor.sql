select cast(vendor_key as smallint) as vendor_key, vendor_name
from (values
    (1, 'Creative Mobile Technologies (CMT)'), (2, 'Curb Mobility (VTS)'), (6, 'Myle Technologies'),
    (7, 'Helix'), (-1, 'Unknown')
) as v (vendor_key, vendor_name)
