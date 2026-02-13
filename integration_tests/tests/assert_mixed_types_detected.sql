{#
    Verifies that stg_mixed_types has columns of different temporal types.
    This confirms our test data is set up correctly for the
    temporal_types_compatible expect_fail test.

    This singular test PASSES if different types ARE found.
    It FAILS (returns rows) if all types are the same.
#}

with type_check as (
    select count(distinct data_type) as type_count
    from information_schema.columns
    where table_name = 'stg_mixed_types'
      and column_name in ('ts_col', 'date_col')
)

select 1 as failure_indicator
from type_check
where type_count <= 1
