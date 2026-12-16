# frozen_string_literal: true

require "rails_helper"

feature "Funding management — policy clarification required", feature_funding_management: true, feature_funding_management_edit: true do
  let(:user) { create(:user, :system_admin) }
  let(:academic_cycle) { AcademicCycle.next }
  let(:short_year) { format("%02d/%02d", academic_cycle.start_year % 100, (academic_cycle.start_year + 1) % 100) }
  let(:phase_note) { "Does this bursary also cover middle schools?" }
  let(:finance_note) { "Do self-funders need to qualify for student finance?" }

  before do
    given_i_am_authenticated(user:)
    create(:allocation_subject, name: "Chemistry")
  end

  scenario "funding is added with open questions, which block sign off until they are answered" do
    when_i_add_a_bursary_for_two_routes_with_open_questions

    then_check_your_answers_shows_the_open_questions
    click_on "Add funding"

    records = academic_cycle.funding_methods.order(:reference_number).to_a
    expect(records.size).to eq(2)
    expect(records).to all(have_attributes(
                             education_phase: nil, student_finance_required: nil,
                             policy_clarifications: { "education_phase" => phase_note, "student_finance" => finance_note }
                           ))
    expect(page).to have_css(".govuk-tag", text: "Needs clarification", count: 2)

    visit "/system-admin/funding-management/drafts"
    expect(page).to have_link("2 entries need policy clarification")
    click_on "2 entries need policy clarification"

    expect(page).to have_css(".govuk-notification-banner", text: "You cannot sign off #{short_year} funding requirements yet")
    expect(page).to have_css(".govuk-notification-banner li", text: "#{records.first.reference} – education phase and student finance eligibility")
    expect(page).not_to have_link("Sign off", exact: true)

    visit "/system-admin/funding-management/drafts/#{academic_cycle.start_year}/sign-off/approve"
    expect(page).to have_current_path("/system-admin/funding-management/drafts/#{academic_cycle.start_year}/sign-off")

    within(".govuk-notification-banner", text: "You cannot sign off") { click_on records.first.reference }
    expect(page).to have_css(".govuk-notification-banner", text: "This record needs policy clarification")
    click_on "Answer student finance eligibility"

    expect(page).to have_css("h1", text: "Answer a policy clarification")
    expect(page).to have_css(".govuk-inset-text", text: finance_note)
    expect(page).to have_text("This answer also applies to #{records.last.reference}, which were added with the same question.")
    expect(page).not_to have_field("Policy clarification required")
    click_on "Save answer"
    expect(page).to have_css(".govuk-error-summary", text: "Select whether student finance eligibility applies")

    choose "Yes, student finance eligibility applies"
    click_on "Save answer"
    expect(page).to have_css(".govuk-notification-banner--success", text: "Policy clarification answered for #{records.first.reference} and #{records.last.reference}")
    expect(page).to have_text("Student finance eligibilityApplies: trainees must qualify for student finance")
    expect(records.map(&:reload)).to all(have_attributes(student_finance_required: true, policy_clarifications: { "education_phase" => phase_note }))

    click_on "Answer education phase"
    choose "Secondary"
    click_on "Save answer"
    expect(page).not_to have_css(".govuk-notification-banner", text: "This record needs policy clarification")
    expect(page).to have_text("Education phaseSecondary")
    expect(records.map(&:reload)).to all(have_attributes(education_phase: "secondary", policy_clarifications: {}))

    visit "/system-admin/funding-management/drafts"
    expect(page).to have_css("h1", text: "Draft funding requirements")
    expect(page).not_to have_link(/need policy clarification/)
    click_on "Sign off"
    expect(page).to have_link("Sign off", exact: true)
  end

  scenario "choosing policy clarification needs a note of what to clarify" do
    and_i_start_a_bursary
    choose "Policy clarification required"
    click_on "Continue"
    expect(page).to have_css(".govuk-error-summary", text: "Enter what needs clarifying")

    choose "Secondary"
    click_on "Continue"
    check "Chemistry"
    click_on "Continue"
    fill_in "How much is this funding?", with: "5000"
    click_on "Continue"

    choose "Policy clarification required"
    click_on "Continue"
    expect(page).to have_css(".govuk-error-summary", text: "Enter what needs clarifying")
  end

  scenario "answering a question from Check your answers drops what needed clarifying" do
    when_i_add_a_bursary_for_two_routes_with_open_questions

    click_on "Change education phase"
    expect(page).to have_field("What needs clarifying?", with: phase_note)
    choose "Primary"
    click_on "Save and continue"

    expect(page).to have_css(".govuk-summary-list__row", text: "Education phasePrimary")
    click_on "Add funding"

    expect(academic_cycle.funding_methods.first).to have_attributes(
      education_phase: "primary", policy_clarifications: { "student_finance" => finance_note },
    )
  end

  scenario "funding answered in full stores the education phase and needs no clarification" do
    and_i_start_a_bursary
    choose "Primary"
    click_on "Continue"
    check "Chemistry"
    click_on "Continue"
    fill_in "How much is this funding?", with: "5000"
    click_on "Continue"
    choose "No, trainees do not need to qualify for student finance"
    click_on "Continue"
    check "Master’s degree"
    click_on "Continue"
    expect(page).not_to have_css(".govuk-warning-text", text: "policy clarification")
    click_on "Add funding"

    expect(academic_cycle.funding_methods.first).to have_attributes(
      education_phase: "primary", student_finance_required: false, policy_clarifications: {},
    )
    expect(page).not_to have_css(".govuk-tag", text: "Needs clarification")
  end

  def and_i_start_a_bursary(routes: ["Provider led postgraduate"])
    visit "/system-admin/funding-management/add?academic_year=#{academic_cycle.start_year}"
    click_on "Continue"
    choose "Bursary"
    click_on "Continue"
    choose "Postgraduate bursary"
    click_on "Continue"
    routes.each { |route| check route }
    click_on "Continue"
    choose "None of these"
    click_on "Continue"
  end

  def when_i_add_a_bursary_for_two_routes_with_open_questions
    and_i_start_a_bursary(routes: ["Provider led postgraduate", "HPITT postgraduate"])
    choose "Policy clarification required"
    fill_in "What needs clarifying?", with: phase_note
    click_on "Continue"
    check "Chemistry"
    click_on "Continue"
    fill_in "How much is this funding?", with: "5000"
    click_on "Continue"
    choose "Policy clarification required"
    fill_in "What needs clarifying?", with: finance_note
    click_on "Continue"
    check "Master’s degree"
    click_on "Continue"
  end

  def then_check_your_answers_shows_the_open_questions
    expect(page).to have_css(".govuk-summary-list__row", text: /Education phase\s*Policy clarification required\s*#{Regexp.escape(phase_note)}/)
    expect(page).to have_css(".govuk-summary-list__row", text: /Student finance eligibility\s*Policy clarification required\s*#{Regexp.escape(finance_note)}/)
    expect(page).to have_css(".govuk-warning-text", text: "2 answers need policy clarification. You can add this funding now, but #{short_year} funding requirements cannot be signed off until they are answered.")
  end
end
