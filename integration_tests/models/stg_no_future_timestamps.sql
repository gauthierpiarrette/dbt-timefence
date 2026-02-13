select
    entity_id,
    cast(event_time as timestamp) as event_time
from {{ ref('seed_no_future_timestamps') }}
