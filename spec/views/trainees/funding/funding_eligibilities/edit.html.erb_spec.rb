# frozen_string_literal: true

require "rails_helper"

describe "trainees/funding/funding_eligibilities/edit", feature_funding_eligibility_step: true do
  let!(:academic_cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
  let(:trainee) { create(:trainee, :provider_led_postgrad) }
  let(:year) { trainee.start_academic_cycle.label }
  let(:offer_exception_subject) { false }
  let(:no_funding) { false }
  let(:grant_amount) { nil }
  let(:funding_manager) do
    instance_double(
      FundingManager,
      eligibility_content_key: content_key,
      offer_exception_subject?: offer_exception_subject,
      no_funding?: no_funding,
      allocation_subject_name: "Drama",
      funding_guidance_url: "https://www.gov.uk/funding-guidance",
      grant_amount: grant_amount,
    )
  end

  before do
    view.default_form_builder = GOVUKDesignSystemFormBuilder::FormBuilder
    allow(DynamicBackLink::View).to receive(:new).and_return(instance_double(DynamicBackLink::View, render_in: ""))
    assign(:trainee, trainee)
    assign(:funding_manager, funding_manager)
    assign(:funding_eligibility_form, Funding::EligibilityForm.new(trainee))
    render
  end

  context "when the trainee is on a bursary or scholarship route" do
    let(:content_key) { :bursary_scholarship }

    context "with a subject outside the fund code exception" do
      it "shows the student finance criteria without the offer exception" do
        expect(rendered).to have_text("Trainees are only eligible for a bursary or scholarship if they qualify for student finance criteria.")
        expect(rendered).not_to have_text("unless they received an offer")
      end
    end

    context "with a subject in the fund code exception" do
      let(:offer_exception_subject) { true }

      it "shows the student finance criteria with the offer exception" do
        expect(rendered).to have_text("unless they received an offer for a languages or physics course before 5pm on 7 May 2026")
      end
    end
  end

  context "when the trainee is on a grant route" do
    let(:content_key) { :grant }

    it "asks the grant question for the academic year" do
      expect(rendered).to have_text("Is the trainee eligible for grant funding?")
      expect(rendered).to have_text("This applies to trainees on salaried and apprenticeship routes (#{year} academic year).")
      expect(rendered).not_to have_text("student finance criteria")
    end
  end

  context "when the trainee is on the early years postgrad route" do
    let(:content_key) { :training_bursary }

    it "asks the training bursary question" do
      expect(rendered).to have_text("Is the trainee eligible for a training bursary?")
      expect(rendered).to have_link("Early years initial teacher training: #{year} funding guidance (opens in new tab)")
    end

    context "with a grant for the academic year" do
      let(:grant_amount) { 7_000 }

      it "asks whether the provider should be awarded a grant" do
        expect(rendered).to have_text("Should the provider be awarded a grant?")
      end
    end

    context "without a grant for the academic year" do
      it "does not ask whether the provider should be awarded a grant" do
        expect(rendered).not_to have_text("Should the provider be awarded a grant?")
      end
    end
  end

  context "when the trainee is on an early years route with no funding" do
    let(:trainee) { create(:trainee, :early_years_undergrad) }
    let(:content_key) { :no_funding_early_years }
    let(:no_funding) { true }

    it "shows the early years no-funding information with a way to continue" do
      expect(rendered).to have_text("There is no training bursary or training grant available on the Early years undergraduate route for the academic year #{year}.")
      expect(rendered).to have_link("itt.funding@education.gov.uk", href: "mailto:itt.funding@education.gov.uk")
      expect(rendered).to have_link("Continue", href: "/trainees/#{trainee.slug}/funding/training-initiative/edit")
      expect(rendered).not_to have_field(type: "radio")
    end
  end

  context "when the trainee is on the early years salaried route" do
    let(:content_key) { :training_grant }

    it "asks the training grant question" do
      expect(rendered).to have_text("Is the trainee eligible for a training grant?")
      expect(rendered).to have_text("Early years ITT (EYITT) providers will receive training grant funding to cover course fees.")
    end
  end
end
