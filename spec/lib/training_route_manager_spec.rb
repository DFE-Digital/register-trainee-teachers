# frozen_string_literal: true

require "rails_helper"

describe TrainingRouteManager do
  subject { described_class.new(trainee) }

  describe "#requires_training_partner?" do
    %w[school_direct_tuition_fee school_direct_salaried teacher_degree_apprenticeship].each do |route|
      context "with the :routes_#{route} feature flag enabled", "feature_routes.#{route}": true do
        context "with a school direct trainee" do
          let(:trainee) { build(:trainee, route.to_sym) }

          it "returns true" do
            expect(subject.requires_training_partner?).to be true
          end
        end

        context "with the :routes_#{route} feature flag disabled", "feature_routes.#{route}": false do
          context "with a non school direct trainee" do
            let(:trainee) { build(:trainee) }

            it "returns false" do
              expect(subject.requires_training_partner?).to be false
            end
          end
        end
      end
    end
  end

  describe "#requires_schools?" do
    context "with an early years teacher degree apprenticeship trainee", "feature_routes.early_years_teacher_degree_apprenticeship": true do
      let(:trainee) { build(:trainee, :early_years_teacher_degree_apprenticeship) }

      it "has the section for the employing setting, without a training partner" do
        expect(subject.requires_schools?).to be true
        expect(subject.requires_training_partner?).to be false
      end
    end

    context "with a training partner route", "feature_routes.provider_led_postgrad": true do
      let(:trainee) { build(:trainee, :provider_led_postgrad) }

      it { expect(subject.requires_schools?).to be true }
    end

    context "with the assessment only route" do
      let(:trainee) { build(:trainee, :assessment_only) }

      it { expect(subject.requires_schools?).to be false }
    end
  end

  describe "#requires_employing_school?" do
    %w[school_direct_salaried pg_teaching_apprenticeship early_years_salaried teacher_degree_apprenticeship].each do |route|
      context "with the :routes_#{route} feature flag enabled", "feature_routes.#{route}": true do
        context "with a #{route} trainee" do
          let(:trainee) { build(:trainee, route) }

          it "returns true" do
            expect(subject.requires_employing_school?).to be true
          end
        end
      end

      context "with the :routes_#{route} feature flag disabled", "feature_routes.#{route}": false do
        let(:trainee) { build(:trainee, route) }

        it "returns false" do
          expect(subject.requires_employing_school?).to be false
        end
      end
    end

    %w[early_years_postgrad early_years_assessment_only provider_led_postgrad opt_in_undergrad assessment_only].each do |route|
      context "with the :routes_#{route} feature flag enabled", "feature_routes.#{route}": true do
        context "with a #{route} trainee" do
          let(:trainee) { build(:trainee, route) }

          it "returns false" do
            expect(subject.requires_employing_school?).to be false
          end
        end
      end
    end
  end

  describe "#requires_itt_start_date?" do
    context "with the :routes_pg_teaching_apprenticeship feature flag enabled", "feature_routes.pg_teaching_apprenticeship": true do
      context "with a pg teaching apprenticeship trainee" do
        let(:trainee) { build(:trainee, :pg_teaching_apprenticeship) }

        it "returns true" do
          expect(subject.requires_itt_start_date?).to be true
        end
      end

      context "with a non pg teaching apprenticeship trainee" do
        let(:trainee) { build(:trainee) }

        it "returns false" do
          expect(subject.requires_itt_start_date?).to be false
        end
      end
    end
  end

  describe "#requires_funding?", "feature_routes.iqts": true do
    context "with an iqts trainee" do
      let(:trainee) { build(:trainee, :iqts) }

      it "returns false" do
        expect(subject.requires_funding?).to be false
      end
    end

    context "with a non iqts trainee" do
      let(:trainee) { build(:trainee) }

      it "returns true" do
        expect(subject.requires_funding?).to be true
      end
    end
  end

  describe "#requires_iqts_country?", "feature_routes.iqts": true do
    context "with an iqts trainee" do
      let(:trainee) { build(:trainee, :iqts) }

      it "returns true" do
        expect(subject.requires_iqts_country?).to be true
      end
    end

    context "with a non iqts trainee" do
      let(:trainee) { build(:trainee) }

      it "returns false" do
        expect(subject.requires_iqts_country?).to be false
      end
    end
  end

  describe "#early_years_route?" do
    context "non early years route" do
      let(:trainee) { build(:trainee, :school_direct_salaried) }

      it "returns false" do
        expect(subject.early_years_route?).to be false
      end
    end

    context "early years route" do
      let(:trainee) { build(:trainee, :early_years_undergrad) }

      it "returns true" do
        expect(subject.early_years_route?).to be true
      end
    end
  end

  describe "#undergrad_route?" do
    context "non undergrad route" do
      let(:trainee) { build(:trainee, :school_direct_salaried) }

      it "returns false" do
        expect(subject.undergrad_route?).to be false
      end
    end

    %i[early_years_undergrad provider_led_undergrad opt_in_undergrad teacher_degree_apprenticeship].each do |route|
      context "undergrad route" do
        let(:trainee) { build(:trainee, route) }

        it "returns true" do
          expect(subject.undergrad_route?).to be true
        end
      end
    end
  end

  describe "#requires_study_mode?" do
    (TRAINING_ROUTES.keys - %w[early_years_assessment_only assessment_only early_years_teacher_degree_apprenticeship]).each do |route|
      context "for route #{route}" do
        let(:trainee) { Struct.new(:training_route).new(route.to_s) }

        it "returns true" do
          expect(subject.requires_study_mode?).to be true
        end
      end
    end

    %w[early_years_assessment_only assessment_only early_years_teacher_degree_apprenticeship].each do |route|
      context "for route #{route}" do
        let(:trainee) { create(:trainee, route) }

        it "returns false" do
          expect(subject.requires_study_mode?).to be false
        end
      end
    end
  end

  describe "#minimum_placements" do
    context "for iQTS route" do
      let(:trainee) { Struct.new(:training_route).new(TRAINING_ROUTE_ENUMS[:iqts]) }

      it "returns 1" do
        expect(subject.minimum_placements).to eq(1)
      end
    end

    EARLY_YEARS_TRAINING_ROUTES.each_key do |route|
      context "for #{route} route" do
        let(:trainee) { Struct.new(:training_route).new(route) }

        it "returns 0" do
          expect(subject.minimum_placements).to eq(0)
        end
      end
    end

    # Early years routes need no placements, even when salaried (see above).
    EMPLOYING_SCHOOL_ROUTES.reject { |route| EARLY_YEARS_TRAINING_ROUTES.key?(route.to_s) }.each do |route|
      context "for salaried route #{route}" do
        let(:trainee) { Struct.new(:training_route).new(TRAINING_ROUTE_ENUMS[route]) }

        it "returns 2" do
          expect(subject.minimum_placements).to eq(2)
        end
      end
    end

    context "for other routes" do
      let(:trainee) { Struct.new(:training_route).new(TRAINING_ROUTE_ENUMS[:provider_led_postgrad]) }

      it "returns 2" do
        expect(subject.minimum_placements).to eq(2)
      end
    end
  end

  describe "#requires_placements?" do
    (TRAINING_ROUTES.keys - %w[early_years_assessment_only assessment_only]).each do |route|
      context "for route #{route}" do
        let(:trainee) { Struct.new(:training_route).new(route.to_s) }

        it "returns true" do
          expect(subject.requires_placements?).to be true
        end
      end
    end

    %w[early_years_assessment_only assessment_only].each do |route|
      context "for route #{route}" do
        let(:trainee) { create(:trainee, route) }

        it "returns false" do
          expect(subject.requires_placements?).to be false
        end
      end
    end
  end

  describe "#requires_training_initiative?" do
    TRAINING_ROUTES.each_key do |route|
      context "for route #{route}" do
        let(:trainee) { Struct.new(:training_route).new(route.to_s) }

        it "is false only for the early years teacher degree apprenticeship" do
          expect(subject.requires_training_initiative?).to be(route.to_s != "early_years_teacher_degree_apprenticeship")
        end
      end
    end
  end

  describe "#requires_assessment_only_employing_school?" do
    context "with an assessment only trainee" do
      let(:trainee) { build(:trainee, :assessment_only) }

      it "returns true" do
        expect(subject.requires_assessment_only_employing_school?).to be true
      end
    end

    context "with a salaried trainee" do
      let(:trainee) { build(:trainee, :school_direct_salaried) }

      it "returns false" do
        expect(subject.requires_assessment_only_employing_school?).to be false
      end
    end
  end
end
