select
    user_id,
    cast(feature_time as timestamp) as feature_time
from {{ ref('seed_pit_features_minimal') }}
