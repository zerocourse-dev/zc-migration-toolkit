# frozen_string_literal: true

require_relative "migration_toolkit/safety_analyzer"
require_relative "migration_toolkit/duration_estimator"
require_relative "migration_toolkit/plan_generator"
require_relative "migration_toolkit/pool_monitor"

# MigrationToolkit — a migration safety toolkit for PostgreSQL + ActiveRecord.
#
# Four pieces, buildable in this order:
#   1. SafetyAnalyzer   — flags dangerous migration patterns (your own
#                         strong_migrations)
#   2. DurationEstimator — predicts how long an operation runs and which
#                          lock it holds, from real table statistics
#   3. PlanGenerator    — emits ordered zero-downtime plans for complex
#                         changes (split a table, int -> uuid primary key)
#   4. PoolMonitor      — watches connection-pool utilization and alerts
#                         on sustained exhaustion
module MigrationToolkit
  VERSION = "0.1.0"
end
