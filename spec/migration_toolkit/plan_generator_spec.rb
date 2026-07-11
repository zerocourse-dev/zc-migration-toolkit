# frozen_string_literal: true

RSpec.describe MigrationToolkit::PlanGenerator do
  subject(:generator) { described_class.new }

  describe ":split_table" do
    let(:steps) do
      generator.plan(:split_table,
                     source: "users",
                     into: %w[users user_profiles],
                     moved_columns: %w[bio avatar_url])
    end

    it "produces five ordered phases" do
      expect(steps.map { |s| s[:phase] }).to eq([1, 2, 3, 4, 5])
    end

    it "creates the new table first and drops columns last" do
      expect(steps.first[:sql] || steps.first[:ar]).to match(/CREATE TABLE|create_table/i)
      expect(steps.last[:sql] || steps.last[:ar]).to match(/remove_column|DROP COLUMN/i)
    end

    it "installs the dual-write trigger before the backfill" do
      trigger_phase = steps.find { |s| (s[:sql] || s[:ar]).match?(/TRIGGER/i) }[:phase]
      backfill_phase = steps.find { |s| s[:title].match?(/backfill/i) }[:phase]
      expect(trigger_phase).to be < backfill_phase
    end

    it "batches the backfill" do
      backfill = steps.find { |s| s[:title].match?(/backfill/i) }
      expect(backfill[:sql] || backfill[:ar]).to match(/LIMIT|in_batches/i)
    end

    it "annotates every step with safety notes" do
      expect(steps).to all(include(:notes))
      expect(steps.map { |s| s[:notes].to_s.strip.length }).to all(be >= 20)
    end
  end

  describe ":int_to_uuid_pk" do
    let(:steps) { generator.plan(:int_to_uuid_pk, table: "orders") }

    it "produces six ordered phases" do
      expect(steps.map { |s| s[:phase] }).to eq([1, 2, 3, 4, 5, 6])
    end

    it "adds the uuid column with gen_random_uuid() before anything else" do
      expect(steps.first[:sql] || steps.first[:ar]).to match(/gen_random_uuid/i)
    end

    it "builds the unique index concurrently after the batched backfill" do
      backfill = steps.find { |s| s[:title].match?(/backfill/i) }
      index = steps.find { |s| (s[:sql] || s[:ar]).match?(/CONCURRENTLY|algorithm: :concurrently/i) }
      expect(backfill[:phase]).to be < index[:phase]
      expect(backfill[:sql] || backfill[:ar]).to match(/LIMIT|in_batches/i)
    end

    it "swaps the primary key in a single short transaction with rollback notes" do
      swap = steps.find { |s| s[:title].match?(/swap|primary key/i) }
      expect(swap).not_to be_nil
      expect(steps.last[:notes]).to match(/rollback/i)
    end
  end

  it "raises on an unknown plan kind" do
    expect { generator.plan(:teleport_table, table: "users") }.to raise_error(ArgumentError)
  end
end
