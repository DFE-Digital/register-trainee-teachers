# frozen_string_literal: true

require "rails_helper"

module Submissions
  describe ApiTrnValidator, type: :model do
    subject(:errors) { described_class.new(trainee:).all_errors }

    around { |example| Timecop.travel(Date.new(2027, 12, 16)) { example.run } }

    context "with an EYTDA trainee, as the API has no cohort field" do
      let(:trainee) do
        build(:trainee, :early_years_teacher_degree_apprenticeship, :incomplete_draft,
              itt_start_date: start_date, itt_end_date: Date.new(2030, 5, 31), cohort_number: nil)
      end
      let(:start_date) { Date.new(2027, 9, 1) }

      it "doesn't ask for the cohort" do
        expect(errors).not_to include(:course_details)
      end

      context "when something else is wrong" do
        let(:start_date) { nil }

        it "still gives that error" do
          expect(errors[:course_details]).to include(:itt_start_date)
        end
      end
    end
  end
end
