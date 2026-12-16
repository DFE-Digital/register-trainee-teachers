# frozen_string_literal: true

require "rails_helper"

feature "placement requirements text" do
  background { given_i_am_authenticated }

  scenario "an EYTDA trainee sees the EYTDA placement requirements and guidance" do
    given_a_trainee_exists(:early_years_teacher_degree_apprenticeship)

    visit "/trainees/#{trainee.slug}/placements/details/edit"
    then_i_see_the_eytda_requirements_and_guidance

    visit "/trainees/#{trainee.slug}/placements/confirm"
    then_i_see_the_eytda_requirements_and_guidance
  end

  scenario "other routes keep the schools text and the ITT guidance" do
    given_a_trainee_exists(:provider_led_postgrad)

    visit "/trainees/#{trainee.slug}/placements/details/edit"
    expect(page).to have_text("You need to add the details of at least 2 schools.")
    expect(page).not_to have_text("placement requirements before they can be awarded")
    expect(page).to have_link("Read DfE guidance about school placements")
    expect(page).not_to have_link(href: "https://www.gov.uk/government/publications/early-years-teacher-degree-apprenticeship-guidance-for-training-providers")
  end

private

  def then_i_see_the_eytda_requirements_and_guidance
    expect(page).to have_text("Trainees must meet the programme’s placement requirements before they can be awarded early years teacher status (EYTS).")
    expect(page).to have_text("These can be added at any time.")
    expect(page).not_to have_text("3 placements")
    expect(page).not_to have_text("They must do:")
    expect(page).not_to have_text("at least 2 schools")
    expect(page).to have_link("Read the EYTDA guidance for training providers (opens in new tab)", href: "https://www.gov.uk/government/publications/early-years-teacher-degree-apprenticeship-guidance-for-training-providers")
    expect(page).not_to have_link("Read DfE guidance about school placements")
  end
end
