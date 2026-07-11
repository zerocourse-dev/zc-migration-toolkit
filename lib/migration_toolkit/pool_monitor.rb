# frozen_string_literal: true

module MigrationToolkit
  # Watches connection-pool utilization and fires an alert callback on
  # sustained exhaustion. No sleeping in tests: the sample source and the
  # cadence are both injected — the monitor only reacts to sample! calls.
  #
  #   monitor = PoolMonitor.new(
  #     source: source,          # #sample -> { active: 18, waiting: 2 }
  #     capacity: 20,
  #     threshold: 0.85,         # utilization that counts as "hot"
  #     consecutive: 3,          # hot samples in a row before alerting
  #     on_alert: ->(report) { ... }
  #   )
  #   monitor.sample!  # pull one sample, maybe fire on_alert
  #
  # Rules:
  #   - utilization = active / capacity (floats)
  #   - alert fires ONCE when the streak reaches `consecutive`; it does not
  #     re-fire every subsequent hot sample — it re-arms after a cool sample
  #   - the alert report includes { utilization:, active:, waiting:, streak: }
  #   - #status returns { utilization:, active:, waiting:, streak:, alerted: }
  #
  # PgActivitySource (integration-tested against pg_stat_activity):
  #   PgActivitySource.new(conn, database: "zc_migration_toolkit_test").sample
  #     -> { active: <backends for that db>, waiting: <wait_event_type='Lock'> }
  class PoolMonitor
    def initialize(source:, capacity:, threshold: 0.85, consecutive: 3, on_alert:)
      raise NotImplementedError, "PoolMonitor#initialize"
    end

    # Pull one sample from the source and update alert state.
    def sample!
      raise NotImplementedError, "PoolMonitor#sample!"
    end

    def status
      raise NotImplementedError, "PoolMonitor#status"
    end
  end

  # Live sampler backed by pg_stat_activity.
  class PgActivitySource
    def initialize(conn, database:)
      raise NotImplementedError, "PgActivitySource#initialize"
    end

    # @return [Hash] { active: Integer, waiting: Integer }
    def sample
      raise NotImplementedError, "PgActivitySource#sample"
    end
  end
end
