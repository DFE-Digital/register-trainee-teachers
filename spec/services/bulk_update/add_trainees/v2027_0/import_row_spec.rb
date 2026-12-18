# frozen_string_literal: true

require "rails_helper"

module BulkUpdate
  module AddTrainees
    RSpec.describe V20270::ImportRow do
      before do
        stub_const("BulkUpdate::AddTrainees::Config::VERSION", "v2027.0")

        create(
          :subject_specialism,
          allocation_subject: allocation_subject,
          name: "primary teaching",
        )
        create(
          :funding_method_subject,
          funding_method: undergrad_funding_rule,
          allocation_subject: allocation_subject,
        )
        create(
          :funding_method_subject,
          funding_method: school_direct_funding_rule,
          allocation_subject: allocation_subject,
        )
      end

      let(:current_provider) { create(:provider) }
      let(:csv) { Rails.root.join("spec/fixtures/files/bulk_update/trainee_uploads/v2027_0/five_trainees.csv").read }
      let(:parsed_csv) { CSV.parse(csv, headers: true) }
      let!(:nationality) { create(:nationality, :british) }
      let(:academic_cycle) { AcademicCycle.for_year(2024) || create(:academic_cycle, cycle_year: 2024) }
      let(:allocation_subject) { create(:allocation_subject) }
      let(:undergrad_funding_rule) do
        create(
          :funding_method,
          training_route: :provider_led_undergrad,
          funding_type: :scholarship,
          academic_cycle: academic_cycle,
        )
      end
      let(:school_direct_funding_rule) do
        create(
          :funding_method,
          training_route: :school_direct_salaried,
          funding_type: :scholarship,
          academic_cycle: academic_cycle,
        )
      end

      describe "#call" do
        let(:result) { described_class.call(row:, current_provider:) }

        context "when the row is invalid" do
          let(:csv) { Rails.root.join("spec/fixtures/files/bulk_update/trainee_uploads/v2027_0/five_trainees_with_failed.csv").read }
          let(:row) { parsed_csv[3] }

          it "does not create a trainee record" do
            expect { result }.not_to change { Trainee.count }

            expect(result.success).to be(false)
            expect(result.error_type).to eq(:validation)
          end
        end

        context "when the row is invalid with customised field names" do
          let(:csv) { Rails.root.join("spec/fixtures/files/bulk_update/trainee_uploads/v2027_0/five_trainees_with_three_errors.csv").read }
          let(:row) { parsed_csv[0] }

          it "does not create a trainee record" do
            expect { result }.not_to change { Trainee.count }

            expect(result.success).to be(false)
            expect(result.error_type).to eq(:validation)

            expect(result.errors).to include("degree_graduation_year Enter a valid graduation year")
            expect(result.errors).to include("degree_graduation_year Enter a year that is in the past, for example 2014")
            expect(result.errors).to include("degree_grade must be entered if specifying a previous UK degree or non-UK degree")
            expect(result.errors).to include("itt_start_date can't be blank")
            expect(result.errors).to include("date_of_birth can't be blank")
            expect(result.errors).to include(/itt_aim has invalid reference data value of '.*'/)
            expect(result.errors).to include(/itt_qualification_aim has invalid reference data value of '.*'/)
          end
        end

        context "when the row is a duplicate" do
          let(:csv) { Rails.root.join("spec/fixtures/files/bulk_update/trainee_uploads/v2027_0/five_trainees.csv").read }
          let(:row) { parsed_csv.first }

          before { described_class.call(row:, current_provider:) }

          it "does not create a trainee record" do
            expect { result }.not_to change { Trainee.count }

            expect(result.success).to be(false)
            expect(result.error_type).to eq(:duplicate)
            expect(result.errors).to eq(["This trainee is already in Register"])
          end
        end

        context "when the row is an early years trainee" do
          let(:row) { parsed_csv.first }

          before do
            create(:subject_specialism, name: CourseSubjects::EARLY_YEARS_TEACHING)

            row["training_route"] = "'18"
            row["course_subject_1"] = "'100510"
            row["course_age_range"] = "'13920"
          end

          it "creates a trainee record" do
            expect { result }.to change { Trainee.count }.by(1)

            expect(result.success).to be(true)
            expect(Trainee.last.course_min_age).to eq(0)
            expect(Trainee.last.course_max_age).to eq(5)
          end

          context "with a non early years course_age_range" do
            before { row["course_age_range"] = "'13918" }

            it "returns a validation error for course_age_range" do
              expect { result }.not_to change { Trainee.count }

              expect(result.success).to be(false)
              expect(result.errors).to include("course_age_range is invalid. It should be `13920` for the training_route provided")
            end
          end
        end

        context "when the row is an iQTS trainee in Taiwan" do
          let(:row) { parsed_csv.first }

          before do
            row["training_route"] = "15"
            row["iqts_country"] = "TW"
            row["non_uk_degree"] = "083"
            row["degree_subject"] = "100485"
            row["degree_country"] = "TW"
            row["degree_graduation_year"] = "2019"
          end

          it "stores the short Taiwan label for the trainee and the degree" do
            expect { result }.to change { Trainee.count }.by(1)

            expect(result.success).to be(true)
            expect(Trainee.last.iqts_country).to eq("Taiwan")
            expect(Trainee.last.degrees.first.country).to eq("Taiwan")
          end
        end

        context "when the row is a teach_learn_change trainee" do
          let(:csv) { Rails.root.join("spec/fixtures/files/bulk_update/trainee_uploads/v2027_0/five_trainees_with_degree.csv").read }
          let(:row) { parsed_csv.first }

          before do
            AcademicCycle.for_year(cycle_year) || create(:academic_cycle, cycle_year:)

            row["training_route"] = "'22"
            row["itt_start_date"] = "'#{cycle_year}-09-01"
            row["trainee_start_date"] = "'#{cycle_year}-09-01"
            row["itt_end_date"] = "'#{cycle_year + 1}-07-01"
          end

          context "with a start date from 2027" do
            let(:cycle_year) { 2027 }

            it "creates a trainee record" do
              expect { result }.to change { Trainee.count }.by(1)

              expect(result.success).to be(true)
              expect(Trainee.last.training_route).to eq(TRAINING_ROUTE_ENUMS[:teach_learn_change])
            end

            context "without a hesa_id" do
              before { row["hesa_id"] = nil }

              it "creates a trainee record without a hesa_id" do
                expect { result }.to change { Trainee.count }.by(1)

                expect(result.success).to be(true)
                expect(Trainee.last.hesa_id).to be_nil
              end
            end
          end

          context "with a start date before 2027" do
            let(:cycle_year) { 2026 }

            it "returns a validation error for training_route" do
              expect { result }.not_to change { Trainee.count }

              expect(result.success).to be(false)
              expect(result.errors).to include(/training_route has invalid reference data value of/)
            end
          end
        end

        context "when the row uses the early years course_age_range without an early years training_route" do
          let(:row) { parsed_csv.first }

          before { row["course_age_range"] = "'13920" }

          it "returns a validation error for course_age_range" do
            expect { result }.not_to change { Trainee.count }

            expect(result.success).to be(false)
            expect(result.errors).to include("course_age_range is invalid. It can only be used for early years training routes")
          end
        end

        context "when the row is valid and does NOT include placement or degree data" do
          let(:row) { parsed_csv.first }

          let!(:training_partner) { create(:training_partner, :scitt, urn: nil) }

          it "creates a trainee record without a training partner" do
            expect { result }.to change { Trainee.count }.by(1)

            expect(result.success).to be(true)
            expect(Trainee.last.training_partner).to be_nil
          end

          it "the record source is set to `CSV`" do
            expect { result }.to change { Trainee.count }.by(1)

            expect(Trainee.last.record_source).to eq(Trainee::CSV_SOURCE)
          end
        end

        context "when the row is valid and includes placement data" do
          let(:csv) { Rails.root.join("spec/fixtures/files/bulk_update/trainee_uploads/v2027_0/five_trainees_with_placement.csv").read }

          context "with a single placement" do
            let(:row) { parsed_csv[-1] }

            it "creates a trainee and a placement record" do
              expect { result }.to change { Trainee.count }.by(1)

              expect(result.success).to be(true)

              placements = Trainee.last.placements

              expect(placements.count).to eq(1)

              placement = placements.last

              expect(placement.name).to eq("Placement 1")
              expect(placement.urn).to eq("773124")

              expect(Trainee.last.degrees.count).to eq(0)
            end
          end

          context "with multiple placements" do
            let(:row) { parsed_csv[0] }

            it "creates a trainee and three placement record" do
              expect { result }.to change { Trainee.count }.by(1)

              expect(result.success).to be(true)

              placements = Trainee.last.placements
              expect(placements.count).to eq(3)

              placement1, placement2, placement3 = placements

              expect(placement1.name).to eq("Placement 1")
              expect(placement1.urn).to eq("609384")

              expect(placement2.name).to eq("Placement 2")
              expect(placement2.urn).to eq("325900")

              expect(placement3.name).to eq("Placement 3")
              expect(placement3.urn).to eq("894261")

              expect(Trainee.last.degrees.count).to eq(0)
            end
          end
        end

        context "when the row is valid and includes degree data" do
          let(:csv) { Rails.root.join("spec/fixtures/files/bulk_update/trainee_uploads/v2027_0/five_trainees_with_degree.csv").read }
          let(:row) { parsed_csv.first }

          it "creates a trainee and a degree record" do
            expect { result }.to change { Trainee.count }.by(1)

            expect(result.success).to be(true)
            expect(Trainee.last.placements.count).to eq(0)
            expect(Trainee.last.degrees.count).to eq(1)
          end
        end

        context "when the row is valid and includes disabilities data" do
          let(:csv) { Rails.root.join("spec/fixtures/files/bulk_update/trainee_uploads/v2027_0/five_trainees_with_disability.csv").read }
          let(:row) { parsed_csv[0] }

          before do
            %i[
              deaf
              blind
              development_condition
              learning_difficulty
              long_standing_illness
              mental_health_condition
              physical_disability_or_mobility_issue
              social_or_communication_impairment
              other
            ].each { |name| create(:disability, name) }
          end

          it "creates a trainee and 9 disability records" do
            expect { result }.to change { Trainee.count }.by(1)

            expect(result.success).to be(true)

            trainee = Trainee.last

            expect(trainee.disabilities.count).to eq(9)

            Disability.pluck(:name).each do |name|
              expect(trainee.disabilities.exists?(name:)).to be(true)
            end
          end
        end
      end
    end
  end
end
