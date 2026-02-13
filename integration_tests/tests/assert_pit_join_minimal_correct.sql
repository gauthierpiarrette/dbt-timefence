{#
    Verifies the pit_join macro works correctly with a minimal right model
    that has only entity_key + feature_time (no extra feature columns).

    This exercises the near-empty filtered_cols case — the only non-key
    column from the right model is feature_time itself.

    This singular test PASSES if actual matches expected (returns zero rows).
    It FAILS if there are differences (returns the differing rows).
#}

with actual as (
    select
        user_id,
        label_time,
        label_value,
        feature_time
    from {{ ref('pit_join_minimal_result') }}
),

expected as (
    select
        user_id,
        cast(label_time as timestamp) as label_time,
        label_value,
        cast(feature_time as timestamp) as feature_time
    from {{ ref('seed_pit_expected_minimal') }}
),

extra_rows as (
    select 'extra' as diff_type, e.* from (
        select * from actual
        except
        select * from expected
    ) e
),

missing_rows as (
    select 'missing' as diff_type, m.* from (
        select * from expected
        except
        select * from actual
    ) m
)

select * from extra_rows
union all
select * from missing_rows
