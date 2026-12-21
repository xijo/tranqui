require "rails_helper"

RSpec.describe StudySessionsHelper do
  let(:now) { Time.zone.parse("2026-01-05 10:00") }

  it "formats intervals like the prototype" do
    expect(helper.interval_label(now + 30.seconds, now)).to eq("<1 Min")
    expect(helper.interval_label(now + 6.minutes, now)).to eq("6 Min")
    expect(helper.interval_label(now + 3.hours, now)).to eq("3 Std")
    expect(helper.interval_label(now + 4.days, now)).to eq("4 T")
    expect(helper.interval_label(now + 45.days, now)).to eq("1,5 Mon")
    expect(helper.interval_label(now + 60.days, now)).to eq("2 Mon")
    expect(helper.interval_label(now + 800.days, now)).to eq("2,2 J")
  end

  it "joins alternatives" do
    expect(helper.join_alternatives("el coche; el carro;")).to eq("el coche · el carro")
  end
end
