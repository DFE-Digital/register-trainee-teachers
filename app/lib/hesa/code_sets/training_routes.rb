# frozen_string_literal: true

module Hesa
  module CodeSets
    module TrainingRoutes
      # https://www.hesa.ac.uk/collection/c22053/xml/c22053/c22053codelists.xsd
      MAPPING = {
        "02" => TRAINING_ROUTE_ENUMS[:school_direct_tuition_fee],
        "03" => TRAINING_ROUTE_ENUMS[:school_direct_salaried],
        "09" => TRAINING_ROUTE_ENUMS[:opt_in_undergrad],
        "10" => TRAINING_ROUTE_ENUMS[:pg_teaching_apprenticeship],
        "11" => TRAINING_ROUTE_ENUMS[:provider_led_undergrad],
        "12" => TRAINING_ROUTE_ENUMS[:provider_led_postgrad],
        "14" => TRAINING_ROUTE_ENUMS[:teacher_degree_apprenticeship],
        "15" => TRAINING_ROUTE_ENUMS[:iqts],
        "16" => TRAINING_ROUTE_ENUMS[:assessment_only],
        "17" => TRAINING_ROUTE_ENUMS[:early_years_assessment_only],
        "18" => TRAINING_ROUTE_ENUMS[:early_years_undergrad],
        "19" => TRAINING_ROUTE_ENUMS[:early_years_postgrad],
        "20" => TRAINING_ROUTE_ENUMS[:early_years_salaried],
        "21" => TRAINING_ROUTE_ENUMS[:hpitt_postgrad],
        "22" => TRAINING_ROUTE_ENUMS[:teach_learn_change],
        "23" => TRAINING_ROUTE_ENUMS[:early_years_teacher_degree_apprenticeship],
      }.freeze
    end
  end
end
