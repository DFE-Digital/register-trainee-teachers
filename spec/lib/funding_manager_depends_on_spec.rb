# frozen_string_literal: true

require "rails_helper"

describe FundingManager do
  let(:cycle) { AcademicCycle.current || create(:academic_cycle, :current) }
  let(:mathematics) { create(:allocation_subject, name: AllocationSubjects::MATHEMATICS) }
  let(:route) { TRAINING_ROUTE_ENUMS[:provider_led_postgrad] }
  let(:trainee) { create(:trainee, training_route: route, course_allocation_subject: mathematics, start_academic_cycle: cycle) }
  let(:funding_manager) { described_class.new(trainee) }

  def add_funding(degree_relevance: nil, school_disadvantage: nil)
    funding_method = create(:funding_method, training_route: route, funding_type: FUNDING_TYPE_ENUMS[:bursary], amount: 10_000,
                                             academic_cycle: cycle, degree_relevance: degree_relevance, school_disadvantage: school_disadvantage)
    create(:funding_method_subject, funding_method: funding_method, allocation_subject: mathematics)
  end

  describe "#funding_depends_on?" do
    it "is true for degree when funding methods are split by degree relevance" do
      add_funding(degree_relevance: :relevant)
      add_funding(degree_relevance: :unrelated)

      expect(funding_manager.funding_depends_on?(:degree)).to be(true)
      expect(funding_manager.funding_depends_on?(:employing_school)).to be(false)
    end

    it "is true for employing school when funding methods are split by school designation" do
      add_funding(school_disadvantage: :disadvantaged)
      add_funding(school_disadvantage: :non_disadvantaged)

      expect(funding_manager.funding_depends_on?(:employing_school)).to be(true)
      expect(funding_manager.funding_depends_on?(:degree)).to be(false)
    end

    it "is false when funding is not split" do
      add_funding

      expect(funding_manager.funding_depends_on?(:degree)).to be(false)
      expect(funding_manager.funding_depends_on?(:employing_school)).to be(false)
    end
  end
end
