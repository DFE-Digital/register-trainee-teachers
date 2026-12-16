# frozen_string_literal: true

ALLOCATION_SUBJECT_SPECIALISM_MAPPING = {
  AllocationSubjects::ANCIENT_LANGUAGES => [
    CourseSubjects::ANCIENT_HEBREW,
    CourseSubjects::CLASSICAL_GREEK_STUDIES,
    CourseSubjects::LATIN_LANGUAGE,
  ],
  AllocationSubjects::ART_AND_DESIGN => [
    CourseSubjects::ART_AND_DESIGN,
    CourseSubjects::GRAPHIC_DESIGN,
  ],
  AllocationSubjects::BIOLOGY => [
    CourseSubjects::BIOLOGY,
    CourseSubjects::APPLIED_BIOLOGY,
    CourseSubjects::ENVIRONMENTAL_SCIENCES,
  ],
  AllocationSubjects::BUSINESS_STUDIES => [
    CourseSubjects::BUSINESS_STUDIES,
    CourseSubjects::BUSINESS_MANAGEMENT,
    CourseSubjects::RECREATION_AND_LEISURE_STUDIES,
    CourseSubjects::RETAIL_MANAGEMENT,
  ],
  AllocationSubjects::CHEMISTRY => [
    CourseSubjects::CHEMISTRY,
    CourseSubjects::APPLIED_CHEMISTRY,
  ],
  # Its own funding subject from 2027 to 2028, so it can be funded on its own.
  # It was part of Other subjects before.
  AllocationSubjects::CITIZENSHIP => [
    CourseSubjects::CITIZENSHIP,
  ],
  AllocationSubjects::CLASSICS => [
    CourseSubjects::CLASSICAL_STUDIES,
    CourseSubjects::HISTORICAL_LINGUISTICS,
  ],
  AllocationSubjects::COMPUTING => [
    CourseSubjects::APPLIED_COMPUTING,
    CourseSubjects::COMPUTER_SCIENCE,
    CourseSubjects::INFORMATION_TECHNOLOGY,
  ],
  AllocationSubjects::DESIGN_AND_TECHNOLOGY => [
    CourseSubjects::DESIGN_AND_TECHNOLOGY,
    CourseSubjects::CONSTRUCTION_AND_THE_BUILT_ENVIRONMENT,
    CourseSubjects::DESIGN,
    CourseSubjects::ELECTRONICS,
    CourseSubjects::FOOD_AND_BEVERAGE_STUDIES,
    CourseSubjects::GENERAL_OR_INTEGRATED_ENGINEERING,
    CourseSubjects::HOSPITALITY,
    CourseSubjects::MANUFACTURING_ENGINEERING,
    CourseSubjects::MATERIALS_SCIENCE,
    CourseSubjects::PRODUCT_DESIGN,
    CourseSubjects::PRODUCTION_AND_MANUFACTURING_ENGINEERING,
    CourseSubjects::TEXTILES_TECHNOLOGY,
  ],
  AllocationSubjects::DRAMA => [
    CourseSubjects::DRAMA,
    CourseSubjects::PERFORMING_ARTS,
  ],
  AllocationSubjects::EARLY_YEARS_ITT => [
    CourseSubjects::EARLY_YEARS_TEACHING,
  ],
  AllocationSubjects::ECONOMICS => [
    CourseSubjects::ECONOMICS,
  ],
  AllocationSubjects::ENGLISH => [
    CourseSubjects::ENGLISH_STUDIES,
    CourseSubjects::ENGLISH_AS_SECOND_LANGUAGE,
    CourseSubjects::TEACHING_ENGLISH_AS_A_FOREIGN_LANGUAGE,
  ],
  AllocationSubjects::FRENCH_LANGUAGE => [
    CourseSubjects::FRENCH_LANGUAGE,
  ],
  AllocationSubjects::GEOGRAPHY => [
    CourseSubjects::GEOGRAPHY,
  ],
  AllocationSubjects::GENERAL_SCIENCES => [
    CourseSubjects::GENERAL_SCIENCES,
  ],
  AllocationSubjects::GERMAN_LANGUAGE => [
    CourseSubjects::GERMAN_LANGUAGE,
  ],
  AllocationSubjects::HISTORY => [
    CourseSubjects::HISTORY,
  ],
  AllocationSubjects::MATHEMATICS => [
    CourseSubjects::MATHEMATICS,
    CourseSubjects::STATISTICS,
  ],
  AllocationSubjects::MODERN_LANGUAGES => [
    CourseSubjects::MODERN_LANGUAGES,
    CourseSubjects::ARABIC_LANGUAGES,
    CourseSubjects::CHINESE_LANGUAGES,
    CourseSubjects::FRENCH_LANGUAGE,
    CourseSubjects::GERMAN_LANGUAGE,
    CourseSubjects::ITALIAN_LANGUAGE,
    CourseSubjects::JAPANESE_LANGUAGE,
    CourseSubjects::PORTUGUESE_LANGUAGE,
    CourseSubjects::RUSSIAN_LANGUAGES,
    CourseSubjects::SPANISH_LANGUAGE,
    CourseSubjects::WELSH_LANGUAGE,
  ],
  AllocationSubjects::MUSIC => [
    CourseSubjects::MUSIC_EDUCATION_AND_TEACHING,
  ],
  AllocationSubjects::OTHER_SUBJECTS => [
    CourseSubjects::CHILD_DEVELOPMENT,
    CourseSubjects::HAIR_AND_BEAUTY_SCIENCES,
    CourseSubjects::HEALTH_AND_SOCIAL_CARE,
    CourseSubjects::HEALTH_STUDIES,
    CourseSubjects::LAW,
    CourseSubjects::MEDIA_AND_COMMUNICATION_STUDIES,
    CourseSubjects::PSYCHOLOGY,
    CourseSubjects::PUBLIC_SERVICES,
    CourseSubjects::SOCIAL_SCIENCES,
    CourseSubjects::TRAVEL_AND_TOURISM,
    CourseSubjects::UK_GOVERNMENT_PARLIAMENTARY_STUDIES,
  ],
  AllocationSubjects::PHYSICAL_EDUCATION => [
    CourseSubjects::PHYSICAL_EDUCATION,
    CourseSubjects::DANCE,
    CourseSubjects::SPORTS_MANAGEMENT,
    CourseSubjects::SPORT_AND_EXERCISE_SCIENCES,
  ],
  AllocationSubjects::PHYSICS => [
    CourseSubjects::PHYSICS,
    CourseSubjects::APPLIED_PHYSICS,
  ],
  AllocationSubjects::RELIGIOUS_EDUCATION => [
    CourseSubjects::PHILOSOPHY,
    CourseSubjects::RELIGIOUS_STUDIES,
  ],
  AllocationSubjects::SPANISH_LANGUAGE => [
    CourseSubjects::SPANISH_LANGUAGE,
  ],
  AllocationSubjects::PRIMARY => [
    CourseSubjects::PRIMARY_TEACHING,
  ],
}.freeze
