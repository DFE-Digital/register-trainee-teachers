# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("db/data/20261230100000_move_citizenship_to_its_own_allocation_subject.rb")

RSpec.describe MoveCitizenshipToItsOwnAllocationSubject do
  let(:other_subjects) { create(:allocation_subject, name: AllocationSubjects::OTHER_SUBJECTS) }
  let(:citizenship) { AllocationSubject.find_by(name: AllocationSubjects::CITIZENSHIP) }

  let!(:citizenship_specialism) do
    create(:subject_specialism, name: CourseSubjects::CITIZENSHIP, allocation_subject: other_subjects)
  end
  let!(:law_specialism) do
    create(:subject_specialism, name: CourseSubjects::LAW, allocation_subject: other_subjects)
  end
  let!(:citizenship_trainee) do
    create(:trainee, course_subject_one: CourseSubjects::CITIZENSHIP, course_allocation_subject: other_subjects)
  end
  let!(:law_trainee) do
    create(
      :trainee,
      course_subject_one: CourseSubjects::LAW,
      course_subject_two: CourseSubjects::CITIZENSHIP,
      course_allocation_subject: other_subjects,
    )
  end

  describe "#up" do
    context "when the deprecated Citizenship allocation subject exists" do
      let!(:deprecated_citizenship) do
        create(:allocation_subject, name: "Citizenship", deprecated_on: Date.new(2022, 4, 20))
      end

      before { described_class.new.up }

      it "reuses it and removes the deprecation" do
        expect(citizenship).to eq(deprecated_citizenship)
        expect(citizenship.deprecated_on).to be_nil
      end

      it "moves the Citizenship specialism" do
        expect(citizenship_specialism.reload.allocation_subject).to eq(citizenship)
      end

      it "moves trainees whose first subject is Citizenship" do
        expect(citizenship_trainee.reload.course_allocation_subject).to eq(citizenship)
      end

      it "leaves the other subjects and their trainees untouched" do
        expect(law_specialism.reload.allocation_subject).to eq(other_subjects)
        expect(law_trainee.reload.course_allocation_subject).to eq(other_subjects)
      end
    end

    context "when the Citizenship allocation subject does not exist" do
      before { described_class.new.up }

      it "creates it and moves the specialism and trainees" do
        expect(citizenship_specialism.reload.allocation_subject).to eq(citizenship)
        expect(citizenship_trainee.reload.course_allocation_subject).to eq(citizenship)
      end
    end
  end
end
