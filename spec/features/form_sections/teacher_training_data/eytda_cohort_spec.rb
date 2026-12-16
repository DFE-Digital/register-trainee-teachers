# frozen_string_literal: true

require "rails_helper"

feature "choosing the cohort an EYTDA trainee is joining" do
  background { given_i_am_authenticated }

  around { |example| Timecop.travel(Date.new(2026, 12, 16)) { example.run } }

  let(:question) { "Which cohort is the trainee joining?" }

  scenario "a trainee entering at Year 2 can join either of two cohorts" do
    given_an_eytda_trainee(level_five: true)

    when_i_enter_the_course_dates("01/09/2027", "31/05/2029")
    then_i_am_asked_for_the_cohort("Cohort 1", "Cohort 2")
    expect(page).not_to have_css(".govuk-error-summary")
    expect(page).to have_text("Academic year 2026 to 2027 (already started)")

    click_on("Continue")
    expect(page).to have_css(".govuk-error-summary a[href='#course-details-form-cohort-number-field-error']", text: "Select the cohort the trainee is joining.")

    choose("Cohort 1")
    click_on("Continue")
    then_the_confirm_page_shows("Cohort 1", "Academic year 2026 to 2027")
    expect(trainee.reload.cohort_number).to eq(1)

    click_on("Change cohort")
    expect(page).to have_checked_field("Cohort 1")
  end

  scenario "the only cohort is selected" do
    given_an_eytda_trainee(level_five: false)

    when_i_enter_the_course_dates("01/09/2027", "31/05/2030")
    then_the_confirm_page_shows("Cohort 2", "Academic year 2027 to 2028")

    click_on("Change cohort")
    expect(page).to have_checked_field("Cohort 2")
    expect(page).not_to have_field("Cohort 1")
  end

  scenario "a longer course is confirmed as well" do
    given_an_eytda_trainee(level_five: true)

    when_i_enter_the_course_dates("01/09/2027", "31/05/2030")
    expect(page).to have_unchecked_field("I confirm the EYTDA will take longer than 21 months")
    then_i_am_asked_for_the_cohort("Cohort 1", "Cohort 2")

    check("I confirm the EYTDA will take longer than 21 months")
    choose("Cohort 2")
    click_on("Continue")
    then_the_confirm_page_shows("Cohort 2", "Academic year 2027 to 2028")
    expect(page).to have_text("Confirmed as longer than the usual 21 months for Year 2 entry")
  end

  scenario "the Level 5 answer changes and the cohort is no longer offered" do
    given_an_eytda_trainee(level_five: true, itt_start_date: Date.new(2027, 9, 1), itt_end_date: Date.new(2029, 5, 31), cohort_number: 1)

    visit "/trainees/#{trainee.slug}/level-five-declaration/edit"
    choose("No")
    click_on("Continue")

    visit "/trainees/#{trainee.slug}/course-details/confirm"
    expect(page).to have_text("Cohort is missing")
    check("I have completed this section")
    click_on("Continue")
    expect(page).to have_text("Cohort is missing")

    course_details_page.load(id: trainee.slug)
    expect(page).to have_css(".govuk-warning-text", text: "The Level 5 declaration has changed. Select the cohort the trainee is joining.")
    expect(page).to have_unchecked_field("Cohort 2")

    choose("Cohort 2")
    click_on("Continue")
    then_the_confirm_page_shows("Cohort 2", "Academic year 2027 to 2028")
  end

  scenario "a trainee who started before Cohort 1 can carry on without a cohort" do
    given_an_eytda_trainee(level_five: false)

    when_i_enter_the_course_dates("01/09/2025", "31/05/2028")
    then_the_cohort_is_not_provided
    expect(page).to have_css(".govuk-inset-text", text: "You have not provided cohort information. You can still complete this section and provide it later.")

    click_on("Choose a cohort")
    expect(page).to have_css("[data-cohort-before-first]", text: /when Cohort 1 starts\.\s+You can continue without choosing a cohort\./)
    expect(page).to have_unchecked_field("Cohort 1")
    expect(page).to have_css("[data-module='app-eytda-cohort'] input[type=radio]", count: 1)
    click_on("Continue")
    then_the_cohort_is_not_provided

    check("I have completed this section")
    click_on("Continue")
    expect(trainee.reload.progress.course_details).to be(true)
  end

  scenario "a registered trainee's record is incomplete until the cohort is answered" do
    given_a_registered_eytda_trainee

    record_page.load(id: trainee.slug)
    expect(page).to have_css(".govuk-tag", text: "Incomplete")
    expect(page).to have_text("You need to enter:")
    expect(page).to have_text("Cohort is missing")

    click_on("Cohort", exact: true)
    expect(page).to have_unchecked_field("Cohort 1")
    click_on("Continue")
    expect(page).to have_css(".govuk-error-summary", text: "Select the cohort the trainee is joining.")

    choose("Cohort 1")
    click_on("Continue")
    then_the_confirm_page_shows("Cohort 1", "Academic year 2026 to 2027")
    expect(trainee.reload.cohort_number).to be_nil

    expect { click_on("Update record") }
      .not_to(change { trainee.reload.slice(:applying_for_grant, :funding_eligibility, :training_initiative, :itt_start_date, :itt_end_date) })
    expect(trainee.reload.cohort_number).to eq(1)
    record_page.load(id: trainee.slug)
    expect(page).not_to have_text("Cohort is missing")
    expect(page).not_to have_link("Cohort", exact: true)
  end

  scenario "a registered trainee who started before Cohort 1 isn't missing a cohort" do
    given_a_registered_eytda_trainee(itt_start_date: Date.new(2026, 7, 31), itt_end_date: Date.new(2029, 3, 31))

    record_page.load(id: trainee.slug)
    then_the_cohort_is_not_provided
    expect(page).not_to have_link("Cohort", exact: true)
  end

  scenario "a start date that's too far ahead gets the date error, not the cohort question" do
    given_an_eytda_trainee(level_five: false)

    when_i_enter_the_course_dates("01/09/2030", "31/05/2033")
    expect(page).to have_css(".govuk-error-summary li", count: 1, text: "Enter a course start date closer to today")
    expect(page).not_to have_text(question)

    when_i_enter_the_course_dates("01/09/2027", "31/05/2030")
    then_the_confirm_page_shows("Cohort 2", "Academic year 2027 to 2028")
  end

  scenario "another route isn't asked" do
    given_a_trainee_exists(:early_years_undergrad, :incomplete_draft)

    course_details_page.load(id: trainee.slug)
    expect(page).not_to have_text(question)
    expect(page).not_to have_css("[data-module='app-eytda-cohort']", visible: :all)
  end

