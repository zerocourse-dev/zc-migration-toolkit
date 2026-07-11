# frozen_string_literal: true

module MigrationToolkit
  # Analyzes ActiveRecord migration SOURCE (not a live database) and flags
  # patterns that are unsafe on a large production PostgreSQL table.
  #
  # A finding is a Hash:
  #   { rule: :add_index_non_concurrent, line: 4, severity: :high,
  #     remediation: "add algorithm: :concurrently and disable_ddl_transaction!" }
  #
  # Rules to implement (each has fixture coverage in spec/fixtures/migrations):
  #
  #   :add_index_non_concurrent      add_index without algorithm: :concurrently
  #                                  (t.index inside create_table is SAFE — new table)
  #   :volatile_default              add_column whose default is a lambda/proc or
  #                                  SQL function call — forces a full rewrite.
  #                                  Constant defaults are SAFE on PostgreSQL 11+.
  #   :remove_column_without_ignore  remove_column without a "# safety:" annotation
  #                                  documenting the ignored_columns release
  #   :change_column_type            change_column — table rewrite under
  #                                  ACCESS EXCLUSIVE (change_column_null /
  #                                  change_column_default are separate rules/safe)
  #   :rename_column                 rename_column — breaks deployed readers
  #   :rename_table                  rename_table — breaks deployed readers
  #   :set_not_null_directly         change_column_null(..., false) without a
  #                                  validated CHECK constraint in the same file
  #   :unbatched_backfill            execute("UPDATE ...") or update_all without
  #                                  batching (no LIMIT / in_batches / loop)
  #   :fk_without_validate_false     add_foreign_key without validate: false
  #   :check_without_not_valid       add_check_constraint without validate: false
  #
  # Severities: :high (locks or breaks production) / :medium (deploy-order risk).
  #
  # Example:
  #   findings = SafetyAnalyzer.new(File.read("db/migrate/x.rb")).findings
  #   findings.first[:rule]  # => :add_index_non_concurrent
  #
  # Implementation hint: line-by-line analysis of the migration DSL is enough —
  # track whether you are inside a create_table block, and remember file-level
  # facts (disable_ddl_transaction!, validate_check_constraint presence) before
  # judging individual lines. Document your parsing approach in NOTES.md.
  class SafetyAnalyzer
    # @param source [String] the full text of one migration file
    def initialize(source)
      @source = source
      raise NotImplementedError, "SafetyAnalyzer#initialize: store/pre-scan the source"
    end

    # @return [Array<Hash>] findings, ordered by line number; [] when safe
    def findings
      raise NotImplementedError, "SafetyAnalyzer#findings"
    end

    # @return [Boolean] convenience — true when findings is empty
    def safe?
      raise NotImplementedError, "SafetyAnalyzer#safe?"
    end
  end
end
