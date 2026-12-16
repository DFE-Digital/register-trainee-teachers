# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/data/20261210110000_split_citizenship_from_other_subjects.rb")

RSpec.describe SplitCitizenshipFromOtherSubjects do
  let!(:other_subjects) { create(:allocation_subject, name: AllocationSubjects::OTHER_SUBJECTS) }
  let!(:retired_citizenship) { create(:allocation_subject, name: AllocationSubjects::CITIZENSHIP, deprecated_on: Date.new(2022, 4, 20)) }
  let!(:citizenship_specialism) { create(:subject_specialism, name: CourseSubjects::CITIZENSHIP, allocation_subject: other_subjects) }
  let!(:law_specialism) { create(:subject_specialism, name: CourseSubjects::LAW, allocation_subject: other_subjects) }

  let(:cycle_2026) { AcademicCycle.for_year(2026) || create(:academic_cycle, cycle_year: 2026) }
  let(:cycle_2027) { AcademicCycle.for_year(2027) || create(:academic_cycle, cycle_year: 2027) }

  def trainee_starting_in(cycle, *traits, course_subject_one: CourseSubjects::CITIZENSHIP)
    create(:trainee, *traits, course_subject_one: course_subject_one, course_allocation_subject: other_subjects,
                              itt_start_date: cycle.start_date + 1.month, trainee_start_date: cycle.start_date + 1.month,
                              itt_end_date: cycle.end_date)
  end

  def citizenship_trainee(cycle, *traits) = trainee_starting_in(cycle, *traits)

  describe "#up" do
    let!(:draft_2027) { citizenship_trainee(cycle_2027, :draft) }
    let!(:registered_2027) { citizenship_trainee(cycle_2027, :submitted_for_trn) }
    let!(:draft_2026) { citizenship_trainee(cycle_2026, :draft) }
    let!(:law_2027) { trainee_starting_in(cycle_2027, :draft, course_subject_one: CourseSubjects::LAW) }

    before { described_class.new.up }

    it "is set up with trainees in the right years" do
      expect([draft_2027, registered_2027, law_2027].map(&:start_academic_cycle_id)).to all(eq(cycle_2027.id))
      expect(draft_2026.start_academic_cycle_id).to eq(cycle_2026.id)
    end

    it "brings back the retired Citizenship funding subject" do
      expect(retired_citizenship.reload.deprecated_on).to be_nil
      expect(AllocationSubject.where(name: AllocationSubjects::CITIZENSHIP).count).to eq(1)
    end

    it "moves the Citizenship course subject to it and leaves the rest of Other subjects" do
      expect(citizenship_specialism.reload.allocation_subject).to eq(retired_citizenship)
      expect(law_specialism.reload.allocation_subject).to eq(other_subjects)
    end

    it "moves Citizenship trainees starting in 2027 to 2028 or later" do
      expect(draft_2027.reload.course_allocation_subject).to eq(retired_citizenship)
      expect(registered_2027.reload.course_allocation_subject).to eq(retired_citizenship)
    end

    it "leaves earlier years and other subjects under Other subjects" do
      expect(draft_2026.reload.course_allocation_subject).to eq(other_subjects)
      expect(law_2027.reload.course_allocation_subject).to eq(other_subjects)
    end
  end

  describe "#up when there is no Citizenship funding subject" do
    before do
      retired_citizenship.destroy!
      described_class.new.up
    end

    it "creates one" do
      citizenship = AllocationSubject.find_by!(name: AllocationSubjects::CITIZENSHIP)
      expect(citizenship.deprecated_on).to be_nil
      expect(citizenship_specialism.reload.allocation_subject).to eq(citizenship)
    end
  end

  describe "#down" do
    let!(:draft_2027) { citizenship_trainee(cycle_2027, :draft) }

    before do
      described_class.new.up
      described_class.new.down
    end

    it "puts Citizenship back under Other subjects" do
      expect(citizenship_specialism.reload.allocation_subject).to eq(other_subjects)
      expect(draft_2027.reload.course_allocation_subject).to eq(other_subjects)
      expect(retired_citizenship.reload.deprecated_on).to be_present
    end
  end
end
