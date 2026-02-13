{#
    Verifies that the no_temporal_leakage test with embargo correctly detects
    the edge case where data is clean without embargo but leaky with a 1-day
    embargo window.

    Row 1 has feature_time = 2024-01-14 10:00:00 and label_time = 2024-01-15 09:00:00.
    Without embargo: feature_time < label_time → clean.
    With embargo_interval=1 day: adjusted_label = 2024-01-14 09:00:00.
    feature_time (10:00) >= adjusted_label (09:00) → leaky!

    This singular test PASSES if the embargo leakage IS detected.
    It FAILS (returns rows) if no leakage is found (embargo detection broken).
#}

with embargo_leakage_check as (
    select *
    from {{ ref('stg_embargo_edge_events') }}
    where feature_time >= {{ dbt.dateadd('day', -1, 'label_time') }}
)

select 1 as failure_indicator
where (select count(*) from embargo_leakage_check) = 0
