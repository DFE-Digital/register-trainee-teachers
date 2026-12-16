# frozen_string_literal: true

require "csv"

module SystemAdmin
  # CSV upload for Relevant degree CAH management: one ITT subject's full list of
  # relevant degrees for one academic year. Each row is a HECoS code. The file
  # can also have the HECoS label and the CAH level 3, 2 and 1 code and label
  # (the HIERARCHY_COLUMNS). Those are checked against the CAH category the
  # HECoS code sits under. CAH codes can be Register's (CAH07-02) or numeric
  # (46060); a numeric code must mean the same category on every row.
  #
  # Nothing is saved here: a valid file gives the HECoS codes, which
  # Funding::RelevantDegreeListChange compares with the subject's list.
  class RelevantDegreeBulkForm
    include ActiveModel::Model

    def self.model_name = ActiveModel::Name.new(self, nil, "RelevantDegreeBulkForm")

    MAX_ROWS = 5_000
    # The HIERARCHY_COLUMNS as file headers are read (see `header_key`).
    FILE_KEYS = ::Funding::CahReference::HIERARCHY_COLUMNS.keys.index_with { |header| header.downcase.tr(" ", "_").to_sym }.freeze
    CAH_LEVELS = [3, 2, 1].freeze

    attr_accessor :academic_year, :allocation_subject_id, :file

    validate :validate_academic_year
    validate :validate_allocation_subject
    validate :validate_file

    def academic_cycle
      return if academic_year.blank?

      AcademicCycle.for_year(academic_year.to_i)
    end

    # The ITT subject chosen, or else the one the file name starts with, as in
    # "Chemistry - relevant degrees.csv".
    def allocation_subject
      return @allocation_subject if defined?(@allocation_subject)

      @allocation_subject = if allocation_subject_id.present?
                              subjects.find { |subject| subject.id.to_s == allocation_subject_id.to_s }
                            else
                              subject_from_file_name
                            end
    end

    def file_name
      file.try(:original_filename).to_s
    end

    # [{ line:, cells: }] for each row with something in it, cells keyed by
    # FILE_KEYS values (and :itt_subject). Line 1 is the header row.
    def rows
      @rows ||= parse_rows
    end

    # [{ line:, cells:, error: }] for the rows that can't be used.
    def row_errors
      check_rows
      @row_errors
    end

    # The HECoS codes in the file, once every row is right.
    def hecos_codes
      rows.map { |row| row[:cells][:hecos_code] }
    end

    # How many labels in the file differ from Register's only in spacing.
    def spacing_differences
      check_rows
      @spacing_differences
    end

  private

    def subjects
      @subjects ||= AllocationSubject.where(deprecated_on: nil).order(:name).to_a
    end

    def subject_from_file_name
      base = File.basename(file_name, ".*").tr("_", " ").downcase.squish
      return if base.blank?

      subjects.select { |subject| base.match?(/\A#{Regexp.escape(subject.name.downcase)}(?![a-z])/) }.max_by { |subject| subject.name.length }
    end

    def check_rows
      return if defined?(@row_errors)

      @spacing_differences = 0
      seen = {}
      numeric = numeric_code_categories
      @row_errors = rows.filter_map do |row|
        hierarchy = ::Funding::CahReference.hierarchy_for(row[:cells][:hecos_code])
        error = row_error(row[:cells], hierarchy, seen, numeric)
        seen[row[:cells][:hecos_code]] ||= row[:line] if hierarchy
        count_spacing_differences(row[:cells], hierarchy) unless error
        row.merge(error:) if error
      end
    end

    def row_error(cells, hierarchy, seen, numeric)
      code = cells[:hecos_code]
      return "Enter a HECoS code" if code.blank?
      return "HECoS code not recognised" if hierarchy.nil?
      return "HECoS code is also on row #{seen[code]}" if seen.key?(code)

      subject_error(cells) || hecos_label_error(cells, hierarchy) ||
        CAH_LEVELS.lazy.filter_map { |level| cah_error(cells, hierarchy, level, numeric) }.first
    end

    def subject_error(cells)
      given = cells[:itt_subject]
      return if given.blank? || allocation_subject.nil? || given.casecmp?(allocation_subject.name)

      "ITT subject is “#{given}”, but this upload is for #{allocation_subject.name}"
    end

    def hecos_label_error(cells, hierarchy)
      given = cells[:hecos_label]
      return if given.blank?
      return if hierarchy.values_at(:hecos_label, :hecos_reference_label).any? { |label| ::Funding::CahReference.same_label?(given, label) }

      "HECoS Label “#{given}” doesn’t match HECoS code #{hierarchy[:hecos_code]}, which is #{hierarchy[:hecos_label]}"
    end

    def cah_error(cells, hierarchy, level, numeric)
      given_code = cells[:"cah#{level}_code"]
      given_label = cells[:"cah#{level}_label"]
      code = hierarchy[:"cah_level_#{level}_code"]
      place = "#{hierarchy[:"cah_level_#{level}_name"]} (#{code})"

      if given_code.present?
        if given_code.match?(/\A\d+\z/)
          usual = numeric[[level, given_code]]
          return "CAH#{level} Code #{given_code} is used for #{category_name(level, usual)} (#{usual}) on other rows, but HECoS code #{hierarchy[:hecos_code]} is in #{place}" if usual && usual != code
        elsif !given_code.casecmp?(code)
          return "CAH#{level} Code #{given_code} doesn’t match HECoS code #{hierarchy[:hecos_code]}, which is in #{place}"
        end
      end
      return if given_label.blank? || ::Funding::CahReference.same_label?(given_label, hierarchy[:"cah_level_#{level}_name"])

      "CAH#{level} Label “#{given_label}” doesn’t match HECoS code #{hierarchy[:hecos_code]}, which is in #{place}"
    end

    # The category each numeric CAH code means on most rows, keyed by
    # [level, code], for example [2, "46060"] => "CAH07-02".
    def numeric_code_categories
      counts = Hash.new { |hash, key| hash[key] = Hash.new(0) }
      rows.each do |row|
        hierarchy = ::Funding::CahReference.hierarchy_for(row[:cells][:hecos_code])
        next if hierarchy.nil?

        CAH_LEVELS.each do |level|
          given = row[:cells][:"cah#{level}_code"]
          counts[[level, given]][hierarchy[:"cah_level_#{level}_code"]] += 1 if given.to_s.match?(/\A\d+\z/)
        end
      end
      counts.transform_values { |categories| categories.max_by { |_code, count| count }.first }
    end

    def category_name(level, code)
      case level
      when 3 then ::Funding::CahReference.level_3_name(code)
      when 2 then ::Funding::CahReference.level_2_name(code)
      else ::Funding::CahReference.level_1_name(code)
      end
    end

    def count_spacing_differences(cells, hierarchy)
      expected = [[cells[:hecos_label], hierarchy[:hecos_reference_label]]] +
        CAH_LEVELS.map { |level| [cells[:"cah#{level}_label"], hierarchy[:"cah_level_#{level}_name"]] }
      @spacing_differences += expected.count { |given, label| given.present? && ::Funding::CahReference.spacing_difference?(given, label) }
    end

    def parse_rows
      return [] unless csv.respond_to?(:headers)

      csv.each_with_index.filter_map do |row, index|
        cells = (FILE_KEYS.values + [:itt_subject]).index_with { |key| row[key.to_s].to_s.strip }
        next if cells.values.all?(&:blank?)

        { line: index + 2, cells: cells }
      end
    end

    # The file as a CSV table, with headers like "HECoS Code" read as hecos_code.
    def csv
      return @csv if defined?(@csv)

      @csv = if file.present?
               content = file.read.to_s.dup.force_encoding("UTF-8").delete_prefix("﻿")
               CSV.parse(content, headers: true, header_converters: ->(header) { header_key(header) })
             end
    rescue CSV::MalformedCSVError, ArgumentError
      @csv = :malformed
    end

    def header_key(header)
      header.to_s.strip.downcase.gsub(/[^a-z0-9]+/, "_").delete_prefix("_").delete_suffix("_")
    end

    def validate_academic_year
      cycle = academic_cycle

      if academic_year.blank?
        errors.add(:academic_year, "Select an academic year")
      elsif cycle.nil?
        errors.add(:academic_year, "Select a valid academic year")
      elsif cycle.funding_locked?
        errors.add(:academic_year, "You cannot change relevant degrees for a year that is live or has ended")
      end
    end

    def validate_allocation_subject
      errors.add(:allocation_subject_id, "Select an ITT subject") if allocation_subject.nil?
    end

    def validate_file
      if file.blank?
        errors.add(:file, "Select a CSV file to upload")
      elsif csv == :malformed || !csv.respond_to?(:headers)
        errors.add(:file, "The selected file must be a CSV")
      elsif csv.headers.exclude?("hecos_code")
        errors.add(:file, "The CSV must have a HECoS Code column")
      elsif rows.empty?
        errors.add(:file, "The CSV did not contain any relevant degrees")
      elsif rows.size > MAX_ROWS
        errors.add(:file, "The CSV must have #{number_with_delimiter(MAX_ROWS)} rows or fewer")
      end
    end

    def number_with_delimiter(number) = ActiveSupport::NumberHelper.number_to_delimited(number)
  end
end
