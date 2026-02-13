{#
    Verifies that the no_temporal_leakage test logic correctly detects
    leaky rows in stg_leaky_events.

    This singular test PASSES if leakage IS detected (the detection works).
    It FAILS (returns rows) if no leakage is found (detection is broken).
#}

with leakage_check as (
    select *
    from {{ ref('stg_leaky_events') }}
    where feature_time >= label_time
)

select 1 as failure_indicator
where (select count(*) from leakage_check) = 0
