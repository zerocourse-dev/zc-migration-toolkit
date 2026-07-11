# frozen_string_literal: true

module MigrationToolkit
  # Generates ordered, zero-downtime migration plans for changes that can
  # never be a single migration on a live table.
  #
  # A plan is an Array of Step structs, in execution order:
  #   Step = { phase: 1, title: "Create the new table", kind: :ddl,
  #            sql: "CREATE TABLE ...", notes: "safe: new table, no readers" }
  #
  # Two plans to implement:
  #
  #   plan(:split_table, source: "users", into: %w[users user_profiles],
  #        moved_columns: %w[bio avatar_url])
  #     Phases: 1 create new table -> 2 dual-write trigger on source ->
  #             3 batched backfill -> 4 swap reads (app deploy note) ->
  #             5 stop dual-write + drop moved columns (with ignored_columns note)
  #
  #   plan(:int_to_uuid_pk, table: "orders")
  #     Phases: 1 add uuid column with gen_random_uuid() default ->
  #             2 batched backfill of existing rows ->
  #             3 unique index CONCURRENTLY -> 4 re-point each referencing FK
  #             (add uuid FK columns, backfill, validate) ->
  #             5 swap primary key in one short transaction -> 6 drop old ints
  #
  # Every step must carry :notes explaining WHY it is safe (lock held, how
  # long, what breaks if skipped). Batched steps must actually batch
  # (LIMIT loop or in_batches) in their SQL/AR text. Rollback guidance goes
  # in the final step's notes.
  #
  # Example:
  #   steps = PlanGenerator.new.plan(:int_to_uuid_pk, table: "orders")
  #   steps.map { |s| s[:phase] } # => [1, 2, 3, 4, 5, 6]
  class PlanGenerator
    def plan(kind, **options)
      raise NotImplementedError, "PlanGenerator#plan(#{kind.inspect})"
    end
  end
end
