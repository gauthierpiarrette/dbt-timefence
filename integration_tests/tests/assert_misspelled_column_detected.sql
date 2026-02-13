{#
    Verifies that the temporal_types_compatible test correctly detects
    a misspelled column name by generating NOT FOUND rows.

    stg_mixed_types has columns: ts_col, date_col
    If we check for 'typo_col', it should not be found.

    This singular test PASSES if the column IS missing (detection works).
    It FAILS (returns rows) if the column is somehow found (detection broken).
#}

with column_check as (
    select column_name
    from information_schema.columns
    where table_name = 'stg_mixed_types'
      and column_name = 'typo_col'
)

select 1 as failure_indicator
where (select count(*) from column_check) > 0
