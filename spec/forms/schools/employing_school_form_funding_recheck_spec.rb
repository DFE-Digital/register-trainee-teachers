# frozen_string_literal: true

require "rails_helper"

module Schools
  describe EmployingSchoolForm do
    let(:cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
    let(:mathematics) { create(:allocation_subject, name: AllocationSubjects::MATHEMATICS) }
    let(:existing_school) { create(:school) }
    let(:new_school) { create(:school) }
    let(:form_store) { class_double(FormStore) }
    let(:trainee) do
      create(:trainee, :pg_teaching_apprenticeship, :with_employing_school, employing_school: existing_school,
                                                                            start_academic_cycle: cycle,
                                                                            course_allocation_subject: mathematics,
                                                                            applying_for_grant: true,
                                                                            training_initiative: ROUTE_INITIATIVES_ENUMS[:no_initiative],
                                                                            progress: Progress.new(course_details: true, funding: true))
    end

    before do
      allow(form_store).to receive(:get).and_return(nil)
      allow(form_store).to receive(:set).with(trainee.id, :employing_school, nil)

      %i[disadvantaged non_disadvantaged].each do |designation|
        funding_method = create(:funding_method, training_route: trainee.training_route, funding_type: FUNDING_TYPE_ENUMS[:grant],
                                                 academic_cycle: cycle, school_disadvantage: designation, amount: 10_000)
        create(:funding_method_subject, funding_method: funding_method, allocation_subject: mathematics)
      end
    end

    def save_with(school_id)
      described_class.new(trainee, params: { employing_school_id: school_id }, store: form_store).save!
    end

    it "soft-rechecks funding when an already-entered employing school changes" do
      expect(save_with(new_school.id)).not_to be(false)

      progress = trainee.reload.progress
      expect(progress.funding).to be(false)
      expect(progress.funding_recheck_employing_school).to be(true)
      expect(trainee.applying_for_grant).to be(true)
    end

    it "does nothing on the first employing school entry" do
      trainee.update!(employing_school: nil, employing_school_id: nil)

      expect(save_with(new_school.id)).not_to be(false)

      progress = trainee.reload.progress
      expect(progress.funding).to be(true)
      expect(progress.funding_recheck_employing_school).to be(false)
    end

    context "when funding does not depend on the school" do
      before { FundingMethod.update_all(school_disadvantage: nil) }

      it "does nothing" do
        expect(save_with(new_school.id)).not_to be(false)

        progress = trainee.reload.progress
        expect(progress.funding).to be(true)
        expect(progress.funding_recheck_employing_school).to be(false)
      end
    end
  end
end
