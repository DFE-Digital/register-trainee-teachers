---
title: Release notes
weight: 2
---

# Release notes

## v2027.0 (in development)

### Changes

* Removed deprecated `POST /trainees/{trainee_id}/recommend-for-qts`. Use `POST /trainees/{trainee_id}/update-qts-or-eyts-status`.
* Renamed request field `qts_standards_met_date` to `qts_or_eyts_requirements_met_date` on `POST /trainees/{trainee_id}/update-qts-or-eyts-status`.
* `hesa_id` is no longer required when `training_route` is HPITT ([HESA code `21`](/reference-data/v2026.1/training-route.html)), matching iQTS.
* Added support for the Teach Learn Change training route ([HESA code `22`](/reference-data/v2027.0/training-route.html)) for trainees starting from the 2027 to 2028 academic year. `hesa_id` is not required for this route, matching iQTS and HPITT.
* Removed the `ni_number` field.

## Upcoming — 2027 to 2028 academic year

### Changes

* Added support for the Early years teacher degree apprenticeship training route ([HESA code `23`](/reference-data/v2026.1/training-route.html)), for trainees starting in the 2027 to 2028 academic year or later
* `course_year` must be `1` to `3` for the Early years teacher degree apprenticeship. It decides which training year's grant applies.
* `employing_school_urn` is required for the Early years teacher degree apprenticeship

## v2026.1 — 20 March 2026

### Changes

