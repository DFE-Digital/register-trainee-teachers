# frozen_string_literal: true

require "rails_helper"

feature "level 5 declaration" do
  background { given_i_am_authenticated }

  scenario "an EYTDA trainee declares whether they hold a level 5 qualification" do
    given_a_trainee_exists(:early_years_teacher_degree_apprenticeship)

    when_i_visit_the_review_draft_page
    then_i_see_the_task_after_diversity_information

    when_i_click_on("Level 5 declaration")
    then_i_see_the_question

    when_i_click_on("Continue")
    then_i_see_the_error

    when_i_choose_yes_and_continue
    then_i_see_the_confirm_page_with("Yes", duration: "21 months")

    when_i_click_on("Change year 2 entry")
    and_i_choose_no_and_continue
    then_i_see_the_confirm_page_with("No", duration: "33 months")

    when_i_confirm_the_section
    then_the_task_is("Completed")
    and_the_trainee_does_not_hold_a_level_five_qualification
  end

  scenario "other routes don't have the section" do
    given_a_trainee_exists(:provider_led_postgrad)

    when_i_visit_the_review_draft_page
    then_i_do_not_see_the_task
  end

  scenario "check record lists the section until it's complete" do
    given_a_trainee_exists(:early_years_teacher_degree_apprenticeship)

    visit "/trainees/#{trainee.slug}/check-details"
    expect(page).to have_text("Level 5 declaration not started")
  end

private

  def when_i_visit_the_review_draft_page
    review_draft_page.load(id: trainee.slug)
  end

  def then_i_see_the_task_after_diversity_information
    expect(page).to have_css("h2", text: "Personal details and education")
    tasks = page.all(".app-task-list__item").map { |item| item.find(".app-task-list__key").text.strip }
    expect(tasks.index("Level 5 declaration")).to eq(tasks.index("Diversity information") + 1)
    within(".level-five-declaration-details") { expect(page).to have_css(".govuk-tag", text: "Incomplete") }
  end

  def then_i_do_not_see_the_task
    expect(page).not_to have_text("Level 5 declaration")
  end

  def when_i_click_on(text)
    click_on(text)
  end
  alias_method :and_i_click_on, :when_i_click_on

  def then_i_see_the_question
    expect(page).to have_css("h1", text: "Level 5 declaration")
    expect(page).to have_text("The Early Years Teacher Degree Apprenticeship (EYTDA) normally takes 33 months to complete.")
    expect(page).to have_text("can enter the EYTDA at Year 2 and complete it in 21 months instead of 33 months.")
    expect(page).to have_text("This is the only Level 5 qualification that allows Year 2 entry.")
    expect(page).not_to have_text("Level 5 qualifications include foundation degrees")
    expect(page).to have_css("legend", text: "Will the trainee enter the EYTDA at Year 2 and complete it in 21 months?")
    expect(page).not_to have_text("Funded as Year 2 and Year 3")
  end

  def then_i_see_the_error
    expect(page).to have_css(".govuk-error-summary", text: "Select yes if the trainee will enter the EYTDA at Year 2")
  end

  def when_i_choose_yes_and_continue
    choose("Yes")
    click_on("Continue")
  end

  def and_i_choose_no_and_continue
    choose("No")
    click_on("Continue")
  end

  def then_i_see_the_confirm_page_with(answer, duration:)
    expect(page).to have_css("h1", text: "Confirm level 5 declaration")
    within(".app-summary-card") do
      expect(page).to have_text("Year 2 entry")
      expect(page).to have_text(answer)
      expect(page).to have_css(".govuk-summary-list__row", text: /Course duration\s*#{Regexp.escape(duration)}/)
    end
  end

  def when_i_confirm_the_section
    check("I have completed this section")
    click_on("Continue")
  end

  def then_the_task_is(status)
    within(".level-five-declaration-details") { expect(page).to have_css(".govuk-tag", text: status) }
  end

  def and_the_trainee_does_not_hold_a_level_five_qualification
    expect(trainee.reload.level_five_qualification).to be(false)
  end
end
