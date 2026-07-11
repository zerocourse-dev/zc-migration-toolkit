# frozen_string_literal: true

require "pg"
require "json"
require_relative "../lib/migration_toolkit"

# Integration specs use a THROWAWAY database (zc_migration_toolkit_test) and
# never touch anything else. Locally that's your default PostgreSQL socket;
# in CI it's the postgres:16 service container.
module SpecDb
  TEST_DB = "zc_migration_toolkit_test"

  module_function

  def maintenance_conninfo
    ENV.fetch("PG_MAINTENANCE_URL", "postgres:///postgres")
  end

  def connection
    @connection ||= begin
      maint = PG.connect(maintenance_conninfo)
      exists = maint.exec_params("SELECT 1 FROM pg_database WHERE datname = $1", [TEST_DB]).ntuples == 1
      maint.exec("CREATE DATABASE #{TEST_DB}") unless exists
      maint.close
      PG.connect(maintenance_conninfo.sub(%r{postgres\z}, TEST_DB))
    end
  end

  def fixture(name)
    File.read(File.join(__dir__, "fixtures", "migrations", name))
  end
end

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end
  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end
  config.shared_context_metadata_behavior = :apply_to_host_groups
  config.disable_monkey_patching!
  config.order = :defined

  config.after(:suite) do
    if SpecDb.instance_variable_get(:@connection)
      SpecDb.connection.close
    end
  end
end
