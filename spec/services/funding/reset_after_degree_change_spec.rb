# frozen_string_literal: true

require "rails_helper"

module Funding
  describe ResetAfterDegreeChange do
    let(:cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
    let(:mathematics) { create(:allocation_subject, name: AllocationSubjects::MATHEMATICS) }
    let(:trainee) do
      create(:trainee, :provider_led_postgrad, start_academic_cycle: cycle, course_allocation_subject: mathematics,
                                               applying_for_bursary: true,
                                               training_initiative: ROUTE_INITIATIVES_ENUMS[:no_initiative],
                                               progress: Progress.new(course_details: true, funding: true))
    end

    subject(:reset) { described_class.call(trainee:) }

    before do
      %i[relevant unrelated].each do |relevance|
        funding_method = create(:funding_method, training_route: trainee.training_route, funding_type: FUNDING_TYPE_ENUMS[:bursary],
                                                 academic_cycle: cycle, degree_relevance: relevance)
        create(:funding_method_subject, funding_method: funding_method, allocation_subject: mathematics)
      end
    end

    it "clears the funding answers and says why" do
      expect(reset).to be(true)

      trainee.reload
      expect(trainee.applying_for_bursary).to be_nil
      expect(trainee.training_initiative).to be_nil
      expect(trainee.progress.funding).to be(false)
      expect(trainee.progress.funding_removed_reason).to eq("degree")
    end

    it "sets the funding section to not started" do
      reset

      status = ProgressService.call(validator: Funding::FormValidator.new(trainee.reload), progress_value: trainee.progress.funding).status
      expect(status).to eq(Progress::STATUSES[:incomplete])
    end

    it "does nothing when funding hasn't been started" do
      trainee.update!(applying_for_bursary: nil, training_initiative: nil, progress: Progress.new(course_details: true, funding: false))

      expect(reset).to be(false)
      expect(trainee.reload.progress.funding_removed_reason).to be_nil
    end

    it "does nothing when the funding doesn't depend on the degree" do
      FundingMethod.update_all(degree_relevance: nil)

      expect(reset).to be(false)
      expect(trainee.reload.applying_for_bursary).to be(true)
    end

    it "does nothing for a submitted trainee" do
      trainee.update!(state: :submitted_for_trn)

      expect(reset).to be(false)
      expect(trainee.reload.applying_for_bursary).to be(true)
    end

    it "doesn't touch the caller's trainee" do
      trainee.first_names = "Unsaved"
      reset

      expect(trainee.first_names).to eq("Unsaved")
      expect(Trainee.find(trainee.id).first_names).not_to eq("Unsaved")
    end
  end
end
