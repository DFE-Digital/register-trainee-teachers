# frozen_string_literal: true

require "rails_helper"

feature "edit funding eligibility" do
  background { given_i_am_authenticated }

  context "when the funding eligibility step is enabled", feature_funding_eligibility_step: true do
    context "with a draft trainee" do
      scenario "edit with valid parameters" do
        given_a_trainee_exists(
          :provider_led_postgrad,
          :with_valid_itt_start_date,
          progress: Progress.new(course_details: true),
        )
        when_i_visit_the_review_draft_page
        and_i_click_the_funding_section
        then_i_see_the_funding_eligibility_page
        and_i_see_the_heading
        and_i_see_the_description
        and_i_see_the_question
        and_i_see_the_funding_guidance_link

        when_i_submit_the_form
        then_i_see_error_messages

        when_i_select_eligible
        and_i_submit_the_form
        then_i_am_on_the_training_initiative_page
        and_the_trainee_has_the_correct_funding_eligibility("eligible")

        when_i_click_back
        then_i_see_the_funding_eligibility_page
        and_eligible_is_selected

        when_i_click_back
        then_i_see_the_review_draft_page

        when_i_click_the_funding_section
        then_i_see_the_funding_eligibility_page
        and_eligible_is_selected
      end

      scenario "the question on a grant route" do
        given_a_trainee_exists(
          :school_direct_salaried,
          :with_valid_itt_start_date,
          progress: Progress.new(course_details: true),
        )
        when_i_visit_the_funding_eligibility_page
        then_i_see_the_grant_question
      end

      scenario "the page shows the trainee's route, subject and academic year" do
        given_a_trainee_on_a_subject_with_funding_exists
        when_i_visit_the_funding_eligibility_page
        then_i_see_the_trainees_route_subject_and_academic_year
      end

      scenario "a route with no funding" do
        given_a_trainee_exists(
          :assessment_only,
          :with_valid_itt_start_date,
          progress: Progress.new(course_details: true),
        )
        when_i_visit_the_funding_eligibility_page
        then_i_see_there_is_no_funding_for_the_route
        and_i_am_not_asked_the_question

        when_i_click_continue
        then_i_am_on_the_training_initiative_page
      end

      scenario "a subject with no funding" do
        given_a_trainee_on_a_subject_with_no_funding_exists
        when_i_visit_the_funding_eligibility_page
        then_i_see_there_is_no_funding_for_the_subject
        and_i_am_not_asked_the_question
      end

      scenario "a subject in an academic year without funding yet" do
        given_a_trainee_on_a_subject_in_an_academic_year_without_funding_exists
        when_i_visit_the_funding_eligibility_page
        then_i_see_the_funding_eligibility_page
        and_i_see_the_question
      end

      scenario "changing eligibility to not eligible removes the funding method from the confirm page" do
        given_a_draft_trainee_applying_for_scholarship_exists

        when_i_visit_the_funding_eligibility_page
        and_i_select_not_eligible
        and_i_submit_the_form
        then_i_am_on_the_training_initiative_page

        when_i_visit_the_funding_confirm_page
        then_the_funding_method_row_is_not_displayed
        and_the_hesa_trainee_detail_funding_method_is_none
      end
    end

    context "with an early years postgrad trainee" do
      background { given_there_is_grant_funding_available_for_early_years_postgrad }

      scenario "the grant question is asked on the eligibility page" do
        given_an_early_years_postgrad_trainee_exists
        when_i_visit_the_funding_eligibility_page
        then_i_see_the_grant_question_for_the_provider

        when_i_select_eligible_for_the_training_bursary
        and_i_submit_the_form
        then_i_see_the_grant_question_error

        when_i_select_eligible_for_the_training_bursary
        and_i_award_the_provider_the_grant
        and_i_submit_the_form
        then_i_am_on_the_training_initiative_page
        and_the_trainee_is_applying_for_the_grant

        when_i_visit_the_bursary_page
        then_i_am_not_asked_about_the_grant
      end

      scenario "a registered trainee changes the grant answer" do
        given_a_registered_early_years_postgrad_trainee_without_a_grant_exists
        when_i_visit_the_funding_eligibility_page
        then_i_see_the_grant_question_for_the_provider

        when_i_award_the_provider_the_grant
        and_i_submit_the_form
        then_i_am_on_the_training_initiative_page

        when_i_visit_the_funding_confirm_page
        then_i_am_redirected_to_the_funding_confirmation_page
        and_the_funding_method_shows_the_grant_applied_for

        when_i_save_the_funding_section
        then_i_am_on_the_trainee_record_page
        and_the_trainee_is_applying_for_the_grant
      end

      scenario "a registered trainee missing the grant answer" do
        given_a_registered_early_years_postgrad_trainee_missing_the_grant_answer_exists
        when_i_visit_the_funding_confirm_page
        then_i_am_redirected_to_the_funding_confirmation_page
        and_the_funding_method_is_missing

        when_i_enter_the_missing_funding_method
        then_i_see_the_funding_eligibility_page

        when_i_award_the_provider_the_grant
        and_i_submit_the_form
        then_i_am_on_the_training_initiative_page

        when_i_submit_the_form
        then_i_am_redirected_to_the_funding_confirmation_page
        and_the_funding_method_shows_the_grant_applied_for
        and_the_funding_method_shows_the_tier_one_bursary

        when_i_save_the_funding_section
        then_i_am_on_the_trainee_record_page
        and_the_trainee_is_applying_for_the_grant_and_the_tier_one_bursary
      end

      scenario "a registered trainee changes from not eligible to eligible" do
        given_a_registered_not_eligible_early_years_postgrad_trainee_exists
        when_i_change_the_funding_eligibility_from_the_trainee_record
        then_i_see_the_funding_eligibility_page

        when_i_select_eligible_for_the_training_bursary
        and_i_award_the_provider_the_grant
        and_i_submit_the_form
        then_i_am_on_the_training_initiative_page

        when_i_submit_the_form
        then_i_am_redirected_to_the_funding_confirmation_page
        and_the_funding_method_is_missing

        when_i_enter_the_missing_funding_method
        then_i_am_on_the_bursary_page

        when_i_choose_the_tier_one_bursary
        and_i_submit_the_form
        then_i_am_redirected_to_the_funding_confirmation_page
        and_the_funding_method_shows_the_grant_applied_for
        and_the_funding_method_shows_the_tier_one_bursary

        when_i_save_the_funding_section
        then_i_am_on_the_trainee_record_page
        and_the_trainee_is_applying_for_the_grant_and_the_tier_one_bursary
      end
    end

    context "with an early years postgrad trainee in an academic year without a grant" do
      scenario "the grant question is not asked" do
        given_an_early_years_postgrad_trainee_exists
        when_i_visit_the_funding_eligibility_page
        then_i_see_the_funding_eligibility_page
        and_i_am_not_asked_whether_the_provider_should_be_awarded_a_grant

        when_i_select_eligible_for_the_training_bursary
        and_i_submit_the_form
        then_i_am_on_the_training_initiative_page
      end
    end

    context "with a non-draft trainee" do
      scenario "changing eligibility shows the new value on the confirm page" do
        given_a_trainee_exists(
          :submitted_for_trn,
          :provider_led_postgrad,
          :with_valid_itt_start_date,
          funding_eligibility: :eligible,
        )

        when_i_visit_the_funding_eligibility_page
        and_i_select_not_eligible
        and_i_submit_the_form
        then_i_am_on_the_training_initiative_page

        when_i_visit_the_funding_confirm_page
        then_i_see_the_new_funding_eligibility_on_the_confirm_page
      end

      scenario "changing eligibility to not eligible redirects to confirm and removes the funding method" do
        given_a_non_draft_trainee_applying_for_scholarship_exists

        when_i_visit_the_funding_eligibility_page
        and_i_select_not_eligible
        and_i_submit_the_form
        then_i_am_on_the_training_initiative_page

        when_i_update_the_training_initiative
        and_i_submit_the_form
        then_i_am_redirected_to_the_funding_confirmation_page

        when_i_save_the_funding_section
        then_i_am_on_the_trainee_record_page
        and_the_hesa_trainee_detail_funding_method_is_none

        when_i_visit_the_funding_confirm_page
        then_the_funding_method_row_shows_not_applicable
      end
    end
  end

  context "when the funding eligibility step is disabled", feature_funding_eligibility_step: false do
    scenario "the funding section starts at the training initiative" do
      given_a_trainee_exists(
        :provider_led_postgrad,
        :with_valid_itt_start_date,
        progress: Progress.new(course_details: true),
      )
      when_i_visit_the_review_draft_page
      and_i_click_the_funding_section
      then_i_am_on_the_training_initiative_page

      when_i_visit_the_funding_eligibility_page
      then_i_see_the_not_found_page
    end
  end

