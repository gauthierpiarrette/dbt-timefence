<p align="center">
  <h1 align="center">dbt-timefence</h1>
</p>

<p align="center">
  <strong>Temporal data quality tests for ML feature pipelines.</strong>
</p>

<p align="center">
  <a href="https://github.com/gauthierpiarrette/dbt-timefence/actions"><img src="https://github.com/gauthierpiarrette/dbt-timefence/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/gauthierpiarrette/dbt-timefence/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-blue" alt="License"></a>
  <img src="https://img.shields.io/badge/dbt-1.3%2B-orange" alt="dbt version">
  <img src="https://img.shields.io/badge/warehouses-6-green" alt="Warehouses">
</p>

<p align="center">
  Three tests and one macro to catch time-travel bugs before they reach production.
</p>

## Quick Start

**1. Install**

```yaml
# packages.yml
packages:
  - git: "https://github.com/gauthierpiarrette/dbt-timefence.git"
    revision: v0.1.0
```

```bash
dbt deps
```

**2. Add a test**

```yaml
# models/schema.yml
models:
  - name: training_features
    data_tests:
      - timefence.no_temporal_leakage:
          arguments:
            feature_time: feature_updated_at
            label_time: label_time
```

**3. Run it**

```bash
dbt test -s training_features
```

If any row has a feature timestamp at or after its label timestamp, the test fails and returns the offending rows.

---

## Contents

