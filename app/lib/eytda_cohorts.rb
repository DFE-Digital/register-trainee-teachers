# frozen_string_literal: true

# Early years teacher degree apprenticeship (EYTDA) cohorts. A cohort is a name for
# an academic year, 1 August to 31 July: Cohort 1 is 2026 to 2027, Cohort 2 is
# 2027 to 2028, and so on. Cohorts don't have dates of their own. They go as far
# ahead as the start dates and academic years Register has (last_start_date).
class EytdaCohorts
  FIRST_START_YEAR = 2026
  YEAR_START_MONTH = 8

  class << self
    # The cohorts a trainee can join: the one for the academic year their course
    # starts in and, if they enter at Year 2 (the Level 5 declaration), the one
    # before. A course that starts before Cohort 1 can only join Cohort 1. None
    # after the last start date.
    def offered(start_date:, year_two_entry:)
      return [] unless start_date.is_a?(Date) && start_date <= last_start_date
      return [1] if before_first?(start_date)

      number = number_for(start_date)
      [(number - 1 if year_two_entry), number].compact.select(&:positive?)
    end

    # Before 1 August 2026, when Cohort 1 starts.
    def before_first?(date)
      number_for(date) < 1
    end

    # The last course start date a cohort is offered for: the end of next year, as
    # Register doesn't accept later start dates, or the end of its last academic
    # year if that's sooner. A cohort follows when an academic year is added.
    def last_start_date
      [Time.zone.today.next_year.end_of_year, AcademicCycle.maximum(:end_date)].compact.min
    end

    # The cohort for the academic year a date is in. 0 or less is before Cohort 1.
    def number_for(date)
      start_year = date.month >= YEAR_START_MONTH ? date.year : date.year - 1
      start_year - FIRST_START_YEAR + 1
    end

    # "2026 to 2027"
    def academic_year(number)
      "#{start_year(number)} to #{start_year(number) + 1}"
    end

    def started?(number)
      Date.new(start_year(number), YEAR_START_MONTH, 1) <= Time.zone.today
    end

  private

    def start_year(number)
      FIRST_START_YEAR + number - 1
    end
  end
end
