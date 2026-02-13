{% macro _categorize_temporal_type(dtype) %}

    {{ return(adapter.dispatch('_categorize_temporal_type', 'timefence')(dtype)) }}

{% endmacro %}

{% macro default___categorize_temporal_type(dtype) %}
{#
    Normalizes a warehouse-specific data type string into a temporal category.

    Returns one of:
      - 'timestamptz'  (timestamp with time zone awareness)
      - 'timestamp'    (timestamp without time zone / naive)
      - 'date'         (date only, no time component)
      - 'other'        (non-temporal or unrecognized type)

    Known mappings by warehouse:
      Postgres/Redshift: 'timestamp with time zone'    -> timestamptz
                         'timestamp without time zone'  -> timestamp
                         'date'                         -> date
      Snowflake:         'TIMESTAMP_TZ'                 -> timestamptz
                         'TIMESTAMP_LTZ'                -> timestamptz
                         'TIMESTAMP_NTZ'                -> timestamp
                         'DATE'                         -> date
      BigQuery:          'TIMESTAMP'                    -> timestamp
                         'DATETIME'                     -> timestamp
                         'DATE'                         -> date
      DuckDB:            'TIMESTAMP WITH TIME ZONE'     -> timestamptz
                         'TIMESTAMPTZ'                  -> timestamptz
                         'TIMESTAMP'                    -> timestamp
                         'DATE'                         -> date
      Databricks:        'TIMESTAMP'                    -> timestamp
                         'TIMESTAMP_NTZ'                -> timestamp
                         'DATE'                         -> date
#}

    {#-- Strip nullability suffixes (e.g., "TIMESTAMP NOT NULL" on Databricks/Fusion)
         and normalize to uppercase for matching. --#}
    {%- set dt = dtype | upper | trim | replace(' NOT NULL', '') | replace(' NULL', '') | trim -%}

    {%- if dt in (
        'TIMESTAMP WITH TIME ZONE',
        'TIMESTAMPTZ',
        'TIMESTAMP_TZ',
        'TIMESTAMP_LTZ'
    ) -%}
        {{ return('timestamptz') }}
    {%- elif dt in (
        'TIMESTAMP WITHOUT TIME ZONE',
        'TIMESTAMP',
        'TIMESTAMP_NTZ',
        'DATETIME'
    ) -%}
        {{ return('timestamp') }}
    {%- elif dt == 'DATE' -%}
        {{ return('date') }}
    {%- else -%}
        {{ return('other') }}
    {%- endif -%}

{% endmacro %}
