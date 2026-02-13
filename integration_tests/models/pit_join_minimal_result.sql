{{ timefence.pit_join(
    left_model  = ref('stg_pit_labels'),
    right_model = ref('stg_pit_features_minimal'),
    entity_key  = 'user_id',
    left_time   = 'label_time',
    right_time  = 'feature_time',
    embargo_datepart = 'day',
    embargo_interval = 0
) }}
