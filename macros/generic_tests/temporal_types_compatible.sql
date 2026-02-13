{% test temporal_types_compatible(model, columns) %}
{#
    Verifies that all specified columns share the same temporal type category.

    Catches silent type coercions (e.g., TIMESTAMPTZ compared to DATE) that
    can cause subtle bugs in temporal joins and windowed aggregations.

    This test runs at Jinja compile time using adapter.get_columns_in_relation()
    and generates static SQL. It works on all warehouses without querying
    information_schema directly.

    Args:
        model: The model or ref to test (automatically provided by dbt).
        columns: List of column names that should all be the same temporal type.
                 Must contain at least one column.

    Fail-safe behavior:
        - Empty columns list: raises a compilation error.
        - Model not materialized (no columns returned): test FAILS with a
          clear error message instead of silently passing.
        - Column name not found in model: test FAILS with a message listing
          the missing column(s) and available columns.

    Usage:
        models:
          - name: training_features
            data_tests:
              - timefence.temporal_types_compatible:
                  arguments:
                    columns:
                      - feature_updated_at
                      - label_time
                      - event_date
#}

{#-- Guard: columns list must not be empty (this is a config error, safe at parse time) --#}
{%- if columns | length == 0 -%}
    {{ exceptions.raise_compiler_error(
        "timefence.temporal_types_compatible: `columns` list must not be empty. "
        ~ "Provide at least one column name."
    ) }}
{%- endif -%}

{#-- Introspect column types at Jinja compile time --#}
{%- set all_columns = adapter.get_columns_in_relation(model) -%}

{#-- Fail-safe: if model is not introspectable, generate a row so the test FAILS
     instead of silently passing. --#}
{%- if all_columns | length == 0 -%}

    select
        cast('ERROR' as {{ dbt.type_string() }}) as column_name,
        cast('Could not introspect model. Is it materialized? Run dbt run first, then dbt test.' as {{ dbt.type_string() }}) as column_dtype,
        cast('error' as {{ dbt.type_string() }}) as type_category

{%- else -%}

{#-- Build a lookup of column_name (uppercased) -> dtype --#}
{%- set col_lookup = {} -%}
{%- for col in all_columns -%}
    {%- do col_lookup.update({col.name | upper: col.dtype}) -%}
{%- endfor -%}

{#-- Check for missing columns --#}
{%- set missing_cols = [] -%}
{%- for col_name in columns -%}
    {%- if col_name | upper not in col_lookup -%}
        {%- do missing_cols.append(col_name) -%}
    {%- endif -%}
{%- endfor -%}

{#-- Fail-safe: if any requested column doesn't exist, generate rows so the test FAILS
     with actionable information about which columns were not found. --#}
{%- if missing_cols | length > 0 -%}

    {%- for col_name in missing_cols %}
    select
        cast('{{ col_name }}' as {{ dbt.type_string() }}) as column_name,
        cast('NOT FOUND' as {{ dbt.type_string() }}) as column_dtype,
        cast('Column not found in model. Available: {{ col_lookup.keys() | list | join(", ") }}' as {{ dbt.type_string() }}) as type_category
    {{ "union all" if not loop.last else "" }}
    {%- endfor -%}

{%- else -%}

{#-- Categorize each requested column --#}
{%- set categories = [] -%}
{%- for col_name in columns -%}
    {%- set dtype = col_lookup.get(col_name | upper, 'UNKNOWN') -%}
    {%- set category = timefence._categorize_temporal_type(dtype) -%}
    {%- do categories.append({'column': col_name, 'dtype': dtype, 'category': category}) -%}
{%- endfor -%}

{#-- Check if all categories match --#}
{%- set first_category = categories[0].category if categories | length > 0 else 'none' -%}
{%- set has_mismatch = [] -%}
{%- for item in categories -%}
    {%- if item.category != first_category -%}
        {%- do has_mismatch.append(true) -%}
    {%- endif -%}
{%- endfor -%}

{#-- Generate SQL: rows if mismatch (test fails), empty if match (test passes) --#}
{%- if has_mismatch | length > 0 -%}
    {%- for item in categories %}
    select
        cast('{{ item.column }}' as {{ dbt.type_string() }}) as column_name,
        cast('{{ item.dtype }}' as {{ dbt.type_string() }}) as column_dtype,
        cast('{{ item.category }}' as {{ dbt.type_string() }}) as type_category
    {{ "union all" if not loop.last else "" }}
    {%- endfor -%}
{%- else -%}
    select
        cast(null as {{ dbt.type_string() }}) as column_name,
        cast(null as {{ dbt.type_string() }}) as column_dtype,
        cast(null as {{ dbt.type_string() }}) as type_category
    where 1 = 0
{%- endif -%}

{%- endif -%}{# end missing_cols check #}
{%- endif -%}{# end all_columns check #}

{% endtest %}
