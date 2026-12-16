# frozen_string_literal: true

require "rails_helper"

describe EytdaCohorts do
  def add_academic_years(years)
    years.each do |year|
      create(:academic_cycle, start_date: Date.new(year, 8, 1), end_date: Date.new(year + 1, 7, 31)) unless AcademicCycle.for_year(year)
    end
  end

  describe ".offered" do
    # As it will be once Register accepts all of these start dates.
    around { |example| Timecop.travel(Date.new(2029, 1, 1)) { example.run } }

    before { add_academic_years(2025..2030) }

    # The start date, whether the trainee enters at Year 2, and the cohorts.
    [
      ["2025-09-01", false, [1]],
      ["2026-07-31", false, [1]],
      ["2026-07-31", true, [1]],
      ["2026-08-01", false, [1]],
      ["2026-09-01", false, [1]],
      ["2026-09-01", true, [1]],
      ["2027-01-11", false, [1]],
      ["2027-07-31", true, [1]],
      ["2027-08-01", false, [2]],
      ["2027-09-01", false, [2]],
      ["2027-09-01", true, [1, 2]],
      ["2028-01-10", true, [1, 2]],
      ["2028-09-01", false, [3]],
      ["2029-09-01", false, [4]],
      ["2029-09-01", true, [3, 4]],
      ["2030-09-01", false, [5]],
      ["2030-09-01", true, [4, 5]],
      ["2031-01-01", true, []],
    ].each do |start_date, year_two_entry, cohorts|
      it "offers #{cohorts} for a start on #{start_date}, #{year_two_entry ? 'entering at Year 2' : 'starting at Year 1'}" do
        expect(described_class.offered(start_date: Date.parse(start_date), year_two_entry: year_two_entry)).to eq(cohorts)
      end
    end

    it "offers none without a start date" do
      expect(described_class.offered(start_date: nil, year_two_entry: true)).to eq([])
    end
  end

  describe "how far ahead cohorts go" do
    before { add_academic_years(2025..2030) }

    # The day, the last start date, the cohort for it, and the first start date that's too far ahead.
    [
      ["2026-12-16", "2027-12-31", 2, "2028-01-01"],
      ["2027-01-01", "2028-12-31", 3, "2029-01-01"],
      ["2028-01-01", "2029-12-31", 4, "2030-01-01"],
      ["2029-01-01", "2030-12-31", 5, "2031-01-01"],
      ["2030-01-01", "2031-07-31", 5, "2031-08-01"],
    ].each do |today, last_start_date, cohort, too_far|
      it "stops at #{last_start_date} on #{today}" do
        Timecop.travel(Date.parse(today)) do
          expect(described_class.last_start_date).to eq(Date.parse(last_start_date))
          expect(described_class.offered(start_date: Date.parse(last_start_date), year_two_entry: false)).to eq([cohort])
          expect(described_class.offered(start_date: Date.parse(too_far), year_two_entry: true)).to eq([])
        end
      end
    end

    it "offers the next cohort once its academic year is added" do
      Timecop.travel(Date.new(2030, 1, 1)) do
        expect { add_academic_years([2031]) }
          .to change { described_class.offered(start_date: Date.new(2031, 9, 1), year_two_entry: false) }.from([]).to([6])
      end
    end
  end

  it "names the academic year" do
    expect(described_class.academic_year(1)).to eq("2026 to 2027")
    expect(described_class.academic_year(4)).to eq("2029 to 2030")
  end

  it "says when a cohort's academic year has started" do
    Timecop.travel(Date.new(2027, 7, 31)) do
      expect(described_class.started?(1)).to be(true)
      expect(described_class.started?(2)).to be(false)
    end
    Timecop.travel(Date.new(2027, 8, 1)) { expect(described_class.started?(2)).to be(true) }
  end
end
