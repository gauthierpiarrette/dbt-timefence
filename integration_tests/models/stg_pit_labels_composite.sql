select
    user_id,
    account_id,
    cast(label_time as timestamp) as label_time,
    label_value
from {{ ref('seed_pit_labels_composite') }}