* `hesa_id` is no longer required when `training_route` is HPITT ([HESA code `21`](/reference-data/v2026.1/training-route.html)), matching iQTS.
* Added [`GET /reference-data`](/api-docs/v2026.1/endpoints/get-reference-data.html) — returns HESA reference data and withdrawal reasons. Optional `field` query parameter returns a single field.
* Renamed `POST /trainees/{trainee_id}/recommend-for-qts` to `POST /trainees/{trainee_id}/update-qts-or-eyts-status`. [The old URL](/api-docs/v2026.1/endpoints/post-trainees-trainee-id-recommend-for-qts.html) is still supported but deprecated. Move to [the new URL](/api-docs/v2026.1/endpoints/post-trainees-trainee-id-update-qts-or-eyts-status.html) before the 2027 academic year.
* Added support for the iQTS training route ([HESA code `15`](/reference-data/v2026.1/training-route.html))
* New `iqts_country` field. Mandatory when the training route is iQTS. Accepts a valid HESA country code.
* Added support for the Assessment only training route ([HESA code `16`](/reference-data/v2026.1/training-route.html))
* Added support for the Early years assessment only training route ([HESA code `17`](/reference-data/v2026.1/training-route.html))
* Added support for the Early years undergrad training route ([HESA code `18`](/reference-data/v2026.1/training-route.html))
* Added support for the Early years postgrad training route ([HESA code `19`](/reference-data/v2026.1/training-route.html))
* Added support for the Early years salaried training route ([HESA code `20`](/reference-data/v2026.1/training-route.html))
* Added support for the HPITT postgrad training route ([HESA code `21`](/reference-data/v2026.1/training-route.html))
* `study_mode` is no longer required for Assessment only ([HESA code `16`](/reference-data/v2026.1/training-route.html)) and Early years assessment only ([HESA code `17`](/reference-data/v2026.1/training-route.html)) training routes
* `course_subject_1` must be [`100510` (Early Years Teaching)](/reference-data/v2026.1/course-subject.html#reference-data:~:text=100510) for early years training routes
* Trainees with a state of `recommended_for_award`, `withdrawn` or `awarded` can no longer be modified via the API, to be more in line with the Register UI. The following endpoints will return a `422` error with a `StateTransitionError`:

    * [POST `/trainees/{trainee_id}/placements`](/api-docs/v2026.1/endpoints/post-trainees-trainee-id-placements.html)
    * [POST `/trainees/{trainee_id}/degrees`](/api-docs/v2026.1/endpoints/post-trainees-trainee-id-degrees.html)
    * [PUT\|PATCH `/trainees/{trainee_id}`](/api-docs/v2026.1/endpoints/put-patch-trainees-trainee-id.html)
    * [PUT\|PATCH `/trainees/{trainee_id}/placements/{placement_id}`](/api-docs/v2026.1/endpoints/put-patch-trainees-trainee-id-placements-placement-id.html)
    * [PUT\|PATCH `/trainees/{trainee_id}/degrees/{degree_id}`](/api-docs/v2026.1/endpoints/put-patch-trainees-trainee-id-degrees-degree-id.html)
    * [DELETE `/trainees/{trainee_id}/placements/{placement_id}`](/api-docs/v2026.1/endpoints/delete-trainees-trainee-id-placements-placement-id.html)
    * [DELETE `/trainees/{trainee_id}/degrees/{degree_id}`](/api-docs/v2026.1/endpoints/delete-trainees-trainee-id-degrees-degree-id.html)

## v2026.0 — 30 January 2026

First release of the 2026 version of the Register API.

This is available for testing in the [sandbox environment](https://sandbox.register-trainee-teachers.service.gov.uk/).

### Changes

* Terminology change from 'Lead Partner' to 'Training Partner'. Changes have been made to field names, error messages, and documentation throughout the API.
* Field name changes:

  | Previous field name | New field name |
  |---|---|
  | `lead_partner_urn` | `training_partner_urn` |
  | `lead_partner_ukprn` | `training_partner_ukprn` |
  | `course_subject_one` | `course_subject_1` |
  | `course_subject_two` | `course_subject_2` |
  | `course_subject_three` | `course_subject_3` |
  | `withdraw_date` | `withdrawal_date` |
  | `withdraw_reasons` | `withdrawal_reasons` |

* Handling of course subject for primary courses:
  * An error will be returned if the age range is primary (max age 11 or less) but the `course_subject_1` is not [`100511` (Primary Teaching)](/reference-data/v2026.1/course-subject.html#reference-data:~:text=100511).
* Funding rules have been updated to include the 2026 to 2027 academic year funding.

## v2025.0 — 1 September 2025

First release of the 2025.0 version of the Register API.

Originally released for testing as v2025.0-rc on 13 May 2025.

### Changes

* Checks for uniqueness of disabilities
* Adds support for deferral reason to `POST /trainees/{trainee_id}/defer` endpoint
* Updated `POST /trainees/{trainee_id}/withdraw` endpoint with new data requirements to support the new withdrawal journey
* Added degree validation for `POST /trainees/{trainee_id}/recommend-for-qts` endpoint
* Added support for Lead Partner UKPRN
* Fixed placement creation when creating trainees
* Added additional validations
* Improved the responses when duplicate degree and placements are detected
* Removed some internal fields from responses
* Added support for some missing HESA data values
* Improved error messages to include exact field names in error response
* Updated reference documentation
* New withdrawal `reasons` value `safeguarding_concerns` and optional field `safeguarding_concern_reasons` for `POST /trainees/{trainee_id}/withdraw`

## v1.0-pre — 12 August 2024

Pre-release of the first major version of the Register API. This version is not
yet live but is available for testing.

### Changes

* `application_id` is now supported
* New `POST /trainees/{trainee_id}/withdraw` endpoint to withdraw a trainee
* New `POST /trainees/{trainee_id}/defer` endpoint to defer a trainee
* New `POST /trainees/{trainee_id}/recommend-for-qts` endpoint to changed status of a trainee for QTS
* Changes for ITT Reform 2024. These include support for lead partners and changes to the validation rules
* Better duplicate checks for degrees and placements
* Improved error messages for validation errors

## v0.1 — 22 April 2024

The draft version of the Register API was released on 22 April 2024. This is the first version of the API and will be subject to changes which may not be backward compatible.

### Known issues

* The `application_id` field is not currently supported but will be added in a future release.