private

  def when_i_visit_the_review_draft_page
    review_draft_page.load(id: trainee.slug)
  end

  def and_i_click_the_funding_section
    review_draft_page.funding_section.link.click
  end

  def then_i_see_the_funding_eligibility_page
    expect(funding_eligibility_page).to be_displayed(id: trainee.slug)
  end

  def and_i_see_the_heading
    expect(page).to have_css("h1", text: "Funding eligibility")
  end

  def and_i_see_the_description
    expect(page).to have_text("Bursaries and scholarships are available to trainees on tuition-fee-based teacher training courses in England that lead to the award of qualified teacher status (QTS).")
    expect(page).to have_link("qualify for student finance criteria", href: "https://www.gov.uk/student-finance/who-qualifies")
  end

  def and_i_see_the_question
    expect(page).to have_text("Has the trainee been approved for UK Student Finance?")
    expect(page).to have_text("This determines whether the trainee can be considered for a bursary or scholarship.")
  end

  def and_i_see_the_funding_guidance_link
    expect(page).to have_link("Funding: initial teacher training (ITT), academic year #{trainee.start_academic_cycle.label} (opens in new tab)")
  end

  def then_i_see_there_is_no_funding_for_the_route
    expect(funding_eligibility_page).to be_displayed(id: trainee.slug)
    expect(page).to have_text(
      "There is no bursary, scholarship or grant funding available on the Assessment only route for the academic year #{trainee.start_academic_cycle.label}.",
    )
  end

  def then_i_see_there_is_no_funding_for_the_subject
    expect(funding_eligibility_page).to be_displayed(id: trainee.slug)
    expect(page).to have_text(
      "There is no bursary, scholarship or grant funding available for #{trainee.course_allocation_subject.name} on the Primary and secondary (postgraduate) route for the academic year #{trainee.start_academic_cycle.label}.",
    )
  end

  def and_i_am_not_asked_the_question
    expect(page).not_to have_field(type: "radio")
  end

  def when_i_click_continue
    click_on("Continue")
  end

  def given_an_early_years_postgrad_trainee_exists
    given_a_trainee_exists(:early_years_postgrad, :with_valid_itt_start_date, :with_hesa_trainee_detail, progress: Progress.new(course_details: true))
    trainee.set_early_years_course_details
    trainee.save!
  end

  def given_a_registered_early_years_postgrad_trainee_without_a_grant_exists
    given_a_trainee_exists(
      :early_years_postgrad,
      :submitted_for_trn,
      :with_valid_itt_start_date,
      :with_hesa_trainee_detail,
      funding_eligibility: :eligible,
      applying_for_grant: false,
      applying_for_bursary: true,
      bursary_tier: :tier_one,
      training_initiative: ROUTE_INITIATIVES_ENUMS[:no_initiative],
    )
    trainee.set_early_years_course_details
    trainee.save!
  end

  def given_a_registered_early_years_postgrad_trainee_missing_the_grant_answer_exists
    given_a_trainee_exists(
      :early_years_postgrad,
      :submitted_for_trn,
      :with_valid_itt_start_date,
      :with_hesa_trainee_detail,
      funding_eligibility: :eligible,
      applying_for_grant: nil,
      applying_for_bursary: true,
      bursary_tier: :tier_one,
      training_initiative: ROUTE_INITIATIVES_ENUMS[:no_initiative],
    )
    trainee.set_early_years_course_details
    trainee.save!
  end

  def given_a_registered_not_eligible_early_years_postgrad_trainee_exists
    given_a_trainee_exists(
      :early_years_postgrad,
      :submitted_for_trn,
      :with_valid_itt_start_date,
      :with_hesa_trainee_detail,
      funding_eligibility: :not_eligible,
      applying_for_grant: nil,
      applying_for_bursary: nil,
      bursary_tier: nil,
      training_initiative: ROUTE_INITIATIVES_ENUMS[:no_initiative],
    )
    trainee.set_early_years_course_details
    trainee.save!
  end

  def when_i_change_the_funding_eligibility_from_the_trainee_record
    record_page.load(id: trainee.slug)
    click_link(href: "/trainees/#{trainee.slug}/funding/funding-eligibility/edit")
  end

  def when_i_enter_the_missing_funding_method
    within(".funding-method") { click_link }
  end

  def then_i_am_on_the_bursary_page
    expect(bursary_page).to be_displayed(id: trainee.slug)
  end

  def when_i_choose_the_tier_one_bursary
    choose("Yes - Tier 1 (£5,000)")
  end

  def and_the_funding_method_is_missing
    within(".funding-method") { expect(page).to have_text("Funding method is missing") }
  end

  def and_the_funding_method_shows_the_grant_applied_for
    within(".funding-method") { expect(page).to have_text("Grant applied for") }
  end

  def and_the_funding_method_shows_the_tier_one_bursary
    within(".funding-method") { expect(page).to have_text("Applied for Tier 1") }
  end

  def and_the_trainee_is_applying_for_the_grant_and_the_tier_one_bursary
    trainee.reload
    expect(trainee.applying_for_grant).to be(true)
    expect(trainee.bursary_tier).to eq("tier_one")
  end

  def then_i_see_the_grant_question_for_the_provider
    expect(funding_eligibility_page).to be_displayed(id: trainee.slug)
    expect(page).to have_text("Is the trainee eligible for a training bursary?")
    expect(page).to have_text("Should the provider be awarded a grant?")
  end

  def and_i_am_not_asked_whether_the_provider_should_be_awarded_a_grant
    expect(page).not_to have_text("Should the provider be awarded a grant?")
  end

  def then_i_see_the_grant_question_error
    expect(page).to have_text("Select if the provider should be awarded a grant")
  end

  def when_i_select_eligible_for_the_training_bursary
    within_fieldset("Is the trainee eligible for a training bursary?") { choose("Yes") }
  end

  def and_i_award_the_provider_the_grant
    within_fieldset("Should the provider be awarded a grant?") { choose("Yes") }
  end

  def and_the_trainee_is_applying_for_the_grant
    expect(trainee.reload.applying_for_grant).to be(true)
  end

  def when_i_visit_the_bursary_page
    bursary_page.load(id: trainee.slug)
  end

  def then_i_am_not_asked_about_the_grant
    expect(bursary_page).to be_displayed(id: trainee.slug)
    expect(page).not_to have_text("Should the provider be awarded a grant?")
  end

  def given_a_trainee_on_a_subject_with_funding_exists
    allocation_subject = create(:allocation_subject, name: "Chemistry")
    specialism = create(:subject_specialism, allocation_subject:)
    given_a_trainee_exists(
      :provider_led_postgrad,
      :with_valid_itt_start_date,
      course_subject_one: specialism.name,
      course_allocation_subject: allocation_subject,
      progress: Progress.new(course_details: true),
    )
    funding_method = create(:funding_method, training_route: :provider_led_postgrad, academic_cycle: trainee.start_academic_cycle)
    create(:funding_method_subject, funding_method:, allocation_subject:)
  end

  def then_i_see_the_trainees_route_subject_and_academic_year
    expect(funding_eligibility_page).to be_displayed(id: trainee.slug)
    within(".govuk-inset-text") do
      expect(page).to have_text("Route: Primary and secondary (postgraduate)")
      expect(page).to have_text("Subject: Chemistry")
      expect(page).to have_text("Academic year: #{trainee.start_academic_cycle.label}")
    end
  end

  def given_a_trainee_on_a_subject_with_no_funding_exists
    given_a_trainee_on_a_subject_in_an_academic_year_without_funding_exists
    funding_method = create(:funding_method, training_route: :provider_led_postgrad, academic_cycle: trainee.start_academic_cycle)
    create(:funding_method_subject, funding_method: funding_method, allocation_subject: create(:allocation_subject))
  end

  def given_a_trainee_on_a_subject_in_an_academic_year_without_funding_exists
    allocation_subject = create(:allocation_subject)
    specialism = create(:subject_specialism, allocation_subject:)
    given_a_trainee_exists(
      :provider_led_postgrad,
      :with_valid_itt_start_date,
      course_subject_one: specialism.name,
      course_allocation_subject: allocation_subject,
      progress: Progress.new(course_details: true),
    )
  end

  def then_i_see_the_grant_question
    expect(funding_eligibility_page).to be_displayed(id: trainee.slug)
    expect(page).to have_text("Is the trainee eligible for grant funding?")
    expect(page).to have_text("We give grants to ITT providers to contribute to the trainee’s salary and training costs.")
  end

  def when_i_submit_the_form
    funding_eligibility_page.submit_button.click
  end

  def then_i_see_error_messages
    expect(page).to have_text("Select the funding eligibility for this trainee")
  end

  def when_i_select_eligible
    choose("Yes")
  end

  def then_i_am_on_the_training_initiative_page
    expect(training_initiative_page).to be_displayed(id: trainee.slug)
  end

  def and_the_trainee_has_the_correct_funding_eligibility(eligibility)
    trainee.reload
    expect(trainee.funding_eligibility).to eq(eligibility)
  end

  def when_i_click_back
    click_link("Back")
  end

  def then_i_see_the_review_draft_page
    expect(review_draft_page).to be_displayed(id: trainee.slug)
  end

  def and_eligible_is_selected
    expect(funding_eligibility_page.eligible).to be_checked
  end

  def when_i_visit_the_funding_eligibility_page
    funding_eligibility_page.load(id: trainee.slug)
  end

  def and_i_select_not_eligible
    choose("No")
  end

  def when_i_visit_the_funding_confirm_page
    confirm_funding_page.load(id: trainee.slug)
  end

  def then_i_see_the_new_funding_eligibility_on_the_confirm_page
    within(".funding-eligibility") do
      expect(page).to have_text("No")
      expect(page).not_to have_text("Yes")
    end
  end

  def given_a_draft_trainee_applying_for_scholarship_exists
    given_a_trainee_exists(
      :provider_led_postgrad,
      :with_provider_led_bursary,
      :with_valid_itt_start_date,
      :with_hesa_trainee_detail,
      funding_eligibility: :eligible,
      applying_for_bursary: false,
      applying_for_scholarship: true,
    )
  end

  def given_a_non_draft_trainee_applying_for_scholarship_exists
    given_a_trainee_exists(
      :submitted_for_trn,
      :provider_led_postgrad,
      :with_provider_led_bursary,
      :with_valid_itt_start_date,
      :with_hesa_trainee_detail,
      funding_eligibility: :eligible,
      applying_for_bursary: false,
      applying_for_scholarship: true,
    )
  end

  def then_the_funding_method_row_is_not_displayed
    expect(confirm_funding_page).to be_displayed(id: trainee.slug)
    expect(page).not_to have_css(".funding-method")
  end

  def then_the_funding_method_row_shows_not_applicable
    expect(confirm_funding_page).to be_displayed(id: trainee.slug)
    within(".funding-method") do
      expect(page).to have_text("Not applicable")
    end
  end

  def when_i_update_the_training_initiative
    edit_funding_page.training_initiative_radios.choose(
      "funding-training-initiatives-form-training-initiative-now-teach-field",
    )
  end

  def then_i_am_redirected_to_the_funding_confirmation_page
    expect(confirm_funding_page).to be_displayed(id: trainee.slug)
  end

  def when_i_save_the_funding_section
    confirm_funding_page.continue.click
  end

  def then_i_am_on_the_trainee_record_page
    expect(record_page).to be_displayed(id: trainee.slug)
  end

  def and_the_hesa_trainee_detail_funding_method_is_none
    expect(trainee.reload.hesa_trainee_detail.funding_method).to eq(Hesa::CodeSets::BursaryLevels::NONE)
  end

  alias_method :when_i_click_the_funding_section, :and_i_click_the_funding_section
  alias_method :when_i_award_the_provider_the_grant, :and_i_award_the_provider_the_grant
  alias_method :and_i_submit_the_form, :when_i_submit_the_form
end
