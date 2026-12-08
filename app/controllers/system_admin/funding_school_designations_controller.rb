# frozen_string_literal: true

module SystemAdmin
  class FundingSchoolDesignationsController < ApplicationController
    helper_method :all_years?

    def index
      @academic_cycles = academic_cycles_for_filter
      @academic_cycle = academic_cycle_from_params unless all_years?

      scope = FundingSchoolDesignation.includes(:school, :academic_cycle).joins(:school)
      scope = scope.where(academic_cycle: @academic_cycle) unless all_years?

      @designations = scope.order("schools.name").page(params[:page] || 1)
    end

  private

    def all_years?
      params[:academic_year].to_s == "all"
    end

    # The current academic cycle, the three before it and the one after, newest first.
    def academic_cycles_for_filter
      current_start = AcademicCycle.current.start_date
      AcademicCycle.where(start_date: current_start.prev_year(3)..current_start.next_year).order(start_date: :desc)
    end

    def academic_cycle_from_params
      year = params[:academic_year].presence&.to_i
      (AcademicCycle.for_year(year) if year) || AcademicCycle.current
    end
  end
end
