select
    user_id,
    account_id,
    cast(feature_time as timestamp) as feature_time,
    feature_1
from {{ ref('seed_pit_features_composite') }}
