{#
    Verifies the pit_join macro produces the correct point-in-time result.

    For each label, the most recent feature strictly before label_time
    should be selected. Compares actual pit_join output against expected seed.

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
    from {{ ref('pit_join_result') }}
),

expected as (
    select
        user_id,
        cast(label_time as timestamp) as label_time,
        label_value,
        cast(feature_time as timestamp) as feature_time,
        feature_1
    from {{ ref('seed_pit_expected') }}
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
