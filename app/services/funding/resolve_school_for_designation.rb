# frozen_string_literal: true

module Funding
  # Resolves a URN to a School for a funding-school designation and applies the
  # rules: valid 6-digit URN, not an administrative code, the school must exist
  # in Register, must be open, and must not already be designated for the year.
  # Shared by the single-add form and the CSV bulk import so both behave the same.
  # The bulk import passes `schools` (by URN) and `designated_school_ids` it has
  # already loaded, so a large file doesn't look up each row on its own. It also
  # passes `allow_closed`, as a school closed in Register can go on a list from
  # a CSV, with a comment.
  class ResolveSchoolForDesignation
    URN_REGEX = /\A[0-9]{6}\z/

    # `missing` is true when the URN is valid but no school has it, so the CSV
    # upload can add the school to Register from the file.
    Result = Struct.new(:school, :error, :missing, keyword_init: true) do
      def ok? = error.nil?
    end

    def self.call(urn:, academic_cycle:, ignore_duplicate: false, schools: nil, designated_school_ids: nil, allow_closed: false)
      urn = urn.to_s.strip

      return Result.new(error: "Enter a valid 6-digit URN") unless urn.match?(URN_REGEX)
      if School::NOT_APPLICABLE_SCHOOL_URNS.include?(urn)
        return Result.new(error: "URN #{urn} is an administrative code and cannot be added")
      end

      school = schools ? schools[urn] : School.find_by(urn:)
      if school.nil?
        return Result.new(error: "No school with URN #{urn} was found. Schools must already exist in Register.", missing: true)
      end
      if school.close_date.present? && !allow_closed
        return Result.new(school: school, error: "#{school.name} (URN #{urn}) is closed and cannot be added.")
      end

      if !ignore_duplicate && academic_cycle && already_designated?(school, academic_cycle, designated_school_ids)
        return Result.new(school: school, error: "#{school.name} is already on the list for #{academic_cycle.label}.")
      end

      Result.new(school:)
    end

    def self.already_designated?(school, academic_cycle, designated_school_ids)
      return designated_school_ids.include?(school.id) if designated_school_ids

      FundingSchoolDesignation.exists?(school:, academic_cycle:)
    end
    private_class_method :already_designated?
  end
end
