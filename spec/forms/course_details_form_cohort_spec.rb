# frozen_string_literal: true

require "rails_helper"

# The cohort an EYTDA trainee is joining, from the course start date and the Level 5 declaration.
describe CourseDetailsForm, type: :model do
  let(:level_five_qualification) { true }
  let(:saved) { { itt_start_date: nil, itt_end_date: nil, cohort_number: nil } }
  let(:state) { :incomplete_draft }
  let(:trainee) { create(:trainee, :early_years_teacher_degree_apprenticeship, state, level_five_qualification:, **saved) }
  let(:dates) { { start_day: "1", start_month: "9", start_year: "2027", end_day: "31", end_month: "5", end_year: "2029" } }
  let(:answer) { {} }
  let(:params) { dates.merge(answer) }

  subject(:form) { described_class.new(trainee, params:) }

  around { |example| Timecop.travel(Date.new(2026, 12, 16)) { example.run } }

  before do
    [2025, 2026, 2027, 2028, 2029].each do |year|
      create(:academic_cycle, start_date: Date.new(year, 8, 1), end_date: Date.new(year + 1, 7, 31)) unless AcademicCycle.for_year(year)
    end
  end

  def errors
    form.valid?
    form.errors[:cohort_number]
  end

  context "when two cohorts are offered" do
    it "asks for one" do
      expect(form.offered_cohorts).to eq([1, 2])
      form.preselect_cohort
      expect(errors).to eq(["Select the cohort the trainee is joining."])
    end

    it "asks without an error the first time the question comes up" do
      form.valid?
      form.ask_for_cohort
      expect(form.errors).to be_empty
      expect(form).not_to be_valid
      expect(form).not_to be_cohort_not_provided
    end

    context "with the question already shown" do
      let(:answer) { { cohort_question_shown: "1" } }

      it "keeps the error" do
        form.valid?
        form.ask_for_cohort
        expect(form.errors[:cohort_number]).to be_present
      end
    end

    context "with a cohort chosen" do
      let(:answer) { { cohort_number: "1", cohort_question_shown: "1" } }

      it "saves it" do
        expect(form.save!).to be_truthy
        expect(trainee.reload.cohort_number).to eq(1)
      end
    end

    context "with a cohort that isn't offered" do
      let(:answer) { { cohort_number: "3", cohort_question_shown: "1" } }

      it { expect(errors).to eq(["The course dates have changed. Select the cohort the trainee is joining."]) }
    end
  end

  context "when one cohort is offered" do
    let(:level_five_qualification) { false }
    let(:dates) { super().merge(end_year: "2030") }

    it "selects it" do
      form.preselect_cohort
      expect(form.save!).to be_truthy
      expect(trainee.reload.cohort_number).to eq(2)
    end

    it "isn't complete until it's been saved" do
      expect(errors).to eq(["Select the cohort the trainee is joining."])
    end

    context "when the start date moves and the saved cohort is no longer offered" do
      let(:saved) { { itt_start_date: Date.new(2026, 9, 1), itt_end_date: Date.new(2029, 5, 31), cohort_number: 1 } }

      it "asks again rather than selecting the other one" do
        form.preselect_cohort
        expect(form.selected_cohort).to be_nil
        expect(errors).to eq(["The course dates have changed. Select the cohort the trainee is joining."])
      end
    end

    context "when the Level 5 answer changed and the saved cohort is no longer offered" do
      let(:saved) { { itt_start_date: Date.new(2027, 9, 1), itt_end_date: Date.new(2029, 5, 31), cohort_number: 1 } }

      it { expect(errors).to eq(["The Level 5 declaration has changed. Select the cohort the trainee is joining."]) }
    end

    context "when only the end date moves" do
      let(:saved) { { itt_start_date: Date.new(2027, 9, 1), itt_end_date: Date.new(2030, 3, 31), cohort_number: 2 } }

      it "keeps the cohort" do
        expect(form.save!).to be_truthy
        expect(trainee.reload.cohort_number).to eq(2)
      end
    end
  end

  context "when the course is longer than usual" do
    let(:dates) { super().merge(end_year: "2030") }

    it "asks for both the confirmation and the cohort" do
      form.valid?
      expect(form.errors.attribute_names).to contain_exactly(:extended_course_confirmed, :cohort_number)
    end
  end

  [true, false].each do |year_two_entry|
    context "when the course starts before Cohort 1 and the Level 5 answer is #{year_two_entry ? 'Yes' : 'No'}" do
      let(:level_five_qualification) { year_two_entry }
      let(:dates) { super().merge(start_day: "31", start_month: "7", start_year: "2026", end_month: "3", end_year: "2028") }

      it "offers Cohort 1, with none selected, and can be left blank" do
        form.preselect_cohort
        expect(form.cohort_question?).to be(true)
        expect(form.offered_cohorts).to eq([1])
        expect(form.selected_cohort).to be_nil
        expect(form.save!).to be_truthy
        expect(trainee.reload.cohort_number).to be_nil
        expect(described_class.new(trainee)).to be_cohort_not_provided
      end

      it "needs an answer from 1 August 2026" do
        form = described_class.new(trainee, params: dates.merge(start_day: "1", start_month: "8"))
        form.valid?
        expect(form.errors[:cohort_number]).to be_present
      end

      context "with Cohort 1 chosen" do
        let(:answer) { { cohort_number: "1", cohort_question_shown: "1" } }

        it "saves it" do
          expect(form.save!).to be_truthy
          expect(trainee.reload.cohort_number).to eq(1)
        end
      end

      context "with a later cohort saved before" do
        let(:saved) { { itt_start_date: Date.new(2027, 9, 1), itt_end_date: Date.new(2029, 5, 31), cohort_number: 2 } }

        it "clears it without asking for another" do
          expect(form.cohort_changed_reason).to be_nil
          expect(form.save!).to be_truthy
          expect(trainee.reload.cohort_number).to be_nil
        end
      end
    end

    context "when the start date is too far ahead and the Level 5 answer is #{year_two_entry ? 'Yes' : 'No'}" do
      let(:level_five_qualification) { year_two_entry }

      %w[2028 2030].each do |start_year|
        it "gives the date error for #{start_year}, and doesn't ask for a cohort" do
          form = described_class.new(trainee, params: dates.merge(start_year: start_year, end_year: "2033"))
          form.preselect_cohort
          form.valid?

          expect(form.errors[:itt_start_date]).to eq(["Enter a course start date closer to today"])
          expect(form.errors[:cohort_number]).to be_empty
          expect(form.cohort_question?).to be(false)
          expect(form.selected_cohort).to be_nil
          expect(form.listed_cohorts).to eq([1, 2])
        end
      end
    end
  end

  context "without both dates" do
    let(:dates) { super().merge(end_day: "", end_month: "", end_year: "") }

    it "doesn't ask yet" do
      expect(form.cohort_question?).to be(false)
      expect(errors).to be_empty
    end
  end

  context "with a registered trainee" do
    let(:state) { :submitted_for_trn }

    it "needs an answer, and doesn't select one" do
      form.preselect_cohort
      expect(form.selected_cohort).to be_nil
      expect(errors).to eq(["Select the cohort the trainee is joining."])
      expect(form.missing_fields.flatten).to include(:cohort_number)
    end

    context "with a cohort that's no longer offered" do
      let(:saved) { { itt_start_date: Date.new(2027, 9, 1), itt_end_date: Date.new(2029, 5, 31), cohort_number: 2 } }
      let(:dates) { super().merge(start_year: "2026", end_year: "2028") }

      it "asks for another when the provider changes the dates" do
        expect(errors).to eq(["The course dates have changed. Select the cohort the trainee is joining."])
      end

      it "is missing when the dates were changed another way" do
        trainee.update!(itt_start_date: Date.new(2026, 9, 1))
        expect(described_class.new(trainee).missing_fields.flatten).to include(:cohort_number)
      end
    end
  end

  context "with another route" do
    let(:trainee) { create(:trainee, :provider_led_postgrad, :incomplete_draft) }

    it "doesn't ask" do
      expect(form.offered_cohorts).to eq([])
      expect(errors).to be_empty
    end
  end
end
