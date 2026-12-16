# frozen_string_literal: true

require "rails_helper"

describe FundingManager do
  let(:current_cycle) { (AcademicCycle.current || create(:academic_cycle, :current)).tap { |cycle| cycle.update!(published: true) } }
  let(:other_subjects) { create(:allocation_subject, name: AllocationSubjects::OTHER_SUBJECTS) }
  let(:citizenship) { create(:allocation_subject, name: AllocationSubjects::CITIZENSHIP) }
  let(:route) { TRAINING_ROUTE_ENUMS[:provider_led_postgrad] }

  def add_bursary(allocation_subject, amount)
    funding_method = create(:funding_method, training_route: route, funding_type: :bursary, amount: amount, academic_cycle: current_cycle)
    create(:funding_method_subject, funding_method:, allocation_subject:)
  end

  def trainee_for(course_subject, allocation_subject)
    build(:trainee, training_route: route, course_subject_one: course_subject, course_allocation_subject: allocation_subject,
                    start_academic_cycle: current_cycle)
  end

  it "maps Citizenship to its own funding subject, not Other subjects" do
    expect(ALLOCATION_SUBJECT_SPECIALISM_MAPPING[AllocationSubjects::CITIZENSHIP]).to eq([CourseSubjects::CITIZENSHIP])
    expect(ALLOCATION_SUBJECT_SPECIALISM_MAPPING[AllocationSubjects::OTHER_SUBJECTS]).not_to include(CourseSubjects::CITIZENSHIP)
  end

  context "with a bursary for Citizenship on its own" do
    before { add_bursary(citizenship, 5_000) }

    it "gives Citizenship trainees the bursary" do
      expect(described_class.new(trainee_for(CourseSubjects::CITIZENSHIP, citizenship)).bursary_amount).to eq(5_000)
    end

    it "does not give it to the rest of Other subjects" do
      expect(described_class.new(trainee_for(CourseSubjects::LAW, other_subjects)).bursary_amount).to be_nil
    end
  end

  context "with a bursary for Other subjects" do
    before { add_bursary(other_subjects, 9_000) }

    it "no longer applies to Citizenship trainees" do
      expect(described_class.new(trainee_for(CourseSubjects::CITIZENSHIP, citizenship)).bursary_amount).to be_nil
    end
  end
end
