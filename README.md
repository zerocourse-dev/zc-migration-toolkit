# Migration Toolkit — Capstone

Build your own migration safety toolkit: the tool you wish every Rails team
ran before typing `rails db:migrate` against a 50-million-row table. This is
the databases-path capstone — strong_migrations exists, but here **you**
implement the analysis, the math, and the plans, and you'll understand
exactly why each rule exists.

## The four pieces

| Piece | File | What it does |
|---|---|---|
| Safety analyzer | `lib/migration_toolkit/safety_analyzer.rb` | Reads migration source, flags 10 unsafe patterns with line, severity, remediation |
| Duration estimator | `lib/migration_toolkit/duration_estimator.rb` | Predicts runtime + the exact lock each operation holds, from `pg_class` statistics |
| Plan generator | `lib/migration_toolkit/plan_generator.rb` | Emits ordered zero-downtime plans: split-a-table, int→UUID primary key |
| Pool monitor | `lib/migration_toolkit/pool_monitor.rb` | Alerts on sustained connection-pool exhaustion (live `pg_stat_activity` sampler included) |

Build them in that order — each spec file is self-contained.

## Getting started

You need Ruby 4.0+ and a local PostgreSQL (any recent version).

```bash
bundle install
bundle exec rspec
```

The integration specs create and use a **throwaway database**
(`zc_migration_toolkit_test`) — nothing else is touched. In CI the same
specs run against a postgres:16 service container.

## The fixtures are the curriculum

`spec/fixtures/migrations/` holds 15 migrations: 10 unsafe (each
demonstrating one production foot-gun) and 5 safe near-misses. Your
analyzer must flag **all** of the first group and **none** of the second —
the false-positive matrix is where naive regex approaches die. Track your
parsing approach and its edge cases in `NOTES.md`.

Key facts the toolkit encodes (verify each against the PostgreSQL docs as
you implement — they're the interview material):

- A **constant** default on `add_column` is catalog-only since PostgreSQL 11;
  a **volatile** default (function, lambda) still rewrites the table.
- Plain `CREATE INDEX` takes a `SHARE` lock — writes block for the whole
  build. `CONCURRENTLY` trades ~2x the work for `SHARE UPDATE EXCLUSIVE`.
- `add_foreign_key` validates existing rows under `SHARE ROW EXCLUSIVE` on
  **both** tables; `validate: false` + `validate_foreign_key` splits the
  risky part into a non-blocking pass.
- `ALTER TABLE ... SET NOT NULL` scans everything under `ACCESS EXCLUSIVE`
  unless a validated `CHECK` constraint already proves the invariant.

## Milestones

- [ ] Milestone 1: Analyzer flags all 10 unsafe fixtures (right rule, right line)
- [ ] Milestone 2: Analyzer passes the false-positive matrix (5 safe fixtures, zero findings)
- [ ] Milestone 3: Estimator returns the right lock + category for all 10 operations, math scales with `reltuples`
- [ ] Milestone 4: Both zero-downtime plans generate with ordered phases, batched backfills, and rollback notes
- [ ] Milestone 5: Pool monitor passes the streak/re-arm semantics + live `pg_stat_activity` integration
- [ ] Final: Run `exe/migration-toolkit analyze` against a real app's `db/migrate` and write up what it caught in `NOTES.md`
