# frozen_string_literal: true

require "rails_helper"

feature "funding prerequisites before completing Funding" do
  background { given_i_am_authenticated }

  let(:cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
  let(:mathematics) { create(:allocation_subject, name: AllocationSubjects::MATHEMATICS) }
  let(:mathematics_degree) { DfEReference::DegreesQuery::SUBJECTS.all.find { |s| s.name == "Mathematics" } }

  scenario "draft and funding confirm show the degree is required before Funding can be completed" do
    given_a_mathematics_trainee_with_funding_answers(:provider_led_postgrad)
    and_the_bursary_depends_on_the_degree

    when_i_visit_the_review_draft_page
    then_i_see_the_error(
      "Add the trainee’s degree, including its subject, and complete the Degree section before completing the Funding section.",
      "/trainees/#{trainee.slug}/degrees/new/type",
    )

    when_i_visit_the_funding_confirm_page
    then_i_see_the_error(
      "Add the trainee’s degree, including its subject, and complete the Degree section before completing the Funding section.",
      "/trainees/#{trainee.slug}/degrees/new/type",
    )

    when_i_try_to_complete_the_funding_section
    then_i_am_still_on_the_funding_confirm_page
    and_funding_is_not_complete
  end

  scenario "completing the Degree section unlocks Funding completion" do
    given_a_mathematics_trainee_with_funding_answers(:provider_led_postgrad)
    and_the_bursary_depends_on_the_degree
    and_the_trainee_has_a_degree
    and_the_degree_section_is_complete

    when_i_visit_the_review_draft_page
    then_i_see_no_prerequisite_error

    when_i_visit_the_funding_confirm_page
    when_i_try_to_complete_the_funding_section
    then_funding_is_complete
  end

  scenario "employing school set to not applicable blocks Funding completion" do
    given_a_mathematics_trainee_with_funding_answers(:pg_teaching_apprenticeship)
    and_the_trainee_has_a_degree
    and_the_degree_section_is_complete
    and_the_grant_depends_on_the_employing_school
    and_the_employing_school_is_not_applicable

    when_i_visit_the_review_draft_page
    then_i_see_the_error(
      "Funding for this route depends on the employing school. Select or enter an employing school before completing the Funding section.",
      "/trainees/#{trainee.slug}/employing-schools/details/edit",
    )
  end

  scenario "funding that doesn't depend on the degree has no prerequisite error" do
    given_a_mathematics_trainee_with_funding_answers(:provider_led_postgrad)
    add_funding(FUNDING_TYPE_ENUMS[:bursary], 20_000)

    when_i_visit_the_review_draft_page
    then_i_see_no_prerequisite_error
  end

private

  def given_a_mathematics_trainee_with_funding_answers(route)
    create(:subject_specialism, allocation_subject: mathematics, name: CourseSubjects::MATHEMATICS)
    given_a_trainee_exists(route, :with_valid_itt_start_date, course_subject_one: CourseSubjects::MATHEMATICS,
                                                              training_initiative: ROUTE_INITIATIVES_ENUMS[:no_initiative],
                                                              applying_for_bursary: false,
                                                              applying_for_grant: false,
                                                              progress: Progress.new(course_details: true, funding: false))
    trainee.update!(course_allocation_subject: mathematics, start_academic_cycle: cycle)
    trainee.degrees.destroy_all
  end

  def and_the_trainee_has_a_degree
    create(:degree, :uk_degree_with_details, trainee: trainee, subject_uuid: mathematics_degree.id, subject: mathematics_degree.name)
  end

  def and_the_degree_section_is_complete
    trainee.progress.degrees = true
    trainee.save!
  end

  def and_the_bursary_depends_on_the_degree
    add_funding(FUNDING_TYPE_ENUMS[:bursary], 20_000, degree_relevance: :relevant)
    add_funding(FUNDING_TYPE_ENUMS[:bursary], 10_000, degree_relevance: :unrelated)
  end

  def and_the_grant_depends_on_the_employing_school
    add_funding(FUNDING_TYPE_ENUMS[:grant], 15_000, school_disadvantage: :disadvantaged)
    add_funding(FUNDING_TYPE_ENUMS[:grant], 5_000, school_disadvantage: :non_disadvantaged)
  end

  def and_the_employing_school_is_not_applicable
    trainee.update!(employing_school_not_applicable: true, employing_school: nil, employing_school_name: nil)
  end

  def add_funding(funding_type, amount, degree_relevance: nil, school_disadvantage: nil)
    funding_method = create(:funding_method, training_route: trainee.training_route, funding_type: funding_type, amount: amount,
                                             academic_cycle: cycle, degree_relevance: degree_relevance, school_disadvantage: school_disadvantage)
    create(:funding_method_subject, funding_method: funding_method, allocation_subject: mathematics)
  end

  def when_i_visit_the_review_draft_page
    review_draft_page.load(id: trainee.slug)
  end

  def when_i_visit_the_funding_confirm_page
    visit(trainee_funding_confirm_path(trainee))
  end

  def when_i_try_to_complete_the_funding_section
    check("I have completed this section")
    click_on("Continue")
  end

  def then_i_see_the_error(message, href)
    expect(page).to have_title(/\A\s*Error: /)
    within(".govuk-error-summary") do
      expect(page).to have_link(message, href:)
    end
  end

  def then_i_see_no_prerequisite_error
    expect(page).not_to have_css(".govuk-error-summary")
  end

  def then_i_am_still_on_the_funding_confirm_page
    expect(page).to have_current_path(trainee_funding_confirm_path(trainee))
  end

  def and_funding_is_not_complete
    expect(trainee.reload.progress.funding).to be(false)
  end

  def then_funding_is_complete
    expect(trainee.reload.progress.funding).to be(true)
  end
end
