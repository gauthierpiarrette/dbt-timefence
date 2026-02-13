{#
    Verifies that the no_future_timestamps test logic correctly detects
    timestamps in the far future.

    This singular test PASSES if future timestamps ARE detected.
    It FAILS (returns rows) if no future timestamps are found.
#}

with future_check as (
    select *
    from {{ ref('stg_future_timestamps') }}
    where event_time > {{ dbt.current_timestamp() }}
)

select 1 as failure_indicator
where (select count(*) from future_check) = 0
