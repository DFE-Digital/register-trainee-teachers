# frozen_string_literal: true

require "rails_helper"

RSpec.describe Api::V20270::TraineeAttributes do
  include ErrorMessageHelper

  subject { described_class.new }

  describe "validations" do
    it { is_expected.to validate_presence_of(:diversity_disclosure) }
    it { is_expected.to validate_presence_of(:study_mode) }
    it { is_expected.to validate_presence_of(:hesa_id) }
    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_length_of(:email).is_at_most(255) }

    it {
      expect(subject).to validate_inclusion_of(:nationality)
        .in_array(ReferenceData::NATIONALITIES.names_with_hesa_codes)
        .with_message(/has invalid reference data value of '.*'. Example values include #{format_reference_data_list(ReferenceData::NATIONALITIES.hesa_codes)}\.\.\./)
        .allow_blank
    }

    it {
      expect(subject).to validate_inclusion_of(:training_initiative)
        .in_array(
          Hesa::CodeSets::TrainingInitiatives::MAPPING.values + [ROUTE_INITIATIVES_ENUMS[:no_initiative]],
        )
        .with_message(/has invalid reference data value of '.*'. Valid values are #{Hesa::CodeSets::TrainingInitiatives::MAPPING.keys.map { |v| "'#{v}'" }.join(', ')}/)
    }

    describe "first_names" do
      it { is_expected.to validate_presence_of(:first_names) }
      it { is_expected.to validate_length_of(:first_names).is_at_most(60) }
    end

    describe "last_name" do
      it { is_expected.to validate_presence_of(:last_name) }
      it { is_expected.to validate_length_of(:last_name).is_at_most(60) }
    end

    describe "middle_names" do
      it { is_expected.to validate_length_of(:middle_names).is_at_most(60) }
    end

    describe "hesa_id" do
      context "when the training route is iQTS" do
        subject { described_class.new(training_route: TRAINING_ROUTE_ENUMS[:iqts]) }

        it { is_expected.not_to validate_presence_of(:hesa_id) }
      end

      context "when the training route is HPITT" do
        subject { described_class.new(training_route: TRAINING_ROUTE_ENUMS[:hpitt_postgrad]) }

        it { is_expected.not_to validate_presence_of(:hesa_id) }
      end

      context "when the training route is Teach Learn Change" do
        subject { described_class.new(training_route: TRAINING_ROUTE_ENUMS[:teach_learn_change]) }

        it { is_expected.not_to validate_presence_of(:hesa_id) }
      end

      describe "length" do
        subject { described_class.new(hesa_id: SecureRandom.random_number(10**character_length).to_s.rjust(character_length, "0")) }

        context "with 13 chars" do
          let(:character_length) { 13 }

          it "is valid" do
            subject.validate

            expect(subject.errors[:hesa_id]).to be_empty
          end
        end

        context "with 17 chars" do
          let(:character_length) { 17 }

          it "is valid" do
            subject.validate

            expect(subject.errors[:hesa_id]).to be_empty
          end
        end

        context "with anything else" do
          let(:character_length) { 12 }

          it "is invalid" do
            subject.validate

            expect(subject.errors[:hesa_id]).to contain_exactly("must be 13 or 17 characters")
          end
        end
      end
    end

    describe "email" do
      context "with uppercase TLD" do
        before do
          subject.email = "valid@example.COM"
        end

        it "is valid" do
          subject.validate
          expect(subject.errors[:email]).to be_empty
        end
      end
    end

    describe "sex" do
      context "when empty" do
        subject { described_class.new(sex: "") }

        it {
          subject.validate

          expect(subject.errors[:sex]).to contain_exactly("can't be blank")
          expect(subject.all_errors).to eq(subject.errors)
        }
      end

      context "when nil" do
        subject { described_class.new(sex: nil) }

        it {
          subject.validate

          expect(subject.errors[:sex]).to contain_exactly("can't be blank")
        }
      end

      context "when not included in the list of HESA sexes" do
        subject { described_class.new(sex: 100) }

        it {
          subject.validate

          expect(subject.errors[:sex]&.first).to match(/has invalid reference data value of '.*'. Valid values are #{Hesa::CodeSets::Sexes::MAPPING.keys.map { |v| "'#{v}'" }.join(', ')}/)
        }
      end

      context "when included in the list of HESA sexes" do
        Hesa::CodeSets::Sexes::MAPPING.each_value do |sex|
          subject { described_class.new(sex:) }

          it "is expected to allow #{sex}" do
            subject.validate

            expect(subject.errors[:sex]).to be_blank
          end
        end
      end
    end

    describe "course_subject_one" do
      context "when empty" do
        subject { described_class.new(course_subject_one: "") }

        it {
          subject.validate

          expect(subject.errors[:course_subject_one]).to contain_exactly("can't be blank")
        }
      end

      context "when nil" do
        subject { described_class.new(course_subject_one: nil) }

        it {
          subject.validate

          expect(subject.errors[:course_subject_one]).to contain_exactly("can't be blank")
        }
      end

      context "when not included in the list of HESA course subjects" do
        subject { described_class.new(course_subject_one: "random subject") }

        it {
          subject.validate

          expect(subject.errors[:course_subject_one]).to contain_exactly(
            "has invalid reference data value of 'random subject'. Example values include #{format_reference_data_list(ReferenceData::COURSE_SUBJECTS.hesa_codes)}...",
          )
        }
      end

      context "when included in the list of HESA course subjects" do
        Hesa::CodeSets::CourseSubjects::MAPPING.each_value do |course_subject|
          subject { described_class.new(course_subject_one: course_subject) }

          before do
            subject.validate
          end

          it "is expected to allow #{course_subject}" do
            expect(subject.errors[:course_subject_one]).to be_blank
          end
        end
      end

      context "with a primary education phase" do
        subject { described_class.new(course_max_age: 11) }

        it "is valid when primary teaching" do
          subject.course_subject_one = "primary teaching"

          subject.validate

          expect(subject.errors[:course_subject_one]).to be_empty
        end

        it "is invalid when not primary teaching" do
          subject.course_subject_one = "historical linguistics"

          subject.validate

          expect(subject.errors[:course_subject_1]).to contain_exactly(
            "is invalid. It should be `100511` for the course_age_range provided",
          )
        end

        context "when empty" do
          before do
            subject.course_subject_one = ""
          end

          it {
            subject.validate

            expect(subject.errors[:course_subject_one]).to contain_exactly("can't be blank")
          }
        end

        context "when nil" do
          before do
            subject.course_subject_one = nil
          end

          it {
            subject.validate

            expect(subject.errors[:course_subject_one]).to contain_exactly("can't be blank")
          }
        end
      end

      context "with an early years training route" do
        before do
          subject.training_route = TRAINING_ROUTE_ENUMS[:early_years_postgrad]
        end

        it "is valid when early years teaching" do
          subject.course_subject_one = "early years teaching"

          subject.validate

          expect(subject.errors[:course_subject_1]).to be_empty
        end

        it "is invalid when not early years teaching" do
          subject.course_subject_one = "primary teaching"

          subject.validate

          expect(subject.errors[:course_subject_1]).to contain_exactly(
            "is invalid. It should be `100510` for the training_route provided",
          )
        end
      end
    end

    %i[course_subject_two course_subject_three].each do |course_subject|
      it {
        expect(subject).to validate_inclusion_of(course_subject)
          .in_array(Hesa::CodeSets::CourseSubjects::MAPPING.values)
          .with_message(/has invalid reference data value of '.*'/)
          .allow_blank
      }
    end

    describe "study_mode" do
      context "when empty" do
        subject { described_class.new(study_mode: "") }

        it {
          subject.validate

          expect(subject.errors[:study_mode]).to contain_exactly("can't be blank")
        }
      end

      context "when nil" do
        subject { described_class.new(study_mode: nil) }

        it {
          subject.validate

          expect(subject.errors[:study_mode]).to contain_exactly("can't be blank")
        }
      end

      context "when not included in the list of HESA study modes" do
        subject { described_class.new(study_mode: 2) }

        it {
          subject.validate

          expect(subject.errors[:study_mode]&.first).to match(/has invalid reference data value of '.*'. Valid values are #{Hesa::CodeSets::StudyModes::MAPPING.keys.map { |v| "'#{v}'" }.join(', ')}/)
        }
      end

      context "when included in the list of HESA study modes" do
        TRAINEE_STUDY_MODE_ENUMS.each_key do |study_mode|
          subject { described_class.new(study_mode:) }

          it "is expected to allow #{study_mode}" do
            subject.validate

            expect(subject.errors[:study_mode]).to be_blank
          end
        end
      end

      context "when training_route is assessment_only" do
        before do
          subject.training_route = TRAINING_ROUTE_ENUMS[:assessment_only]
        end

        it "does not require study_mode" do
          subject.validate

          expect(subject.errors[:study_mode]).to be_blank
        end
      end

      context "when training_route is early_years_assessment_only" do
        before do
          subject.training_route = TRAINING_ROUTE_ENUMS[:early_years_assessment_only]
        end

        it "does not require study_mode" do
          subject.validate

          expect(subject.errors[:study_mode]).to be_blank
        end
      end
    end

    it {
      expect(subject).to validate_inclusion_of(:ethnicity)
        .in_array(ReferenceData::ETHNICITIES.names_with_hesa_codes)
        .with_message(/has invalid reference data value of '.*'. Example values include #{format_reference_data_list(ReferenceData::ETHNICITIES.hesa_codes)}\.\.\./)
        .allow_blank
    }

    describe "#sex" do
      it { is_expected.to validate_presence_of(:sex) }

      describe "inclusion" do
        it do
          expect(subject).to validate_inclusion_of(:sex)
            .in_array(Hesa::CodeSets::Sexes::MAPPING.values)
            .with_message(/has invalid reference data value of '.*'. Valid values are #{Hesa::CodeSets::Sexes::MAPPING.keys.map { |v| "'#{v}'" }.join(', ')}/)
        end
      end
    end

    describe "training_route" do
      it { is_expected.to validate_presence_of(:training_route) }

      describe "inclusion" do
        context "when trainee_start_date is present" do
          let!(:academic_cycle) { create(:academic_cycle, cycle_year:) }
          let(:unsupported_routes) { [TRAINING_ROUTE_ENUMS[:school_direct_tuition_fee]] }

          before do
            Timecop.travel academic_cycle.start_date

            subject.trainee_start_date = academic_cycle.start_date.iso8601
          end

          context "when AcademicCycle#start_date < 2023" do
            let(:cycle_year) { 2022 }

            it do
              expect(subject).to validate_inclusion_of(:training_route)
                .in_array(Hesa::CodeSets::TrainingRoutes::MAPPING.values.excluding(TRAINING_ROUTE_ENUMS[:school_direct_tuition_fee], TRAINING_ROUTE_ENUMS[:teach_learn_change], TRAINING_ROUTE_ENUMS[:early_years_teacher_degree_apprenticeship]))
                .with_message(/has invalid reference data value of '.*'/)
            end
          end

          context "when AcademicCycle::start_date == 2023" do
            let(:cycle_year) { 2023 }

            it do
              expect(subject).to validate_inclusion_of(:training_route)
                .in_array(Hesa::CodeSets::TrainingRoutes::MAPPING.values.excluding(TRAINING_ROUTE_ENUMS[:school_direct_tuition_fee], TRAINING_ROUTE_ENUMS[:teach_learn_change], TRAINING_ROUTE_ENUMS[:early_years_teacher_degree_apprenticeship]))
                .with_message(/has invalid reference data value/)
            end

            it "includes full details in the error message" do
              subject.training_route = "9"
              subject.validate

              expect(subject.errors[:training_route]).to include(
                "has invalid reference data value of '9'. Example values include '03', '09', '10', '11', '12', '14', '15', '16', '17', '18'...",
              )
            end
          end

          context "when AcademicCycle::start_date > 2023" do
            let(:cycle_year) { 2024 }

            it do
              expect(subject).to validate_inclusion_of(:training_route)
                .in_array(Hesa::CodeSets::TrainingRoutes::MAPPING.values.excluding(TRAINING_ROUTE_ENUMS[:school_direct_tuition_fee], TRAINING_ROUTE_ENUMS[:teach_learn_change], TRAINING_ROUTE_ENUMS[:early_years_teacher_degree_apprenticeship]))
                .with_message(/has invalid reference data value of '.*'/)
            end
          end

          context "when AcademicCycle::for_date is nil" do
            let(:cycle_year) { 2024 }

            before do
              allow(AcademicCycle).to receive(:for_date)
            end

            it do
              expect(subject).to validate_inclusion_of(:training_route)
                .in_array(Hesa::CodeSets::TrainingRoutes::MAPPING.values.excluding(TRAINING_ROUTE_ENUMS[:school_direct_tuition_fee]))
                .with_message(/has invalid reference data value of '.*'/)
            end
          end

          context "when AcademicCycle::for_date is 2021" do
            let(:cycle_year) { 2021 }

            it do
              expect(subject).to validate_inclusion_of(:training_route)
                .in_array(Hesa::CodeSets::TrainingRoutes::MAPPING.values.excluding(TRAINING_ROUTE_ENUMS[:provider_led_postgrad], TRAINING_ROUTE_ENUMS[:school_direct_tuition_fee], TRAINING_ROUTE_ENUMS[:teach_learn_change], TRAINING_ROUTE_ENUMS[:early_years_teacher_degree_apprenticeship]))
                .with_message(/has invalid reference data value of '.*'/)
            end
          end

          context "when AcademicCycle::for_date is 2027" do
            let(:cycle_year) { 2027 }

            it do
              expect(subject).to validate_inclusion_of(:training_route)
                .in_array(Hesa::CodeSets::TrainingRoutes::MAPPING.values.excluding(TRAINING_ROUTE_ENUMS[:school_direct_tuition_fee]))
                .with_message(/has invalid reference data value of '.*'/)
            end
          end

          context "when trainee_start_date is not valid" do
            let(:cycle_year) { 2025 }

            before do
              Timecop.return
            end

            it do
              expect(subject).not_to validate_inclusion_of(:training_route)
                .in_array(Hesa::CodeSets::TrainingRoutes::MAPPING.values.excluding(TRAINING_ROUTE_ENUMS[:provider_led_postgrad], TRAINING_ROUTE_ENUMS[:school_direct_tuition_fee]))
            end
          end
        end
      end
    end

    describe "date_of_birth" do
      it { is_expected.to validate_presence_of(:date_of_birth) }

      context "when valid" do
        before do
          subject.date_of_birth = 16.years.ago.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:date_of_birth]).to be_blank
        end
      end

      context "when invalid" do
        before do
          subject.date_of_birth = "14/11/23"
        end

        it do
          subject.validate

          expect(subject.errors[:date_of_birth]).to contain_exactly("is invalid")
        end
      end

      context "when under 16 years old" do
        before do
          subject.date_of_birth = 15.years.ago.iso8601
        end

        it "is invalid" do
          subject.validate

          expect(subject.errors[:date_of_birth]).to contain_exactly("cannot be less than 16 years ago")
        end
      end

      context "when future date" do
        before do
          subject.date_of_birth = 1.year.from_now.iso8601
        end

        it "is invalid" do
          subject.validate

          expect(subject.errors[:date_of_birth]).to contain_exactly("must be in the past")
        end
      end

      context "when past date" do
        before do
          subject.date_of_birth = 101.years.ago.iso8601
        end

        it "is invalid" do
          subject.validate

          expect(subject.errors[:date_of_birth]).to include("is invalid")
        end
      end
    end

    describe "itt_start_date" do
      it { is_expected.to validate_presence_of(:itt_start_date) }

      context "when valid" do
        before do
          subject.itt_start_date = Time.zone.today.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:itt_start_date]).to be_blank
        end
      end

      context "when invalid" do
        before do
          subject.itt_start_date = "14/11/23"
        end

        it do
          subject.validate

          expect(subject.errors[:itt_start_date]).to contain_exactly("is invalid")
        end
      end

      context "when in the future but within next year" do
        before do
          subject.itt_start_date = 1.month.from_now.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:itt_start_date]).to be_blank
        end
      end

      context "when in the future beyond next year" do
        before do
          subject.itt_start_date = 2.years.from_now.beginning_of_year.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:itt_start_date]).to contain_exactly("must not be more than one year in the future")
          expect(subject.errors.full_messages).to include("itt_start_date must not be more than one year in the future")
        end
      end
    end

    describe "itt_end_date" do
      it { is_expected.to validate_presence_of(:itt_end_date) }

      context "when valid" do
        before do
          subject.itt_end_date = Time.zone.today.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:itt_end_date]).to be_blank
        end
      end

      context "when invalid" do
        before do
          subject.itt_end_date = "14/11/23"
        end

        it do
          subject.validate

          expect(subject.errors[:itt_end_date]).to contain_exactly("is invalid")
        end
      end

      context "when more than 10 years in the past" do
        before do
          subject.itt_start_date = 12.years.ago.to_date.iso8601
          subject.itt_end_date = 11.years.ago.to_date.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:itt_end_date]).to contain_exactly("must be within the last 10 years")
        end
      end

      context "when more than 5 years in the future" do
        before do
          subject.itt_start_date = Time.zone.today.iso8601
          subject.itt_end_date = 6.years.from_now.to_date.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:itt_end_date]).to contain_exactly("must be within the next 5 years")
        end
      end
    end

    describe "trainee_start_date" do
      context "when valid" do
        before do
          subject.trainee_start_date = Time.zone.today.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:trainee_start_date]).to be_blank
        end
      end

      context "when blank" do
        before do
          subject.trainee_start_date = nil
        end

        it do
          subject.validate

          expect(subject.errors[:trainee_start_date]).to be_blank
        end
      end

      context "when not provided" do
        it do
          subject.validate

          expect(subject.errors[:trainee_start_date]).to be_blank
        end
      end

      context "when not provided but itt_start_date is provided" do
        before do
          subject.itt_start_date = Time.zone.today.iso8601
        end

        it "copies the itt_start_date and is valid" do
          subject.validate

          expect(subject.errors[:trainee_start_date]).to be_blank
          expect(subject.trainee_start_date).to eq(subject.itt_start_date)
        end
      end

      context "when badly formatted" do
        before do
          subject.trainee_start_date = "14/11/23"
        end

        it do
          subject.validate

          expect(subject.errors[:trainee_start_date]).to contain_exactly("is invalid")
        end
      end

      context "when in future" do
        before do
          subject.trainee_start_date = 1.month.from_now.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:trainee_start_date]).to contain_exactly("must be in the past")
        end
      end

      context "when in future but matches itt_start_date" do
        before do
          subject.itt_start_date = 1.month.from_now.iso8601
          subject.trainee_start_date = subject.itt_start_date
        end

        it do
          subject.validate

          expect(subject.errors[:trainee_start_date]).to be_empty
        end
      end
    end

    describe "degrees_attributes" do
      context "with duplicate attributes" do
        before do
          subject.degrees_attributes = [
            Api::V20270::DegreeAttributes.new(
              {
                grade: "02",
                subject: "100485",
                institution: "0117",
                uk_degree: "083",
                graduation_year: "2024",
              },
            ),
            Api::V20270::DegreeAttributes.new(
              {
                grade: "02",
                subject: "100485",
                institution: "0117",
                uk_degree: "083",
                graduation_year: "2024",
              },
            ),
          ]
        end

        it "returns errors" do
          subject.validate

          expect(subject.errors[:degrees_attributes]).to include(
            "degrees_attributes contains duplicate degrees",
          )
        end
      end

      context "without duplicate attributes" do
        before do
          subject.degrees_attributes =
            [
              Api::V20270::DegreeAttributes.new(
                {
                  grade: "02",
                  subject: "100485",
                  institution: "0117",
                  uk_degree: "083",
                  graduation_year: "2024",
                },
              ),
            ]
        end

        it "does not return errors" do
          subject.validate

          expect(subject.errors[:degrees_attributes]).not_to include(
            "degrees_attributes contains duplicate degrees",
          )
        end
      end

      context "when training_route is present" do
        context "when requires_degree? is true" do
          before do
            subject.training_route = TRAINING_ROUTE_ENUMS[:provider_led_postgrad]
          end

          context "with empty degrees_attributes" do
            before do
              subject.degrees_attributes = []
            end

            it do
              subject.validate

              expect(subject.errors[:degrees_attributes]).to contain_exactly("degrees_attributes must be entered if specifying a postgraduate training_route")
            end
          end

          context "with present degrees_attributes" do
            before do
              subject.degrees_attributes = [Api::V20270::DegreeAttributes.new({})]
            end

            it do
              subject.validate

              expect(subject.errors[:degrees_attributes]).not_to include("can't be blank")
            end
          end
        end

        context "when requires_degree? is false" do
          before do
            subject.training_route = TRAINING_ROUTE_ENUMS[:provider_led_undergrad]
            subject.degrees_attributes = []
          end

          it do
            subject.validate

            expect(subject.errors[:degrees_attributes]).to be_blank
          end
        end
      end

      context "when training_route is not present" do
        before do
          subject.training_route = nil
        end

        it do
          subject.validate

          expect(subject.errors[:degrees_attributes]).to be_blank
        end
      end

      context "when in the future" do
        before do
          subject.trainee_start_date = 1.month.from_now.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:trainee_start_date]).to contain_exactly("must be in the past")
          expect(subject.errors.full_messages).to include("trainee_start_date must be in the past")
        end
      end

      context "when more than 10 years in the past" do
        before do
          subject.trainee_start_date = 11.years.ago.iso8601
        end

        it do
          subject.validate

          expect(subject.errors[:trainee_start_date]).to contain_exactly("Cannot be more than 10 years in the past")
          expect(subject.errors.full_messages).to include("trainee_start_date Cannot be more than 10 years in the past")
        end
      end
    end

    describe "iqts_country" do
      context "when training route is IQTS" do
        before do
          subject.training_route = TRAINING_ROUTE_ENUMS[:iqts]
        end

        context "when blank" do
          it "is invalid" do
            subject.validate

            expect(subject.errors[:iqts_country]).to contain_exactly("can't be blank")
          end
        end

        context "when not a valid country" do
          before do
            subject.iqts_country = "InvalidCountry"
          end

          it "is invalid" do
            subject.validate

            expect(subject.errors[:iqts_country]).to contain_exactly(
              "has invalid reference data value of 'InvalidCountry'. Example values include 'AD', 'AE', 'AF', 'AG', 'AI', 'AL', 'AM', 'AO', 'AR', 'AS'...",
            )
          end
        end

        context "when a valid country" do
          before do
            subject.iqts_country = Hesa::CodeSets::Countries::MAPPING.values.sample
          end

          it "is valid" do
            subject.validate

            expect(subject.errors[:iqts_country]).to be_empty
          end
        end
      end

      context "when training route is not IQTS" do
        before do
          subject.training_route = TRAINING_ROUTE_ENUMS[:provider_led_postgrad]
        end

        it "does not validate iqts_country" do
          subject.validate

          expect(subject.errors[:iqts_country]).to be_empty
        end
      end
    end
  end

  describe "nested attribute validations" do
    let(:placement_attributes) { [Api::V20270::PlacementAttributes.new({})] }
    let(:degrees_attributes) { [Api::V20270::DegreeAttributes.new({})] }
    let(:nationalisations_attributes) { [Api::V20270::NationalityAttributes.new({})] }
    let(:hesa_trainee_detail_attributes) { Api::V20270::HesaTraineeDetailAttributes.new({}) }

    before do
      subject.placements_attributes = placement_attributes
      subject.degrees_attributes = degrees_attributes
      subject.nationalisations_attributes = nationalisations_attributes
      subject.hesa_trainee_detail_attributes = hesa_trainee_detail_attributes
    end

    it "calls valid? on each placement attribute" do
      expect(placement_attributes).to all(receive(:valid?))
      subject.valid?
    end

    it "calls valid? on each degree attribute" do
      expect(degrees_attributes).to all(receive(:valid?))
      subject.valid?
    end

    it "calls valid? on each nationalisation attribute" do
      expect(nationalisations_attributes).to all(receive(:valid?))
      subject.valid?
    end

    it "calls valid? on the hesa_trainee_detail attribute" do
      expect(hesa_trainee_detail_attributes).to receive(:valid?)
      subject.valid?
    end
  end

  describe ".from_trainee" do
    let(:trainee) { create(:trainee, :with_hesa_trainee_detail, :disabled_with_disabilities_disclosed, :completed, sex: :prefer_not_to_say) }
    let(:blind_disability) { create(:disability, :blind) }
    let(:deaf_disability) { create(:disability, :deaf) }
    let(:trainee_disability) { trainee.disabilities.to_h { |disability| [:disability_id, disability.id] } }

    before do
      blind_disability
      deaf_disability
    end

    context "with empty params" do
      subject(:attributes) { described_class.from_trainee(trainee, {}) }

      it "pulls HesaTraineeDetail attributes from association" do
        expect(attributes.hesa_trainee_detail_attributes).to be_present

        Api::V20270::HesaTraineeDetailAttributes::ATTRIBUTES.each do |attr|
          expect(attributes.hesa_trainee_detail_attributes.send(attr)).to be_present
        end
      end

      it "correct sets both hesa_disabilities & trainee_disabilities_attributes" do
        expect(attributes.hesa_trainee_detail_attributes.hesa_disabilities).to match({ "disability1" => "55" })
        expect(attributes.trainee_disabilities_attributes).to match([trainee_disability])
      end

      it "correctly sets the sex attribute as an integer" do
        expect(attributes.sex).to eq(Trainee.sexes[:prefer_not_to_say])
      end
    end

    context "with additional hesa_disabilities disability2" do
      subject(:attributes) { described_class.from_trainee(trainee, { hesa_disabilities: { "disability2" => "58" } }) }

      it "pulls HesaTraineeDetail attributes from association" do
        expect(attributes.hesa_trainee_detail_attributes).to be_present

        Api::V20270::HesaTraineeDetailAttributes::ATTRIBUTES.each do |attr|
          expect(attributes.hesa_trainee_detail_attributes.send(attr)).to be_present
        end
      end

      it "correct sets both hesa_disabilities & trainee_disabilities_attributes" do
        expect(attributes.hesa_trainee_detail_attributes.hesa_disabilities).to match({ "disability1" => "55", "disability2" => "58" })
        expect(attributes.trainee_disabilities_attributes).to match([trainee_disability, { disability_id: blind_disability.id }])
      end
    end

    context "with replacing hesa_disabilities disability1" do
      subject(:attributes) { described_class.from_trainee(trainee, { hesa_disabilities: { "disability1" => "58" } }) }

      it "pulls HesaTraineeDetail attributes from association" do
        expect(attributes.hesa_trainee_detail_attributes).to be_present

        Api::V20270::HesaTraineeDetailAttributes::ATTRIBUTES.each do |attr|
          expect(attributes.hesa_trainee_detail_attributes.send(attr)).to be_present
        end
      end

      it "correct sets both hesa_disabilities & trainee_disabilities_attributes" do
        expect(attributes.hesa_trainee_detail_attributes.hesa_disabilities).to match({ "disability1" => "58" })
        expect(attributes.trainee_disabilities_attributes).to match([{ disability_id: blind_disability.id }])
      end
    end

    context "with replacing hesa_disabilities disability1 and adding hesa_disabilities disability2" do
      subject(:attributes) { described_class.from_trainee(trainee, { hesa_disabilities: { "disability1" => "57", "disability2" => "58" } }) }

      it "pulls HesaTraineeDetail attributes from association" do
        expect(attributes.hesa_trainee_detail_attributes).to be_present

        Api::V20270::HesaTraineeDetailAttributes::ATTRIBUTES.each do |attr|
          expect(attributes.hesa_trainee_detail_attributes.send(attr)).to be_present
        end
      end

      it "correct sets both hesa_disabilities & trainee_disabilities_attributes" do
        expect(attributes.hesa_trainee_detail_attributes.hesa_disabilities).to match({ "disability1" => "57", "disability2" => "58" })
        expect(attributes.trainee_disabilities_attributes).to match([{ disability_id: deaf_disability.id }, { disability_id: blind_disability.id }])
      end
    end

    context "with hesa_disabilities disability1 set to blank and disability2 set to null" do
      subject(:attributes) { described_class.from_trainee(trainee, { hesa_disabilities: { "disability1" => "", "disability2" => "null" } }) }

      it "pulls HesaTraineeDetail attributes from association" do
        expect(attributes.hesa_trainee_detail_attributes).to be_present

        Api::V20270::HesaTraineeDetailAttributes::ATTRIBUTES.each do |attr|
          expect(attributes.hesa_trainee_detail_attributes.send(attr)).to be_present
        end
      end

      it "correct sets both hesa_disabilities & trainee_disabilities_attributes" do
        expect(attributes.hesa_trainee_detail_attributes.hesa_disabilities).to match({ "disability1" => "", "disability2" => "null" })
        expect(attributes.trainee_disabilities_attributes).to be_empty
      end
    end
  end

  describe "#deep_attributes" do
    let(:params) do
      {
        first_names: "Orval",
        last_name: "Erdman",
        email: "Orval.Erdman@example.com",
        middle_names: "Strosin",
        training_route: "assessment_only",
        sex: "prefer_not_to_say",
        diversity_disclosure: "diversity_not_disclosed",
        ethnic_group: nil,
        ethnic_background: nil,
        disability_disclosure: nil,
        course_subject_one: "mathematics",
        trn: nil,
        course_subject_two: nil,
        course_subject_three: nil,
        study_mode: "full_time",
        application_choice_id: nil,
        previous_last_name: "Mueller",
        itt_aim: "201",
        course_study_mode: "01",
        course_year: 2024,
        course_age_range: "13918",
        pg_apprenticeship_start_date: 2.months.from_now.iso8601,
        funding_method: "13919",
      }
    end

    subject(:attributes) { described_class.new(params) }

    it "wraps all hesa trainee detail attributes" do
      deep_attributes = attributes.deep_attributes.with_indifferent_access

      expect(deep_attributes).to have_key(:hesa_trainee_detail_attributes)
    end
  end

  describe "assign_attributes" do
    let(:trainee) { create(:trainee, :with_hesa_trainee_detail, :completed, sex: :prefer_not_to_say) }
    let(:trainee_attributes) { described_class.from_trainee(trainee, {}) }

    subject(:attributes) {
      trainee_attributes
    }

    it "correctly sets the sex attribute as an integer" do
      expect(attributes.sex).to eq(Trainee.sexes[trainee.sex])

      expect {
        attributes.assign_attributes(sex: 3)
      }.to change {
        attributes.sex
      }.from(4).to(3)
    end

    context "hesa trainee detail attributes" do
      context "changing a non hesa trainee detail attributes" do
        it "does not change the hesa trainee detail attributes" do
          expect(attributes.sex).to eq(Trainee.sexes[:prefer_not_to_say])

          expect {
            attributes.assign_attributes(sex: 3)
          }.not_to change {
            attributes.hesa_trainee_detail_attributes
          }
        end
      end

      context "changing a single hesa trainee detail attribute" do
        let(:trainee) { create(:trainee, :with_hesa_student, :completed, sex: :prefer_not_to_say, hesa_trainee_detail: hesa_trainee_detail) }

        let(:hesa_trainee_detail) {
          build(:hesa_trainee_detail, course_age_range: "13909")
        }

        let(:hesa_trainee_detail_attributes) {
          hesa_trainee_detail.attributes.select { |k, _v|
            Api::V20270::HesaTraineeDetailAttributes::ATTRIBUTES.include?(k.to_sym)
          }.merge("fund_code" => nil)
        }

        let(:updated_hesa_trainee_detail_attributes) {
          hesa_trainee_detail_attributes.merge("course_age_range" => "13919")
        }

        it "does not change the other hesa trainee detail attributes" do
          expect(attributes.hesa_trainee_detail_attributes.attributes).to match(hesa_trainee_detail_attributes)

          expect {
            attributes.assign_attributes(course_age_range: "13919")
          }.to change {
            attributes.hesa_trainee_detail_attributes.attributes
          }.from(hesa_trainee_detail_attributes).to(updated_hesa_trainee_detail_attributes)
        end
      end
    end
  end

  describe "#hesa_trainee_detail_attributes" do
    subject(:attributes) { described_class.new(fund_code: Hesa::CodeSets::FundCodes::ELIGIBLE) }

    it "is the v2027.0 version" do
      expect(attributes.hesa_trainee_detail_attributes).to be_an_instance_of(Api::V20270::HesaTraineeDetailAttributes)
    end
  end
end
