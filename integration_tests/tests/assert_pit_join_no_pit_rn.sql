{#
    Verifies that the _pit_rn internal column is NOT present in pit_join output.

    After the EDGE 2 fix, pit_join enumerates output columns explicitly,
    excluding _pit_rn. This test confirms the column is absent.

    This singular test PASSES if _pit_rn is NOT in the output (returns zero rows).
    It FAILS if _pit_rn IS found (returns a row).
#}

select 1 as failure_indicator
from information_schema.columns
where table_name = 'pit_join_result'
  and column_name = '_pit_rn'
