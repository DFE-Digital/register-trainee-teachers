# frozen_string_literal: true

require "rails_helper"

describe DegreeForm do
  let(:cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
  let(:mathematics) { create(:allocation_subject, name: AllocationSubjects::MATHEMATICS) }
  let(:mathematics_degree) { DfEReference::DegreesQuery::SUBJECTS.all.find { |s| s.name == "Mathematics" } }
  let(:astronomy_degree) { DfEReference::DegreesQuery::SUBJECTS.all.find { |s| s.name == "Astronomy" } }
  let(:form_store) { class_double(FormStore, get: nil, set: nil) }
  let(:trainee) do
    create(:trainee, :provider_led_postgrad, start_academic_cycle: cycle, course_allocation_subject: mathematics,
                                             applying_for_bursary: true,
                                             training_initiative: ROUTE_INITIATIVES_ENUMS[:no_initiative],
                                             progress: Progress.new(course_details: true, funding: true))
  end
  let(:degrees_form) { DegreesForm.new(trainee, form_store) }
  let(:existing_degree) do
    create(:degree, :uk_degree_with_details, trainee: trainee, subject_uuid: astronomy_degree.id, subject: astronomy_degree.name)
  end

  before do
    create(:relevant_degree_subject, academic_cycle: cycle, allocation_subject: mathematics, hecos_code: mathematics_degree.hecos_code)
    %i[relevant unrelated].each do |relevance|
      funding_method = create(:funding_method, training_route: trainee.training_route, funding_type: FUNDING_TYPE_ENUMS[:bursary],
                                               academic_cycle: cycle, degree_relevance: relevance, amount: 10_000)
      create(:funding_method_subject, funding_method: funding_method, allocation_subject: mathematics)
    end
    existing_degree
  end

  def form_for(degree, subject_ref)
    DegreeForm.new(
      degrees_form: degrees_form,
      degree: degree,
      autocomplete_params: {},
    ).tap do |form|
      form.subject = subject_ref.name
      form.subject_raw = subject_ref.name
    end
  end

  it "clears funding when the degree relevance answer changes" do
    form = form_for(existing_degree, mathematics_degree)

    expect(form.save!).to be(true)

    trainee.reload
    expect(trainee.progress.funding).to be(false)
    expect(trainee.progress.funding_removed_reason).to eq("degree")
    expect(trainee.applying_for_bursary).to be_nil
    expect(trainee.training_initiative).to be_nil
  end

  it "does nothing when the relevance answer is unchanged" do
    form = form_for(existing_degree, astronomy_degree)
    form.institution = existing_degree.institution
    form.institution_raw = existing_degree.institution

    expect(form.save!).to be(true)

    trainee.reload
    expect(trainee.progress.funding).to be(true)
    expect(trainee.progress.funding_removed_reason).to be_nil
    expect(trainee.applying_for_bursary).to be(true)
  end

  context "when funding does not depend on the degree" do
    before { FundingMethod.update_all(degree_relevance: nil) }

    it "does nothing even if the relevance answer changes" do
      form = form_for(existing_degree, mathematics_degree)

      expect(form.save!).to be(true)

      trainee.reload
      expect(trainee.progress.funding).to be(true)
      expect(trainee.progress.funding_removed_reason).to be_nil
      expect(trainee.applying_for_bursary).to be(true)
    end
  end
end
