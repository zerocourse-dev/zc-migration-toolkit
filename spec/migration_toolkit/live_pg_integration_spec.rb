# frozen_string_literal: true

RSpec.describe "live PostgreSQL integration" do
  let(:conn) { SpecDb.connection }

  before(:all) do
    c = SpecDb.connection
    c.exec("DROP TABLE IF EXISTS estimator_sandbox")
    c.exec("CREATE TABLE estimator_sandbox (id serial PRIMARY KEY, body text)")
    c.exec("INSERT INTO estimator_sandbox (body) SELECT 'row ' || g FROM generate_series(1, 20000) g")
    c.exec("ANALYZE estimator_sandbox")
  end

  after(:all) do
    SpecDb.connection.exec("DROP TABLE IF EXISTS estimator_sandbox")
  end

  it "PgStatsSource reads reltuples/relpages from pg_class" do
    stats = MigrationToolkit::PgStatsSource.new(conn).stats_for("estimator_sandbox")
    expect(stats[:reltuples]).to be_within(2_000).of(20_000)
    expect(stats[:relpages]).to be > 0
  end

  it "DurationEstimator produces a live estimate from real statistics" do
    estimator = MigrationToolkit::DurationEstimator.new(
      stats_source: MigrationToolkit::PgStatsSource.new(conn)
    )
    e = estimator.estimate(operation: :add_index, table: "estimator_sandbox")
    expect(e[:category]).to eq(:proportional)
    expect(e[:estimated_seconds]).to be_between(0.0, 1.0)
  end

  it "PgActivitySource counts backends for the test database" do
    extra = PG.connect(SpecDb.maintenance_conninfo.sub(%r{postgres\z}, SpecDb::TEST_DB))
    sample = MigrationToolkit::PgActivitySource.new(conn, database: SpecDb::TEST_DB).sample
    expect(sample[:active]).to be >= 2
    expect(sample[:waiting]).to be >= 0
  ensure
    extra&.close
  end

  it "PoolMonitor alerts against live samples when capacity is tiny" do
    alerts = []
    monitor = MigrationToolkit::PoolMonitor.new(
      source: MigrationToolkit::PgActivitySource.new(conn, database: SpecDb::TEST_DB),
      capacity: 1,
      threshold: 0.5,
      consecutive: 2,
      on_alert: ->(report) { alerts << report }
    )
    2.times { monitor.sample! }
    expect(alerts.size).to eq(1)
    expect(alerts.first[:utilization]).to be >= 1.0
  end
end
