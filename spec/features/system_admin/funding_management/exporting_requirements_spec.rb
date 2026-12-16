# frozen_string_literal: true

require "rails_helper"
require "csv"

feature "Funding management — export funding requirements as a CSV", feature_funding_management: true do
  let(:user) { create(:user, :system_admin) }
  # rails_helper seeds previous/current/next cycles for feature specs.
  let(:next_cycle) { AcademicCycle.next }
  let(:chemistry) { create(:allocation_subject, name: "Chemistry") }
  let(:physics) { create(:allocation_subject, name: "Physics") }

  before do
    given_i_am_authenticated(user:)
    # More entries than fit on one page of the list.
    stub_const("SystemAdmin::FundingMethodsController::ENTRIES_PER_PAGE", 2)
    create_list(:funding_method, 2, academic_cycle: next_cycle, training_route: TRAINING_ROUTE_ENUMS[:provider_led_postgrad],
                                    funding_type: :bursary, funding_method: "D", amount: 20_000, education_phase: :secondary,
                                    student_finance_required: true, eligible_qualifications: %w[masters phd])
      .each { |method| method.allocation_subjects << chemistry }
    create(:funding_method, academic_cycle: next_cycle, training_route: TRAINING_ROUTE_ENUMS[:school_direct_salaried],
                            funding_type: :grant, amount: 26_000, degree_relevance: :relevant,
                            education_phase: :secondary, policy_clarifications: { "student_finance" => "Self-funders?" })
      .tap { |method| method.allocation_subjects << physics }
  end

  scenario "downloads every draft entry, not only the current page" do
    visit "/system-admin/funding-management/requirements?academic_year=#{next_cycle.start_year}&page=2"
    click_on "Download draft funding requirements (CSV)"

    expect(page.response_headers["Content-Type"]).to include("text/csv")
    expect(page.response_headers["Content-Disposition"]).to include("draft-funding-requirements-#{next_cycle.label.parameterize}")

    rows = CSV.parse(page.body, headers: true)
    expect(rows.headers).to eq(Funding::RequirementsExport::HEADERS)
    expect(rows.size).to eq(3)

    grant = rows.find { |row| row["Subject"] == "Physics" }
    expect(grant["Academic year"]).to eq(next_cycle.label)
    expect(grant["Status"]).to eq("Draft")
    expect(grant["Funding type"]).to eq("Grant")
    expect(grant["Training route"]).to eq("School direct salaried")
    expect(grant["Degree relevance"]).to eq("Relevant")
    expect(grant["Amount"]).to eq("26000")
    expect(grant["Available"]).to eq("Yes")
    expect(grant["Award type"]).to eq("QTS")
    expect(grant["Education phase"]).to eq("Secondary")
    expect(grant["Financial Incentive criteria"]).to eq("Degree relevancy")
    expect(grant["Student finance eligibility"]).to eq("Policy clarification required")
    expect(grant["Eligible qualifications"]).to eq("Not asked")
    expect(grant["Policy clarification required"]).to eq("Yes")
    expect(grant["Education phase: what needs clarifying"]).to be_nil
    expect(grant["Student finance eligibility: what needs clarifying"]).to eq("Self-funders?")
    expect(grant["Added on"]).to eq(Time.zone.today.iso8601)
    expect(grant["Last updated"]).to eq(Time.zone.today.iso8601)
    expect(grant["Source"]).to eq("This year")

    bursary = rows.find { |row| row["Subject"] == "Chemistry" }
    expect(bursary["Funding method"]).to eq("Postgraduate bursary")
    expect(bursary["Financial Incentive criteria"]).to eq("None of these")
    expect(bursary["Student finance eligibility"]).to eq("Applies: trainees must qualify for student finance")
    expect(bursary["Eligible qualifications"]).to eq("Master’s degree; PhD")
    expect(bursary["Policy clarification required"]).to eq("No")
  end

  scenario "says when a question was not asked or not recorded, instead of leaving it blank" do
    create(:funding_method, academic_cycle: next_cycle, training_route: TRAINING_ROUTE_ENUMS[:school_direct_salaried],
                            funding_type: :grant, funding_method: "E", amount: 9_000)
      .tap { |method| method.allocation_subjects << create(:allocation_subject, name: "Biology") }

    visit "/system-admin/funding-management/requirements?academic_year=#{next_cycle.start_year}"
    click_on "Download draft funding requirements (CSV)"

    biology = CSV.parse(page.body, headers: true).find { |row| row["Subject"] == "Biology" }
    expect(biology["Education phase"]).to eq("Not recorded")
    expect(biology["Student finance eligibility"]).to eq("Not asked")
    expect(biology["Eligible qualifications"]).to eq("Not asked")
  end

  scenario "keeps the filters chosen on the page" do
    visit "/system-admin/funding-management/requirements?academic_year=#{next_cycle.start_year}&funding_type=grant"
    click_on "Download draft funding requirements (CSV)"

    rows = CSV.parse(page.body, headers: true)
    expect(rows.map { |row| row["Subject"] }).to eq(%w[Physics])
  end
end
