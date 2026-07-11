# frozen_string_literal: true

RSpec.describe MigrationToolkit::DurationEstimator do
  let(:stats) do
    Class.new do
      def stats_for(_table)
        { reltuples: 10_000_000, relpages: 120_000 }
      end
    end.new
  end

  subject(:estimator) { described_class.new(stats_source: stats) }

  it "treats add_column with a constant default as instant, ACCESS EXCLUSIVE" do
    e = estimator.estimate(operation: :add_column_constant_default, table: "users")
    expect(e[:category]).to eq(:instant)
    expect(e[:lock]).to eq("ACCESS EXCLUSIVE")
  end

  it "treats add_column with a volatile default as a proportional rewrite" do
    e = estimator.estimate(operation: :add_column_volatile_default, table: "users")
    expect(e[:category]).to eq(:proportional)
    expect(e[:lock]).to eq("ACCESS EXCLUSIVE")
    expect(e[:estimated_seconds]).to be_within(0.01).of(10.0) # 10M rows / 1M rows/s
  end

  it "estimates a plain add_index as a SHARE-locked scan" do
    e = estimator.estimate(operation: :add_index, table: "users")
    expect(e[:lock]).to eq("SHARE")
    expect(e[:estimated_seconds]).to be_within(0.01).of(5.0) # 10M / 2M rows/s
  end

  it "estimates a concurrent index as ~2x the scan without blocking writes" do
    e = estimator.estimate(operation: :add_index_concurrently, table: "users")
    expect(e[:lock]).to eq("SHARE UPDATE EXCLUSIVE")
    expect(e[:estimated_seconds]).to be_within(0.01).of(10.0)
  end

  it "treats change_column_type as a rewrite under ACCESS EXCLUSIVE" do
    e = estimator.estimate(operation: :change_column_type, table: "users")
    expect(e[:category]).to eq(:proportional)
    expect(e[:lock]).to eq("ACCESS EXCLUSIVE")
  end

  it "treats add_foreign_key (validating) as a SHARE ROW EXCLUSIVE scan" do
    e = estimator.estimate(operation: :add_foreign_key, table: "orders")
    expect(e[:category]).to eq(:proportional)
    expect(e[:lock]).to eq("SHARE ROW EXCLUSIVE")
  end

  it "treats add_foreign_key NOT VALID as a brief lock" do
    e = estimator.estimate(operation: :add_foreign_key_not_valid, table: "orders")
    expect(e[:category]).to eq(:brief_lock)
    expect(e[:lock]).to eq("SHARE ROW EXCLUSIVE")
  end

  it "treats validate_constraint as SHARE UPDATE EXCLUSIVE (writes continue)" do
    e = estimator.estimate(operation: :validate_constraint, table: "orders")
    expect(e[:category]).to eq(:proportional)
    expect(e[:lock]).to eq("SHARE UPDATE EXCLUSIVE")
  end

  it "scales the estimate with the row count" do
    small = Class.new do
      def stats_for(_t) = { reltuples: 1_000_000, relpages: 12_000 }
    end.new
    big = estimator.estimate(operation: :add_index, table: "users")[:estimated_seconds]
    little = described_class.new(stats_source: small)
                            .estimate(operation: :add_index, table: "users")[:estimated_seconds]
    expect(big / little).to be_within(0.1).of(10.0)
  end

  it "renders a human summary naming the lock" do
    e = estimator.estimate(operation: :change_column_type, table: "users")
    expect(e[:human]).to match(/ACCESS EXCLUSIVE/)
    expect(e[:human]).to match(/~?\d+/)
  end
end
