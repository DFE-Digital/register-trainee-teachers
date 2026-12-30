# frozen_string_literal: true

require "rails_helper"

describe TraineeStartDateForm, type: :model do
  let(:form_store) { class_double(FormStore) }
  let(:current_cycle) { create(:academic_cycle, :current) }
  let(:previous_cycle) { create(:academic_cycle, previous_cycle: true) }
  let(:start_in_current) { [current_cycle.start_date + 10.days, Time.zone.today].min }
  let(:start_in_previous) { previous_cycle.start_date + 10.days }
  let(:params) do
    {
      year: start_in_previous.year.to_s,
      month: start_in_previous.month.to_s,
      day: start_in_previous.day.to_s,
    }
  end
  let(:trainee) do
    create(
      :trainee,
      :with_funding,
      trainee_start_date: start_in_current,
      itt_start_date: previous_cycle.start_date + 5.days,
      itt_end_date: current_cycle.end_date,
      start_academic_cycle: current_cycle,
      applying_for_bursary: true,
      progress: Progress.new(course_details: true, funding: true),
    )
  end

  subject { described_class.new(trainee, params: params, store: form_store) }

  before do
    allow(form_store).to receive(:get).and_return(nil)
    allow(form_store).to receive(:set).with(trainee.id, :trainee_start_date, nil)
  end

  it "hard-resets funding when the start date moves to another academic year" do
    expect(subject.save!).not_to be(false)

    trainee.reload
    expect(trainee.applying_for_bursary).to be_nil
    expect(trainee.progress.funding).to be(false)
    expect(trainee.progress.funding_removed_reason).to eq("academic_year")
  end

  context "when the start date is set for the first time" do
    let(:trainee) do
      create(
        :trainee,
        trainee_start_date: nil,
        itt_start_date: previous_cycle.start_date + 5.days,
        itt_end_date: current_cycle.end_date,
        start_academic_cycle: nil,
      )
    end

    it "does not record a funding removed reason" do
      expect(subject.save!).not_to be(false)

      expect(trainee.reload.progress.funding_removed_reason).to be_nil
    end
  end

  context "when the start date stays in the same academic year" do
    let(:later_in_current) { [current_cycle.start_date + 40.days, Time.zone.today].min }
    let(:params) do
      {
        year: later_in_current.year.to_s,
        month: later_in_current.month.to_s,
        day: later_in_current.day.to_s,
      }
    end

    it "leaves funding alone" do
      expect { subject.save! }.not_to change { trainee.reload.applying_for_bursary }
      expect(trainee.progress.funding).to be(true)
      expect(trainee.progress.funding_removed_reason).to be_nil
    end
  end
end
