{% test no_temporal_leakage(model, feature_time, label_time, embargo_datepart='day', embargo_interval=0) %}
{#
    Detects temporal leakage: rows where a feature timestamp is at or after
    the label timestamp (minus an optional embargo window).

    If any row has feature data from the future relative to its label, that row
    represents a data leakage risk in ML training pipelines.

    Args:
        model: The model or ref to test (automatically provided by dbt).
        feature_time: Column name containing the feature timestamp.
        label_time: Column name containing the label/target timestamp.
        embargo_datepart: Date part for the embargo window (default: 'day').
                          Accepts: 'day', 'hour', 'minute', 'second'.
        embargo_interval: Number of dateparts to subtract as embargo (default: 0).
                          Example: embargo_datepart='day', embargo_interval=1
                          means features must be at least 1 day before the label.

    Usage:
        models:
          - name: training_features
            data_tests:
              - timefence.no_temporal_leakage:
                  arguments:
                    feature_time: feature_updated_at
                    label_time: label_time
                    embargo_datepart: day
                    embargo_interval: 1
#}

select
    {{ feature_time }} as feature_time,
    {{ label_time }} as label_time,
    {{ dbt.dateadd(embargo_datepart, -1 * embargo_interval, label_time) }} as adjusted_label_time
from {{ model }}
where {{ feature_time }} >= {{ dbt.dateadd(embargo_datepart, -1 * embargo_interval, label_time) }}

{% endtest %}
