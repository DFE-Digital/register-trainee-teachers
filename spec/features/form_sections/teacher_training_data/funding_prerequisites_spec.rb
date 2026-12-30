# frozen_string_literal: true

require "rails_helper"

feature "funding prerequisites lock" do
  background { given_i_am_authenticated }

  let(:cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
  let(:mathematics) { create(:allocation_subject, name: AllocationSubjects::MATHEMATICS) }
  let(:mathematics_degree) { DfEReference::DegreesQuery::SUBJECTS.all.find { |s| s.name == "Mathematics" } }

  scenario "funding is locked until the degree is completed" do
    given_a_mathematics_trainee_with_course_details(:provider_led_postgrad)
    and_the_bursary_depends_on_the_degree

    when_i_visit_the_review_draft_page
    then_funding_is_locked("Complete the degree before adding funding")
    and_there_is_no_error_summary
  end

  scenario "going straight to a funding page sends me back to the draft with an error summary" do
    given_a_mathematics_trainee_with_course_details(:provider_led_postgrad)
    and_the_bursary_depends_on_the_degree

    when_i_visit_the_funding_confirm_page
    then_i_am_back_on_the_draft_with_the_error(
      "Funding for this route requires the previous degree to be completed first",
      "/trainees/#{trainee.slug}/degrees/new/type",
    )
    and_there_is_only_one_error_summary

    when_i_visit_the_training_initiative_page
    then_i_am_back_on_the_draft_with_the_error(
      "Funding for this route requires the previous degree to be completed first",
      "/trainees/#{trainee.slug}/degrees/new/type",
    )

    when_i_visit_the_review_draft_page
    then_funding_is_locked("Complete the degree before adding funding")
    and_there_is_no_error_summary
  end

  scenario "completing the degree unlocks funding" do
    given_a_mathematics_trainee_with_course_details(:provider_led_postgrad)
    and_the_bursary_depends_on_the_degree
    and_the_trainee_has_a_degree
    and_the_degree_section_is_complete

    when_i_visit_the_review_draft_page
    then_funding_is_unlocked

    when_i_visit_the_funding_confirm_page
    then_i_am_on_the_funding_confirm_page
  end

  scenario "a degree that isn't marked complete keeps funding locked" do
    given_a_mathematics_trainee_with_course_details(:provider_led_postgrad)
    and_the_bursary_depends_on_the_degree
    and_the_trainee_has_a_degree

    when_i_visit_the_review_draft_page
    then_funding_is_locked("Complete the degree before adding funding")
  end

  scenario "funding stays locked on the teaching apprenticeship route until an employing school is entered" do
    given_a_mathematics_trainee_with_course_details(:pg_teaching_apprenticeship)
    and_the_grant_depends_on_the_employing_school

    when_i_visit_the_review_draft_page
    then_funding_is_locked("Complete the employing school before adding funding")

    when_i_visit_the_funding_confirm_page
    then_i_am_back_on_the_draft_with_the_error(
      "Funding for this route requires the employing school to be completed first",
      "/trainees/#{trainee.slug}/employing-schools/details/edit",
    )
  end

  scenario "an employing school set to not applicable keeps funding locked" do
    given_a_mathematics_trainee_with_course_details(:pg_teaching_apprenticeship)
    and_the_trainee_has_a_degree
    and_the_degree_section_is_complete
    and_the_grant_depends_on_the_employing_school
    and_the_employing_school_is_not_applicable

    when_i_visit_the_review_draft_page
    then_funding_is_locked("Complete the employing school before adding funding")

    when_i_visit_the_funding_confirm_page
    then_i_am_back_on_the_draft_with_the_error(
      "Funding for this route requires the employing school to be completed first",
      "/trainees/#{trainee.slug}/employing-schools/details/edit",
    )
  end

  scenario "funding that doesn't depend on the degree is never locked" do
    given_a_mathematics_trainee_with_course_details(:provider_led_postgrad)
    add_funding(FUNDING_TYPE_ENUMS[:bursary], 20_000)

    when_i_visit_the_review_draft_page
    then_funding_is_unlocked

    when_i_visit_the_funding_confirm_page
    then_i_am_on_the_funding_confirm_page
  end

  scenario "early years funding is never locked" do
    given_a_mathematics_trainee_with_course_details(:early_years_postgrad)
    and_the_bursary_depends_on_the_degree

    when_i_visit_the_review_draft_page
    then_funding_is_unlocked
  end

private

  def given_a_mathematics_trainee_with_course_details(route)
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

  def when_i_visit_the_training_initiative_page
    visit(edit_trainee_funding_training_initiative_path(trainee))
  end

  def then_funding_is_locked(hint)
    within(".app-task-list__item.funding") do
      expect(page).to have_text("Cannot start yet")
      expect(page).to have_text(hint)
      expect(page).not_to have_link("Funding")
    end
  end

  def then_funding_is_unlocked
    within(".app-task-list__item.funding") do
      expect(page).not_to have_text("Cannot start yet")
      expect(page).to have_link("Funding")
    end
  end

  def then_i_am_back_on_the_draft_with_the_error(message, href)
    expect(page).to have_current_path(trainee_review_drafts_path(trainee))
    expect(page).to have_title(/\A\s*Error: /)
    within(".govuk-error-summary") do
      expect(page).to have_link(message, href:)
    end
  end

  def and_there_is_only_one_error_summary
    expect(page).to have_css(".govuk-error-summary", count: 1)
  end

  def and_there_is_no_error_summary
    expect(page).not_to have_css(".govuk-error-summary")
  end

  def then_i_am_on_the_funding_confirm_page
    expect(page).to have_current_path(trainee_funding_confirm_path(trainee))
  end
end
