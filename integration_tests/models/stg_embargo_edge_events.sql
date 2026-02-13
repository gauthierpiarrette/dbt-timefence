select
    entity_id,
    cast(feature_time as timestamp) as feature_time,
    cast(label_time as timestamp) as label_time
from {{ ref('seed_embargo_edge_events') }}
