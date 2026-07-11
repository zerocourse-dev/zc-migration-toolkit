# frozen_string_literal: true

module MigrationToolkit
  # Estimates how long a migration operation will take and which lock it
  # holds, from real table statistics (pg_class.reltuples / relpages).
  #
  # Stats come from an injectable source so the math is unit-testable:
  #   stats_source.stats_for("users") # => { reltuples: 5_000_000, relpages: 60_000 }
  #
  # An estimate is a Hash:
  #   { category: :proportional, lock: "ACCESS EXCLUSIVE",
  #     estimated_seconds: 45.0, human: "~45s table rewrite under ACCESS EXCLUSIVE" }
  #
  # Categories: :instant (catalog-only), :brief_lock (fast but exclusive),
  # :proportional (scales with the table).
  #
  # Operations and their locks (implement exactly these):
  #   :add_column_constant_default  -> :instant,       ACCESS EXCLUSIVE (brief)
  #   :add_column_volatile_default  -> :proportional,  ACCESS EXCLUSIVE (rewrite)
  #   :drop_column                  -> :brief_lock,    ACCESS EXCLUSIVE
  #   :add_index                    -> :proportional,  SHARE (blocks writes)
  #   :add_index_concurrently       -> :proportional,  SHARE UPDATE EXCLUSIVE
  #                                    (about 2x the scan work, no write block)
  #   :change_column_type           -> :proportional,  ACCESS EXCLUSIVE (rewrite)
  #   :add_foreign_key              -> :proportional,  SHARE ROW EXCLUSIVE (scan)
  #   :add_foreign_key_not_valid    -> :brief_lock,    SHARE ROW EXCLUSIVE
  #   :validate_constraint          -> :proportional,  SHARE UPDATE EXCLUSIVE
  #   :set_not_null                 -> :proportional,  ACCESS EXCLUSIVE (full scan)
  #
  # Rate model (rows/second, tune via RATES): scans ~2_000_000 rows/s,
  # rewrites ~1_000_000 rows/s, concurrent index ~ half scan rate.
  #
  # Example:
  #   est = DurationEstimator.new(stats_source: src)
  #   est.estimate(operation: :add_index, table: "users")
  class DurationEstimator
    RATES = {
      scan_rows_per_second: 2_000_000,
      rewrite_rows_per_second: 1_000_000
    }.freeze

    # @param stats_source [#stats_for] returns { reltuples:, relpages: } per table
    def initialize(stats_source:)
      @stats_source = stats_source
      raise NotImplementedError, "DurationEstimator#initialize"
    end

    # @param operation [Symbol] one of the operations documented above
    # @param table [String]
    # @return [Hash] { category:, lock:, estimated_seconds:, human: }
    def estimate(operation:, table:)
      raise NotImplementedError, "DurationEstimator#estimate"
    end
  end

  # Reads live statistics from PostgreSQL. Used by the integration specs.
  #   PgStatsSource.new(conn).stats_for("users")
  class PgStatsSource
    # @param conn [PG::Connection]
    def initialize(conn)
      @conn = conn
      raise NotImplementedError, "PgStatsSource#initialize"
    end

    # @return [Hash] { reltuples: Integer, relpages: Integer }
    def stats_for(table)
      raise NotImplementedError, "PgStatsSource#stats_for (query pg_class)"
    end
  end
end
