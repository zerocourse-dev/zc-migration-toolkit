# frozen_string_literal: true

RSpec.describe MigrationToolkit::SafetyAnalyzer do
  def findings_for(fixture_name)
    described_class.new(SpecDb.fixture(fixture_name)).findings
  end

  describe "unsafe patterns (true positives)" do
    it "flags a plain add_index as :add_index_non_concurrent, severity high" do
      findings = findings_for("01_add_index_plain.rb")
      expect(findings.map { |f| f[:rule] }).to include(:add_index_non_concurrent)
      finding = findings.find { |f| f[:rule] == :add_index_non_concurrent }
      expect(finding[:severity]).to eq(:high)
      expect(finding[:remediation]).to match(/concurrently/i)
    end

    it "reports the line number of the offending add_index" do
      finding = findings_for("01_add_index_plain.rb").find { |f| f[:rule] == :add_index_non_concurrent }
      expect(finding[:line]).to eq(4)
    end

    it "flags a volatile default as :volatile_default" do
      findings = findings_for("02_add_column_volatile_default.rb")
      expect(findings.map { |f| f[:rule] }).to include(:volatile_default)
      expect(findings.find { |f| f[:rule] == :volatile_default }[:severity]).to eq(:high)
    end

    it "flags remove_column without a safety annotation" do
      findings = findings_for("03_remove_column_no_ignore.rb")
      expect(findings.map { |f| f[:rule] }).to include(:remove_column_without_ignore)
      expect(findings.find { |f| f[:rule] == :remove_column_without_ignore }[:remediation])
        .to match(/ignored_columns/)
    end

    it "flags change_column as a table rewrite" do
      findings = findings_for("04_change_column_type.rb")
      expect(findings.map { |f| f[:rule] }).to include(:change_column_type)
      expect(findings.find { |f| f[:rule] == :change_column_type }[:severity]).to eq(:high)
    end

    it "flags rename_column" do
      expect(findings_for("05_rename_column.rb").map { |f| f[:rule] }).to include(:rename_column)
    end

    it "flags rename_table" do
      expect(findings_for("06_rename_table.rb").map { |f| f[:rule] }).to include(:rename_table)
    end

    it "flags change_column_null(..., false) without a validated constraint" do
      findings = findings_for("07_set_not_null_directly.rb")
      expect(findings.map { |f| f[:rule] }).to include(:set_not_null_directly)
    end

    it "flags a single giant UPDATE backfill" do
      findings = findings_for("08_giant_backfill.rb")
      expect(findings.map { |f| f[:rule] }).to include(:unbatched_backfill)
      expect(findings.find { |f| f[:rule] == :unbatched_backfill }[:remediation]).to match(/batch/i)
    end

    it "flags add_foreign_key without validate: false" do
      expect(findings_for("09_add_fk_validating.rb").map { |f| f[:rule] })
        .to include(:fk_without_validate_false)
    end

    it "flags add_check_constraint without validate: false" do
      expect(findings_for("10_add_check_constraint_validating.rb").map { |f| f[:rule] })
        .to include(:check_without_not_valid)
    end

    it "orders findings by line number" do
      source = SpecDb.fixture("05_rename_column.rb") + "\n" + <<~EXTRA
        class Another < ActiveRecord::Migration[8.1]
          def change
            add_index :users, :email
          end
        end
      EXTRA
      lines = described_class.new(source).findings.map { |f| f[:line] }
      expect(lines).to eq(lines.sort)
    end
  end

  describe "safe patterns (false-positive matrix)" do
    it "does not flag anything inside create_table (new table, incl. t.index)" do
      expect(findings_for("11_create_table_with_indexes.rb")).to eq([])
    end

    it "does not flag add_column with a constant default" do
      expect(findings_for("12_add_column_constant_default.rb")).to eq([])
    end

    it "does not flag add_index with algorithm: :concurrently" do
      expect(findings_for("13_add_index_concurrently.rb")).to eq([])
    end

    it "does not flag remove_column carrying a safety annotation" do
      expect(findings_for("14_safe_remove_column.rb")).to eq([])
    end

    it "does not flag a batched backfill or a NOT VALID + validate FK pair" do
      expect(findings_for("15_batched_backfill_validated_fk.rb")).to eq([])
    end
  end

  describe "#safe?" do
    it "is true for a safe migration" do
      expect(described_class.new(SpecDb.fixture("12_add_column_constant_default.rb"))).to be_safe
    end

    it "is false for an unsafe migration" do
      expect(described_class.new(SpecDb.fixture("01_add_index_plain.rb"))).not_to be_safe
    end
  end

  describe "whole-fixture sweep" do
    it "flags every unsafe fixture and none of the safe ones" do
      unsafe = %w[01 02 03 04 05 06 07 08 09 10]
      safe = %w[11 12 13 14 15]
      dir = File.join(__dir__, "..", "fixtures", "migrations")
      Dir.glob(File.join(dir, "*.rb")).sort.each do |path|
        prefix = File.basename(path)[0, 2]
        findings = described_class.new(File.read(path)).findings
        if unsafe.include?(prefix)
          expect(findings).not_to be_empty, "expected findings in #{File.basename(path)}"
        elsif safe.include?(prefix)
          expect(findings).to be_empty, "expected NO findings in #{File.basename(path)}, got #{findings.inspect}"
        end
      end
    end
  end
end
