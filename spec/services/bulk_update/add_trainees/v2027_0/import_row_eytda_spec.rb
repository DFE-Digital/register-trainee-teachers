# frozen_string_literal: true

require "rails_helper"

# Early years teacher degree apprenticeship (EYTDA) rows in the 2027.0 CSV.
describe BulkUpdate::AddTrainees::V20270::ImportRow, feature_routes_early_years_teacher_degree_apprenticeship: true do
  subject(:result) { described_class.call(row: row, current_provider: create(:provider)) }

  let(:course_year) { "1" }
  let(:row) do
    csv = Rails.root.join("spec/fixtures/files/bulk_update/trainee_uploads/v2027_0/five_trainees.csv").read
    CSV.parse(csv, headers: true)[0].tap do |row|
      {
        "training_route" => Hesa::CodeSets::TrainingRoutes::MAPPING.key(TRAINING_ROUTE_ENUMS[:early_years_teacher_degree_apprenticeship]),
        "course_subject_1" => "100510",
        "course_age_range" => "13920",
        "course_year" => course_year,
        "itt_start_date" => "2027-09-01",
        "itt_end_date" => "2030-05-31",
        "trainee_start_date" => "2027-09-01",
        "employing_school_urn" => "115795",
        "fund_code" => "2",
        "funding_method" => "6",
      }.each { |column, value| row[column] = value }
    end
  end

  before do
    stub_const("BulkUpdate::AddTrainees::Config::VERSION", "v2027.0")
    create(:nationality, :british)
    create(:school, urn: "115795")
    (2027..2030).each { |year| AcademicCycle.for_year(year) || create(:academic_cycle, cycle_year: year) }
  end

  it "adds the trainee, who has no cohort yet" do
    expect(result.errors).to be_blank
    expect(Trainee.last).to have_attributes(training_route: "early_years_teacher_degree_apprenticeship", cohort_number: nil)
  end

  %w[0 4].each do |year|
    context "with course year #{year}" do
      let(:course_year) { year }

      it "says which years are allowed" do
        expect(result.errors).to eq(["course_year must be the year of training, from 1 to 3, for the training_route provided"])
        expect(Trainee.count).to eq(0)
      end
    end
  end
end
