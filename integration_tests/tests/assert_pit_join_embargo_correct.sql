{#
    Verifies the pit_join macro correctly applies an embargo window.

    With embargo_interval=1 (day), features must be strictly before
    (label_time - 1 day). This changes which feature rows are selected
    compared to the no-embargo case.

    Key difference from no-embargo:
      - User 2, label 2024-01-15: with embargo, cutoff is 2024-01-14,
        so feature at 2024-01-14 is excluded. Most recent valid feature
        is 2024-01-10 (feature_1=400) instead of 2024-01-14 (feature_1=500).

    This singular test PASSES if actual matches expected (returns zero rows).
    It FAILS if there are differences (returns the differing rows).
#}

with actual as (
    select
        user_id,
        label_time,
        label_value,
        feature_time,
        feature_1
    from {{ ref('pit_join_embargo_result') }}
),

expected as (
    select
        user_id,
        cast(label_time as timestamp) as label_time,
        label_value,
        cast(feature_time as timestamp) as feature_time,
        feature_1
    from {{ ref('seed_pit_expected_embargo') }}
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
