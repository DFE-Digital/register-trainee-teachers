---
title: Release notes
weight: 2
---

# Release notes

## v2027.0 (in development)

### New values

The following new values have been added:

#### Training route

<table class="govuk-table">
  <thead class="govuk-table__head">
    <tr class="govuk-table__row">
      <th scope="col" class="govuk-table__header">Code</th>
      <th scope="col" class="govuk-table__header">Label</th>
    </tr>
  </thead>
  <tbody class="govuk-table__body">
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">22</td>
      <td class="govuk-table__cell">Teach Learn Change</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">23</td>
      <td class="govuk-table__cell">Early Years Teacher Degree Apprenticeship</td>
    </tr>
  </tbody>
</table>

Teach Learn Change and Early Years Teacher Degree Apprenticeship are only valid for trainees starting from the 2027 to 2028 academic year.

## v2026.1 — 20 March 2026

### New values

The following new values have been added:

#### Training route

<table class="govuk-table">
  <thead class="govuk-table__head">
    <tr class="govuk-table__row">
      <th scope="col" class="govuk-table__header">Code</th>
      <th scope="col" class="govuk-table__header">Label</th>
    </tr>
  </thead>
  <tbody class="govuk-table__body">
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">15</td>
      <td class="govuk-table__cell">iQTS</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">16</td>
      <td class="govuk-table__cell">Assessment only</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">17</td>
      <td class="govuk-table__cell">Early years assessment only</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">18</td>
      <td class="govuk-table__cell">Early years undergrad</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">19</td>
      <td class="govuk-table__cell">Early years postgrad</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">20</td>
      <td class="govuk-table__cell">Early years salaried</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">21</td>
      <td class="govuk-table__cell">HPITT postgrad</td>
    </tr>
  </tbody>
</table>

#### iQTS country

New reference data item `iqts_country` has been added. This is mandatory when the training route is iQTS. Accepts a valid HESA country code.

## v2026.0 — 30 January 2026

All reference data items remain unchanged from v2025.0. All existing values remain valid and supported.

Documentation has been updated to reduce duplication and include some additional information.

## v2025.0 — 23 July 2025

### Overview

This release note sets out changes to reference data used in the Register service for the 2025 to 2026 academic year.

It includes:

<ul class="govuk-list govuk-list--bullet">
  <li>new data values</li>
  <li>removed values</li>
  <li>updated values</li>
  <li>values that are not currently supported</li>
  <li>confirmation of unchanged data items</li>
</ul>

These changes must be reflected in provider submissions.

### New values

The following new value has been added:

#### Training route

<table class="govuk-table">
  <thead class="govuk-table__head">
    <tr class="govuk-table__row">
      <th scope="col" class="govuk-table__header">Code</th>
      <th scope="col" class="govuk-table__header">Label</th>
    </tr>
  </thead>
  <tbody class="govuk-table__body">
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">14</td>
      <td class="govuk-table__cell">Teacher Degree Apprenticeship </td>
    </tr>
  </tbody>
</table>

### Removed values

The following value has been removed and must no longer be used:

#### Training route

<table class="govuk-table">
  <thead class="govuk-table__head">
    <tr class="govuk-table__row">
      <th scope="col" class="govuk-table__header">Code</th>
      <th scope="col" class="govuk-table__header">Label</th>
    </tr>
  </thead>
  <tbody class="govuk-table__body">
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">13</td>
      <td class="govuk-table__cell">Provider-led salaried postgraduate</td>
    </tr>
  </tbody>
</table>


### Updated values

The following existing values have had their labels updated to improve clarity or reflect current policy. The codes have not changed.

#### Fund code

<table class="govuk-table">
  <thead class="govuk-table__head">
    <tr class="govuk-table__row">
      <th scope="col" class="govuk-table__header">Code</th>
      <th scope="col" class="govuk-table__header">Label</th>
    </tr>
  </thead>
  <tbody class="govuk-table__body">
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">2</td>
      <td class="govuk-table__cell">Not eligible for student finance</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">7</td>
      <td class="govuk-table__cell">Eligible for student finance</td>
    </tr>
  </tbody>
</table>

### Unsupported values

The following values are not currently supported by the Register service and must not be used. These have either never been accepted or are now explicitly excluded.

#### Nationality

<table class="govuk-table">
  <thead class="govuk-table__head">
    <tr class="govuk-table__row">
      <th scope="col" class="govuk-table__header">Code</th>
      <th scope="col" class="govuk-table__header">Label</th>
    </tr>
  </thead>
  <tbody class="govuk-table__body">
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">AA</td>
      <td class="govuk-table__cell">Stateless</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">EH</td>
      <td class="govuk-table__cell">Western Sahara </td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">GS</td>
      <td class="govuk-table__cell">South Georgia and The South Sandwich Islands</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">MP</td>
      <td class="govuk-table__cell">Northern Mariana Islands</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">QN</td>
      <td class="govuk-table__cell">Serbia and Montenegro not otherwise specified</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">QO</td>
      <td class="govuk-table__cell">Kosovo</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">XC</td>
      <td class="govuk-table__cell">Cyprus not otherwise specified</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">XL</td>
      <td class="govuk-table__cell">Channel Islands not otherwise specified</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">XM</td>
      <td class="govuk-table__cell">Czechoslovakia not otherwise specified</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">XN</td>
      <td class="govuk-table__cell">USSR not otherwise specified</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">XO</td>
      <td class="govuk-table__cell">Yugoslavia not otherwise specified</td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">ZZ</td>
      <td class="govuk-table__cell">Not known</td>
    </tr>
  </tbody>
</table>

#### Age range

<table class="govuk-table">
  <thead class="govuk-table__head">
    <tr class="govuk-table__row">
      <th scope="col" class="govuk-table__header">Code</th>
      <th scope="col" class="govuk-table__header">Label</th>
    </tr>
  </thead>
  <tbody class="govuk-table__body">
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">99801</td>
      <td class="govuk-table__cell">Teacher training qualification for further education or higher education </td>
    </tr>
    <tr class="govuk-table__row">
      <td class="govuk-table__cell">99803</td>
      <td class="govuk-table__cell">Teacher training qualification described as other </td>
    </tr>
  </tbody>
</table>

### No changes

The following reference data items have not changed. All existing values under these categories remain valid and supported:

- Age ranges (excluding unsupported codes listed above)
- Awarding institution
- Course subjects
- Degree country
- Degree grade
- Degree subject
- Degree types
- Disabilities
- Ethnicity
- Fund code (excluding updated labels above)
- Funding method
- ITT aim
- Nationality (excluding unsupported codes listed above)
- Qualification aim
- Sex
- Study mode
- Training initiative
- Training route (excluding changes listed above)

If you have questions, contact the Register team.
