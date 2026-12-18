# frozen_string_literal: true

module SystemAdmin
  class RelevantDegreeSubjectsController < ApplicationController
    helper_method :all_years?

    def index
      @academic_cycles = filterable_academic_cycles
      @academic_cycle = academic_cycle_from_params unless all_years?

      scope = RelevantDegreeSubject.includes(:academic_cycle, :allocation_subject)
      scope = scope.where(academic_cycle: @academic_cycle) unless all_years?

      @relevant_degree_subjects = scope.order_by_academic_year_and_subject.page(params[:page] || 1)
    end

  private

    def filterable_academic_cycles
      AcademicCycle
        .since_year(AcademicCycle.current.start_year - 3)
        .where(start_date: ..AcademicCycle.next.start_date)
        .order(start_date: :desc)
    end

    def all_years?
      params[:academic_year].to_s == "all"
    end

    def academic_cycle_from_params
      year = params[:academic_year].presence&.to_i
      (AcademicCycle.for_year(year) if year) || default_academic_cycle
    end

    def default_academic_cycle
      current = AcademicCycle.current
      return current if current && RelevantDegreeSubject.exists?(academic_cycle: current)

      AcademicCycle.next || current
    end
  end
end
