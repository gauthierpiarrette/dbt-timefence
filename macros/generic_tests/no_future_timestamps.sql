{% test no_future_timestamps(model, column_name, reference_time=none) %}
{#
    Asserts that no values in the specified column are in the future.

    Catches cases where getdate()/now() was used at query time, producing
    timestamps that leak "current time" into feature pipelines.

    Args:
        model: The model or ref to test (automatically provided by dbt).
        column_name: The timestamp column to check (automatically provided by dbt
                     when test is defined at column level).
        reference_time: Optional SQL expression for the reference cutoff.
                        Defaults to current_timestamp if not provided.
                        Must be a valid SQL expression. Use cast() for
                        cross-database compatibility:
                          cast('2024-06-01' as timestamp)

    Usage (column-level):
        models:
          - name: user_features
            columns:
              - name: feature_time
                data_tests:
                  - timefence.no_future_timestamps

    Usage (with explicit reference time):
        models:
          - name: user_features
            columns:
              - name: feature_time
                data_tests:
                  - timefence.no_future_timestamps:
                      arguments:
                        reference_time: "cast('2024-06-01' as timestamp)"
#}

select
    {{ column_name }} as timestamp_value
from {{ model }}
where {{ column_name }} > {% if reference_time is not none %}{{ reference_time }}{% else %}{{ dbt.current_timestamp() }}{% endif %}

{% endtest %}
