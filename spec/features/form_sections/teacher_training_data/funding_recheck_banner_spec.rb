# frozen_string_literal: true

require "rails_helper"

feature "funding recheck banners on the draft record" do
  background { given_i_am_authenticated }

  let(:cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
  let(:mathematics) { create(:allocation_subject, name: AllocationSubjects::MATHEMATICS) }

  scenario "soft recheck after the employing school changes" do
    given_a_trainee_with_funding_ready_to_recheck
    trainee.progress.funding = false
    trainee.progress.funding_recheck_employing_school = true
    trainee.save!

    when_i_visit_the_review_draft_page
    then_i_see_the_banner("The employing school information you entered has changed. Check the funding details again.")
  end

  scenario "hard reset after the training route changes" do
    given_a_trainee_with_funding_ready_to_recheck
    trainee.progress.funding = false
    trainee.progress.funding_removed_reason = "route"
    trainee.update!(applying_for_bursary: nil, applying_for_grant: nil, applying_for_scholarship: nil, training_initiative: nil)

    when_i_visit_the_review_draft_page
    then_i_see_the_banner("The training route you entered has changed. Add the funding details again.")
  end

  scenario "hard reset after the degree changes" do
    given_a_trainee_with_funding_ready_to_recheck
    trainee.progress.funding = false
    trainee.progress.funding_removed_reason = "degree"
    trainee.update!(applying_for_bursary: nil, applying_for_grant: nil, applying_for_scholarship: nil, training_initiative: nil)

    when_i_visit_the_review_draft_page
    then_i_see_the_banner("The degree information you entered has changed. Add the funding details again.")
  end

private

  def given_a_trainee_with_funding_ready_to_recheck
    create(:subject_specialism, allocation_subject: mathematics, name: CourseSubjects::MATHEMATICS)
    given_a_trainee_exists(:provider_led_postgrad, :with_valid_itt_start_date, course_subject_one: CourseSubjects::MATHEMATICS,
                                                                               progress: Progress.new(course_details: true, funding: true))
    trainee.update!(course_allocation_subject: mathematics, start_academic_cycle: cycle)
  end

  def when_i_visit_the_review_draft_page
    review_draft_page.load(id: trainee.slug)
  end

  def then_i_see_the_banner(text)
    # Avoid within(".govuk-notification-banner") — YearChangeBanner also renders one
    # when USE_NEXT_ACADEMIC_YEAR=true.
    expect(page).to have_css(".govuk-notification-banner__heading", text:)
  end
end
