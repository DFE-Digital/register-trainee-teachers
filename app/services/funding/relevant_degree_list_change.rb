# frozen_string_literal: true

module Funding
  # Replaces an ITT subject's relevant degrees for an academic year with a new
  # list of HECoS codes, such as an uploaded file's: codes that are new are
  # added, ones not in the list are removed, and the rest are kept with their
  # DRCAH references.
  class RelevantDegreeListChange
    CHANGE_ORDER = { remove: 0, add: 1, no_change: 2 }.freeze

    attr_reader :academic_cycle, :allocation_subject, :hecos_codes

    def initialize(academic_cycle:, allocation_subject:, hecos_codes:)
      @academic_cycle = academic_cycle
      @allocation_subject = allocation_subject
      @hecos_codes = hecos_codes.uniq
    end

    def current
      @current ||= RelevantDegreeMapping.where(academic_cycle:, allocation_subject:).to_a
    end

    # HECoS codes to add.
    def to_add
      hecos_codes - current.map(&:hecos_code)
    end

    # RelevantDegreeMappings to remove.
    def to_remove
      current.reject { |mapping| hecos_codes.include?(mapping.hecos_code) }
    end

    # RelevantDegreeMappings to keep.
    def unchanged
      current.select { |mapping| hecos_codes.include?(mapping.hecos_code) }
    end

    def changes?
      to_add.any? || to_remove.any?
    end

    # [{ change:, reference:, hierarchy: }] for every HECoS code, removals first,
    # then by CAH level 1, 2 and 3 and HECoS label.
    def rows
      added = to_add.filter_map do |code|
        hierarchy = CahReference.hierarchy_for(code)
        { change: :add, reference: nil, hierarchy: hierarchy } if hierarchy
      end
      kept = unchanged.map { |mapping| { change: :no_change, reference: mapping.reference, hierarchy: mapping.hierarchy } }
      removed = to_remove.map { |mapping| { change: :remove, reference: mapping.reference, hierarchy: mapping.hierarchy } }

      (removed + added + kept).sort_by { |row| [CHANGE_ORDER[row[:change]], *self.class.sort_key(row[:hierarchy])] }
    end

    # Makes the change. Returns { added:, removed: } counts.
    def apply!(created_by:)
      adding = to_add
      removing = to_remove

      ActiveRecord::Base.transaction do
        RelevantDegreeMapping.where(id: removing.map(&:id)).destroy_all
        adding.each do |code|
          level_1_code, level_2_code = CahReference.cah_codes_for_hecos(code)
          RelevantDegreeMapping.create!(
            academic_cycle: academic_cycle, allocation_subject: allocation_subject, hecos_code: code,
            cah_level_1_code: level_1_code, cah_level_2_code: level_2_code, created_by: created_by
          )
        end
      end

      @current = nil
      { added: adding.size, removed: removing.size }
    end

    # How relevant degrees are listed: by CAH level 1, 2 and 3, then HECoS label.
    def self.sort_key(hierarchy)
      [
        hierarchy[:cah_level_1_code].to_s, hierarchy[:cah_level_2_code].to_s, hierarchy[:cah_level_3_code].to_s,
        hierarchy[:hecos_label].to_s.downcase, hierarchy[:hecos_code].to_s
      ]
    end
  end
end