private

  def given_a_registered_eytda_trainee(itt_start_date: Date.new(2026, 9, 1), itt_end_date: Date.new(2029, 5, 31))
    given_an_eytda_trainee(level_five: false, state: :trn_received, itt_start_date: itt_start_date, itt_end_date: itt_end_date)
  end

  def then_the_cohort_is_not_provided
    expect(page).to have_css(".govuk-summary-list__row.cohort", text: "Cohort information not provided")
    expect(page).to have_link("Change cohort")
  end

  def given_an_eytda_trainee(level_five:, **)
    given_a_trainee_exists(:early_years_teacher_degree_apprenticeship, level_five_qualification: level_five,
                                                                       progress: Progress.new(level_five_declaration: true),
                                                                       itt_start_date: nil, itt_end_date: nil, cohort_number: nil, **)
  end

  def when_i_enter_the_course_dates(start_date, end_date)
    course_details_page.load(id: trainee.slug)
    course_details_page.set_date_fields("itt_start_date", start_date)
    course_details_page.set_date_fields("itt_end_date", end_date)
    click_on("Continue")
  end

  def then_i_am_asked_for_the_cohort(*names)
    expect(page).to have_text(question)
    names.each { |name| expect(page).to have_unchecked_field(name) }
    expect(page).to have_css("[data-cohort]", count: names.size)
  end

  def then_the_confirm_page_shows(cohort, year)
    expect(page).to have_text("Confirm trainee's course details")
    expect(page).to have_css(".govuk-summary-list__row", text: /Cohort\s+#{cohort}\s*#{year}/)
  end
end
