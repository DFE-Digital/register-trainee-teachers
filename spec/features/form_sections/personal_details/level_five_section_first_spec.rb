# frozen_string_literal: true

require "rails_helper"

feature "completing the level 5 declaration before course details" do
  background { given_i_am_authenticated }

  scenario "course details can't be started until the level 5 declaration section is complete" do
    given_an_eytda_trainee_without_course_dates

    when_i_visit_the_review_draft_page
    then_course_details_cannot_be_started_yet

    when_i_answer_the_level_five_declaration("Yes")
    and_i_visit_the_review_draft_page
    then_course_details_cannot_be_started_yet

    when_i_complete_the_level_five_declaration_section
    and_i_visit_the_review_draft_page
    and_i_click_course_details
    then_i_see_the_course_details_page

    and_the_dates_are_not_filled_in

    when_i_enter_the_start_date_only
    then_i_am_asked_for_the_end_date

    when_i_enter_both_dates
    then_the_dates_are_saved
  end

  scenario "opening a course details page directly goes back to the draft record" do
    given_an_eytda_trainee_without_course_dates

    visit "/trainees/#{trainee.slug}/course-details/edit"
    then_i_see_the_review_draft_page_with_the_level_five_error
  end

  scenario "other routes open course details as before" do
    given_a_trainee_exists(:provider_led_postgrad)

    when_i_visit_the_review_draft_page
    and_i_click_course_details
    expect(page).not_to have_css(".govuk-error-summary")
  end

private

  def given_an_eytda_trainee_without_course_dates
    given_a_trainee_exists(:early_years_teacher_degree_apprenticeship, level_five_qualification: nil, itt_start_date: nil, itt_end_date: nil,
                                                                       progress: Progress.new)
  end

  def when_i_visit_the_review_draft_page
    review_draft_page.load(id: trainee.slug)
  end
  alias_method :and_i_visit_the_review_draft_page, :when_i_visit_the_review_draft_page

  def and_i_click_course_details
    within(".app-task-list__item.course-details") { click_on("Course details") }
  end

  def when_i_answer_the_level_five_declaration(answer)
    visit "/trainees/#{trainee.slug}/level-five-declaration/edit"
    choose(answer)
    click_on("Continue")
  end

  def when_i_complete_the_level_five_declaration_section
    visit "/trainees/#{trainee.slug}/level-five-declaration/confirm"
    check("I have completed this section")
    click_on("Continue")
  end

  def then_course_details_cannot_be_started_yet
    within(".app-task-list__item.course-details") do
      expect(page).to have_css(".govuk-tag", text: "Cannot start yet")
      expect(page).to have_css(".govuk-hint", text: "Complete the Level 5 declaration first")
      expect(page).not_to have_link("Course details")
    end
    within(".app-task-list__item.funding") do
      expect(page).to have_css(".govuk-tag", text: "Cannot start yet")
    end
  end

  def then_i_see_the_review_draft_page_with_the_level_five_error
    expect(page).to have_current_path("/trainees/#{trainee.slug}/review-draft")
    within(".govuk-error-summary") do
      expect(page).to have_link("Complete the Level 5 declaration before you add course details",
                                href: "/trainees/#{trainee.slug}/level-five-declaration/edit")
    end
    within(".app-task-list__item.level-five-declaration-details") do
      expect(page).to have_text("Complete this section before adding course details")
    end
  end

  def then_i_see_the_course_details_page
    expect(page).to have_current_path("/trainees/#{trainee.slug}/course-details/edit")
    expect(page).not_to have_css(".govuk-error-summary")
    expect(page).to have_text("The start date of their EYTDA course.")
    expect(page).to have_text("The end date of their EYTDA course.")
    expect(page).not_to have_text("Register filled this in")
  end

  def when_i_enter_the_start_date_only
    course_details_page.set_date_fields("itt_start_date", "01/09/2026")
    click_on("Continue")
  end

  def and_the_dates_are_not_filled_in
    %w[itt_start_date itt_end_date].product(%w[3i 2i 1i]).each do |field, part|
      expect(page.find("#course_details_form_#{field}_#{part}").value).to be_blank
    end
  end

  def then_i_am_asked_for_the_end_date
    expect(page).to have_css(".govuk-error-summary", text: "Enter an expected end date")
    expect(trainee.reload.itt_end_date).to be_nil
  end

  def when_i_enter_both_dates
    # The start date is still there from before.
    within(:fieldset, "Expected end date") do
      fill_in "Day", with: "1"
      fill_in "Month", with: "6"
      fill_in "Year", with: "2028"
    end
    click_on("Continue")
  end

  def then_the_dates_are_saved
    expect(trainee.reload).to have_attributes(itt_start_date: Date.new(2026, 9, 1), itt_end_date: Date.new(2028, 6, 1), study_mode: "full_time")
  end
end
