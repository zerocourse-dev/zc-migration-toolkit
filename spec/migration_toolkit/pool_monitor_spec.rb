# frozen_string_literal: true

RSpec.describe MigrationToolkit::PoolMonitor do
  FakeSource = Struct.new(:samples) do
    def sample
      samples.shift or raise "fake source exhausted"
    end
  end

  def monitor_with(samples, capacity: 20, threshold: 0.85, consecutive: 3)
    alerts = []
    monitor = described_class.new(
      source: FakeSource.new(samples),
      capacity: capacity,
      threshold: threshold,
      consecutive: consecutive,
      on_alert: ->(report) { alerts << report }
    )
    [monitor, alerts]
  end

  it "does not alert below the threshold" do
    monitor, alerts = monitor_with([{ active: 10, waiting: 0 }] * 5)
    5.times { monitor.sample! }
    expect(alerts).to be_empty
  end

  it "alerts only after N consecutive hot samples" do
    monitor, alerts = monitor_with([{ active: 18, waiting: 1 }] * 3)
    2.times { monitor.sample! }
    expect(alerts).to be_empty
    monitor.sample!
    expect(alerts.size).to eq(1)
    expect(alerts.first).to include(active: 18, waiting: 1, streak: 3)
    expect(alerts.first[:utilization]).to be_within(0.001).of(0.9)
  end

  it "resets the streak on a cool sample" do
    monitor, alerts = monitor_with([
      { active: 18, waiting: 0 }, { active: 18, waiting: 0 },
      { active: 5, waiting: 0 },
      { active: 18, waiting: 0 }, { active: 18, waiting: 0 }, { active: 18, waiting: 0 }
    ])
    6.times { monitor.sample! }
    expect(alerts.size).to eq(1)
  end

  it "fires once per hot streak, not on every subsequent hot sample" do
    monitor, alerts = monitor_with([{ active: 19, waiting: 2 }] * 6)
    6.times { monitor.sample! }
    expect(alerts.size).to eq(1)
  end

  it "re-arms after cooling down and alerts on the next sustained streak" do
    hot = { active: 18, waiting: 0 }
    cool = { active: 2, waiting: 0 }
    monitor, alerts = monitor_with([hot, hot, hot, cool, hot, hot, hot])
    7.times { monitor.sample! }
    expect(alerts.size).to eq(2)
  end

  it "exposes status with utilization, streak, and alerted flag" do
    monitor, _alerts = monitor_with([{ active: 18, waiting: 1 }] * 3)
    3.times { monitor.sample! }
    status = monitor.status
    expect(status[:utilization]).to be_within(0.001).of(0.9)
    expect(status[:streak]).to eq(3)
    expect(status[:alerted]).to be(true)
    expect(status[:waiting]).to eq(1)
  end
end
