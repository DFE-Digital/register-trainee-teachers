# frozen_string_literal: true

require "rails_helper"

feature "confirming an EYTDA course that's longer than usual" do
  background { given_i_am_authenticated }

  scenario "any end date is allowed, and a longer course is confirmed" do
    given_an_eytda_trainee_entering_at_year_two

    when_i_enter_the_course_dates("01/09/2027", "01/09/2030")
    then_i_see_the_year_two_warning_without_an_error

    when_i_continue_without_confirming
    then_i_am_asked_to_confirm_the_longer_course("21 months")

    when_i_confirm_the_longer_course("21 months")
    then_the_confirm_page_shows_the_course_length("36 months", "Confirmed as longer than the usual 21 months for Year 2 entry")
    and_the_declaration_is_saved
  end

  scenario "an end date past the latest year on other routes is allowed once confirmed" do
    given_an_eytda_trainee_entering_at_year_two

    when_i_enter_the_course_dates("01/09/2027", "01/09/2037")
    then_i_see_the_year_two_warning_without_an_error

    when_i_confirm_the_longer_course("21 months")
    then_the_confirm_page_shows_the_course_length("120 months", "Confirmed as longer than the usual 21 months for Year 2 entry")
  end

  scenario "a standard course longer than 33 months is confirmed" do
    given_a_trainee_exists(:early_years_teacher_degree_apprenticeship, level_five_qualification: false,
                                                                       itt_start_date: nil, itt_end_date: nil,
                                                                       progress: Progress.new(level_five_declaration: true))

    when_i_enter_the_course_dates("01/09/2027", "01/09/2030")
    then_i_see_the_standard_warning

    when_i_confirm_the_longer_course("33 months")
    then_the_confirm_page_shows_the_course_length("36 months", "Confirmed as longer than the usual 33 months")
  end

  scenario "the warning isn't shown before the course is longer than usual" do
    given_an_eytda_trainee_entering_at_year_two

    course_details_page.load(id: trainee.slug)
    then_the_course_length_section_is_hidden
  end

  scenario "an end date within the usual length needs no declaration" do
    given_an_eytda_trainee_entering_at_year_two

    when_i_enter_the_course_dates("01/09/2027", "01/06/2029")
    then_i_see_the_confirm_page_without_a_course_length
  end

  scenario "a registered trainee's longer course that isn't confirmed is listed on their record" do
    given_a_trainee_exists(:early_years_teacher_degree_apprenticeship, :trn_received, level_five_qualification: true,
                                                                                      itt_start_date: Date.new(2026, 9, 1), itt_end_date: Date.new(2029, 5, 31))

    record_page.load(id: trainee.slug)
    click_on("Course length")
    expect(page).to have_unchecked_field("I confirm the EYTDA will take longer than 21 months")
  end

private

  def given_an_eytda_trainee_entering_at_year_two
    given_a_trainee_exists(:early_years_teacher_degree_apprenticeship, level_five_qualification: true,
                                                                       itt_start_date: Date.new(2027, 9, 1), itt_end_date: Date.new(2029, 6, 1),
                                                                       progress: Progress.new(level_five_declaration: true))
  end

  def when_i_enter_the_course_dates(start_date, end_date)
    course_details_page.load(id: trainee.slug)
    course_details_page.set_date_fields("itt_start_date", start_date)
    course_details_page.set_date_fields("itt_end_date", end_date)
    click_on("Continue")
  end

  def then_i_see_the_year_two_warning_without_an_error
    expect(page).to have_css(".govuk-warning-text", text: "Check the expected end date")
    expect(page).to have_text("You said the trainee will enter at Year 2, so the EYTDA should normally take 21 months.")
    expect(page).to have_unchecked_field("I confirm the EYTDA will take longer than 21 months")
    expect(page).not_to have_css(".govuk-error-summary")
  end

  def then_i_see_the_standard_warning
    expect(page).to have_css(".govuk-warning-text", text: "Check the expected end date")
    expect(page).to have_text("The standard EYTDA takes 33 months, but the expected end date is later than that.")
    expect(page).to have_unchecked_field("I confirm the EYTDA will take longer than 33 months")
  end

  def when_i_continue_without_confirming
    click_on("Continue")
  end

  def then_i_am_asked_to_confirm_the_longer_course(length)
    expect(page).to have_css(".govuk-error-summary", text: "Confirm the EYTDA will take longer than #{length}")
    expect(page).to have_css(".govuk-warning-text", text: "Check the expected end date")
  end

  def when_i_confirm_the_longer_course(length)
    check("I confirm the EYTDA will take longer than #{length}")
    click_on("Continue")
  end

  def then_the_confirm_page_shows_the_course_length(length, confirmed)
    expect(page).to have_text("Course length")
    expect(page).to have_text(length)
    expect(page).to have_text(confirmed)
  end

  def and_the_declaration_is_saved
    expect(trainee.reload).to have_attributes(itt_end_date: Date.new(2030, 9, 1), extended_course_confirmed: true)
  end

  def then_the_course_length_section_is_hidden
    expect(page).to have_css("[data-module='app-course-length'][hidden]", visible: :hidden)
  end

  def then_i_see_the_confirm_page_without_a_course_length
    expect(page).to have_text("Confirm trainee's course details")
    expect(page).not_to have_text("Course length")
  end
end