### Tests
| Test | What it catches |
|------|----------------|
| [`no_temporal_leakage`](#no_temporal_leakage) | Features computed at or after label time |
| [`temporal_types_compatible`](#temporal_types_compatible) | Silent type coercions between temporal columns |
| [`no_future_timestamps`](#no_future_timestamps) | `now()`/`getdate()` timestamps in historical data |

### Macros
| Macro | What it does |
|-------|-------------|
| [`pit_join`](#pit_join) | Point-in-time correct join (prevents leakage at the source) |

---

## Why Temporal Testing Matters

Temporal leakage is a frequent source of bias in ML evaluation. It happens when information from the future leaks into training features, which inflaties offline metrics while producing models that fail in production.

Common causes:
- Joining features without a `<` time constraint
- Comparing `TIMESTAMPTZ` to `DATE` (silent cast drops time component)
- Using `now()` as a feature timestamp instead of event time
- Off-by-one errors in time windows

dbt-timefence catches all four.

---

## Install

### From git

```yaml
# packages.yml
packages:
  - git: "https://github.com/gauthierpiarrette/dbt-timefence.git"
    revision: v0.1.0  # see https://github.com/gauthierpiarrette/dbt-timefence/releases
```

### From dbt Hub (once published)

```yaml
packages:
  - package: gauthierpiarrette/timefence
    version: [">=0.1.0", "<0.2.0"]
```

Then:

```bash
dbt deps
```

**No additional dependencies required.** dbt-timefence uses only built-in dbt macros and standard SQL.

---

## Warehouse Support

| Warehouse | Status | Notes |
|-----------|--------|-------|
| DuckDB | Fully tested (CI) | Integration test suite runs on every commit |
| PostgreSQL | Expected | Standard SQL, cross-db macros |
| Snowflake | Expected | Standard SQL, cross-db macros |
| BigQuery | Expected | Standard SQL, cross-db macros |
| Redshift | Expected | Standard SQL, cross-db macros |
| Databricks | Expected | Standard SQL, cross-db macros |

All tests use `dbt.dateadd()` and `dbt.current_timestamp()` for portability. The `pit_join` macro uses `ROW_NUMBER()` which is universally supported. Type detection via `adapter.get_columns_in_relation()` works on every adapter. All macros support [`adapter.dispatch()`](#overriding-macros) for warehouse-specific overrides.

---

## Tests

### `no_temporal_leakage`

[Source](macros/generic_tests/no_temporal_leakage.sql) &nbsp;|&nbsp; *Applies to: Model*

The core test. Flags every row where a feature was computed **at or after** the label time. Returns the offending rows with both timestamps and the adjusted label time for debugging.

**Basic usage:**

```yaml
models:
  - name: training_features
    data_tests:
      - timefence.no_temporal_leakage:
          arguments:
            feature_time: feature_updated_at
            label_time: label_time
```

**With an embargo window** (features must be at least 1 day before the label):

```yaml
      - timefence.no_temporal_leakage:
          arguments:
            feature_time: feature_updated_at
            label_time: label_time
            embargo_datepart: day
            embargo_interval: 1
```

**Parameters:**

| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| `feature_time` | Yes | — | Column containing the feature timestamp |
| `label_time` | Yes | — | Column containing the label/target timestamp |
| `embargo_datepart` | No | `'day'` | Unit for embargo buffer: `day`, `hour`, `minute`, `second` |
| `embargo_interval` | No | `0` | Size of embargo buffer (0 = no embargo) |

**What the output looks like when the test fails:**

| feature_time | label_time | adjusted_label_time |
|---|---|---|
| 2024-01-15 10:00:00 | 2024-01-15 08:00:00 | 2024-01-14 08:00:00 |
| 2024-01-16 12:00:00 | 2024-01-16 12:00:00 | 2024-01-15 12:00:00 |

---

### `temporal_types_compatible`

[Source](macros/generic_tests/temporal_types_compatible.sql) &nbsp;|&nbsp; *Applies to: Model*

Catches the exact bug that caused 8 weeks of leakage: silently comparing `TIMESTAMPTZ` to `DATE`. Introspects column types at compile time and fails if any column's temporal category differs from the others.

```yaml
models:
  - name: training_features
    data_tests:
      - timefence.temporal_types_compatible:
          arguments:
            columns: ['feature_updated_at', 'label_time', 'event_date']
```

**Type categories:**

| Category | Warehouse types included |
|----------|------------------------|
| `timestamptz` | `TIMESTAMP WITH TIME ZONE`, `TIMESTAMPTZ`, `TIMESTAMP_TZ`, `TIMESTAMP_LTZ` |
| `timestamp` | `TIMESTAMP`, `TIMESTAMP WITHOUT TIME ZONE`, `TIMESTAMP_NTZ`, `DATETIME` |
| `date` | `DATE` |
| `other` | Non-temporal types |

**What the output looks like when the test fails:**

| column_name | column_dtype | type_category |
|---|---|---|
| feature_updated_at | TIMESTAMP | timestamp |
| label_time | TIMESTAMP | timestamp |
| event_date | DATE | date |

**Parameters:**

| Parameter | Required | Description |
|-----------|----------|-------------|
| `columns` | Yes | List of column names that should share the same temporal type |

**Fail-safe behavior:**
- Empty columns list → compilation error (config mistake)
- Model not yet materialized → test **fails** with `"Could not introspect model"` (not a silent pass)
- Misspelled column name → test **fails** with `"NOT FOUND"` and lists available columns

---

### `no_future_timestamps`

[Source](macros/generic_tests/no_future_timestamps.sql) &nbsp;|&nbsp; *Applies to: Column*

Catches `now()`/`getdate()` timestamps that shouldn't exist in historical feature data. Any value after the reference time (default: current timestamp) causes the test to fail.

```yaml
models:
  - name: user_features
    columns:
      - name: feature_time
        data_tests:
          - timefence.no_future_timestamps
```

**With an explicit cutoff:**

```yaml
          - timefence.no_future_timestamps:
              arguments:
                reference_time: "cast('2024-06-01 00:00:00' as timestamp)"
```

**Parameters:**

| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| `reference_time` | No | `current_timestamp` | SQL expression for the cutoff. Use `cast()` for cross-database compatibility. |

---

## Macros

### `pit_join`

[Source](macros/pit_join.sql) &nbsp;|&nbsp; *Returns: SQL SELECT statement*

Point-in-time correct join. For each row in the left model (labels), finds the **most recent** row in the right model (features) that is **strictly before** `label_time − embargo`. Uses `ROW_NUMBER` — works on every warehouse.

```sql
-- models/training_set.sql
with pit as (
    {{ timefence.pit_join(
        left_model  = ref('labels'),
        right_model = ref('user_features'),
        entity_key  = 'user_id',
        left_time   = 'label_time',
        right_time  = 'feature_time',
        embargo_datepart = 'day',
        embargo_interval = 1
    ) }}
)
select * from pit
```

**Composite keys:**

```sql
{{ timefence.pit_join(
    left_model  = ref('labels'),
    right_model = ref('user_features'),
    entity_key  = ['user_id', 'account_id'],
    left_time   = 'label_time',
    right_time  = 'feature_time'
) }}
```

**How it works:**

```
Labels (left):                        Features (right):
┌──────────┬────────────┐             ┌──────────┬────────────┬───────────┐
│ user_id  │ label_time │             │ user_id  │ feature_ts │ feature_1 │
├──────────┼────────────┤             ├──────────┼────────────┼───────────┤
│ alice    │ Jan 15     │             │ alice    │ Jan 10     │ 0.5       │ ← selected (most recent before label)
│          │            │             │ alice    │ Jan 13     │ 0.7       │ ← selected
│          │            │             │ alice    │ Jan 16     │ 0.9       │ ← excluded (after label)
└──────────┴────────────┘             └──────────┴────────────┴───────────┘

Result:
┌──────────┬────────────┬────────────┬───────────┐
│ user_id  │ label_time │ feature_ts │ feature_1 │
├──────────┼────────────┼────────────┼───────────┤
│ alice    │ Jan 15     │ Jan 13     │ 0.7       │  ← most recent feature strictly before label
└──────────┴────────────┴────────────┴───────────┘
```

**Parameters:**

| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| `left_model` | Yes | — | `ref()` to the labels/targets table |
| `right_model` | Yes | — | `ref()` to the features table |
| `entity_key` | Yes | — | Join key: string or list of strings for composite keys |
| `left_time` | Yes | — | Timestamp column in the left model |
| `right_time` | Yes | — | Timestamp column in the right model |
| `embargo_datepart` | No | `'day'` | Unit for embargo window |
| `embargo_interval` | No | `0` | Size of embargo window (0 = no embargo) |

**Behavior notes:**
- **Inner join**: label rows with no matching feature are excluded. Wrap in a `LEFT JOIN` if you need all labels.
- **Deduplication**: join key columns from the right model are excluded from output to avoid ambiguity.
- **Clean output**: the internal `_pit_rn` ranking column is automatically excluded.
- **Column quoting**: identifiers from adapter introspection are properly quoted for cross-database compatibility.
- **First-run fallback**: on initial `dbt run` (before models are materialized), falls back to `SELECT *` since column introspection is unavailable.

---

## Overriding Macros

All macros support `adapter.dispatch()`. To override behavior for your warehouse:

```yaml
# dbt_project.yml
dispatch:
  - macro_namespace: timefence
    search_order: ['my_project', 'timefence']
```

Then define your override:

```sql
-- macros/my_overrides.sql
{% macro bigquery__pit_join(left_model, right_model, entity_key, left_time, right_time, embargo_datepart, embargo_interval) %}
    {# Your BigQuery-specific implementation #}
{% endmacro %}
```

---

## Running the Integration Tests

The test suite uses DuckDB — no external database or credentials needed:

```bash
pip install dbt-core dbt-duckdb
cd integration_tests
dbt deps
dbt build --exclude tag:expect_fail
```

To verify that tests correctly detect problems (these *should* fail):

```bash
dbt test --select tag:expect_fail
```

---

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add your changes to `macros/`
4. Add integration tests in `integration_tests/`
5. Run the test suite with DuckDB
6. Open a PR

---

## License

Apache 2.0 — see [LICENSE](LICENSE).
