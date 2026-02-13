{% macro pit_join(left_model, right_model, entity_key, left_time, right_time, embargo_datepart='day', embargo_interval=0) %}

    {{ return(adapter.dispatch('pit_join', 'timefence')(left_model, right_model, entity_key, left_time, right_time, embargo_datepart, embargo_interval)) }}

{% endmacro %}

{% macro default__pit_join(left_model, right_model, entity_key, left_time, right_time, embargo_datepart, embargo_interval) %}
{#
    Point-in-time correct join using ROW_NUMBER.

    For each row in the left model (labels), finds the most recent row in the
    right model (features) that is strictly before left_time minus embargo,
    matching on entity_key.

    Works on all warehouses (Postgres, Snowflake, BigQuery, DuckDB, Redshift,
    Databricks) because it uses standard ROW_NUMBER window function.

    Args:
        left_model: ref() to the left (labels/targets) table.
        right_model: ref() to the right (features) table.
        entity_key: Join key column name (string) or list of column names for
                    composite keys (e.g., ['user_id', 'account_id']).
        left_time: Column name for the label timestamp in the left model.
        right_time: Column name for the feature timestamp in the right model.
        embargo_datepart: Date part for embargo window (default: 'day').
        embargo_interval: Number of dateparts for embargo (default: 0).

    Returns:
        A SELECT statement producing one row per (entity, left_time) with all
        columns from both left and right models. The internal _pit_rn column
        is excluded from the output when column introspection is available.

    Usage:
        -- models/training_set.sql
        with pit as (
            {{ timefence.pit_join(
                left_model  = ref('labels'),
                right_model = ref('user_features'),
                entity_key  = 'user_id',
                left_time   = 'label_time',
                right_time  = 'feature_time',
                embargo_datepart = 'day',
                embargo_interval = 1
            ) }}
        )
        select
            user_id,
            label_time,
            label_value,
            feature_1,
            feature_2
        from pit

    Notes:
        - Uses INNER JOIN: left rows with no matching right row are excluded.
          Wrap in a LEFT JOIN in your model if you need to preserve all labels.
        - Both models' columns are included. Select specific columns in your
          outer query to avoid ambiguity on shared column names (e.g., entity_key).
        - Internal columns prefixed with _pit_ are reserved.
#}

{%- set keys = [entity_key] if entity_key is string else entity_key -%}

{#-- Introspect columns from both models --#}
{%- set left_columns = adapter.get_columns_in_relation(left_model) -%}
{%- set right_columns = adapter.get_columns_in_relation(right_model) -%}

{#-- Filter out entity key columns from the right model --#}
{%- set key_set = keys | map('upper') | list -%}
{%- set filtered_cols = [] -%}
{%- for col in right_columns -%}
    {%- if col.name | upper not in key_set -%}
        {%- do filtered_cols.append(col.name) -%}
    {%- endif -%}
{%- endfor -%}

{#-- When both models are introspectable, enumerate output columns to exclude
     _pit_rn and quote identifiers. Falls back to select * on first run when
     upstream models have not yet been materialized. --#}
{%- set can_enumerate = (left_columns | length > 0) and (right_columns | length > 0) -%}

{%- if can_enumerate -%}
select
    {%- for col in left_columns %}
    {{ adapter.quote(col.name) }}{{ "," if not loop.last or filtered_cols | length > 0 }}
    {%- endfor %}
    {%- for col_name in filtered_cols %}
    {{ adapter.quote(col_name) }}{{ "," if not loop.last }}
    {%- endfor %}
{%- else -%}
select *
{%- endif %}
from (
    select
        _pit_l.*,
        {%- if filtered_cols | length > 0 %}
        {%- for col_name in filtered_cols %}
        _pit_r.{{ adapter.quote(col_name) }}{{ "," if not loop.last }}
        {%- endfor %},
        {%- endif %}
        row_number() over (
            partition by
                {%- for key in keys %}
                _pit_l.{{ key }}{{ "," if not loop.last }}
                {%- endfor %},
                _pit_l.{{ left_time }}
            order by _pit_r.{{ right_time }} desc
        ) as _pit_rn
    from {{ left_model }} as _pit_l
    inner join {{ right_model }} as _pit_r
        on
        {%- for key in keys %}
            _pit_l.{{ key }} = _pit_r.{{ key }}{{ " and" if not loop.last }}
        {%- endfor %}
    where _pit_r.{{ right_time }}
        < {{ dbt.dateadd(embargo_datepart, -1 * embargo_interval, '_pit_l.' ~ left_time) }}
) as _pit_ranked
where _pit_rn = 1

{% endmacro %}
