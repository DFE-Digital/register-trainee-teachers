// EYTDA course details: show the cohorts for the course start date and the Level 5
// declaration as the dates change. The server checks the answer too.

import { dateFrom } from './course_length_warning'

// The cohort for the academic year a date is in, 1 August to 31 July. 0 or less
// is before Cohort 1, which starts in firstYear.
export function cohortNumber (date, firstYear) {
  const startYear = date.getMonth() >= 7 ? date.getFullYear() : date.getFullYear() - 1
  return startYear - firstYear + 1
}

export default class EytdaCohort {
  static init () {
    document.querySelectorAll('[data-module="app-eytda-cohort"]').forEach((section) => new EytdaCohort(section))
  }

  constructor (section) {
    this.section = section
    this.form = section.closest('form')
    this.shown = section.querySelector('[data-cohort-question-shown]')
    this.changed = section.querySelector('[data-cohort-changed]')
    this.hint = section.querySelector('[data-cohort-hint]')
    this.beforeFirst = section.querySelector('[data-cohort-before-first]')
    this.options = [...section.querySelectorAll('[data-cohort]')]
    // The cohort the provider chose. One selected for them isn't kept here.
    this.chosen = Number(section.dataset.chosen) || null

    this.form.addEventListener('input', (event) => this.update(event))
    this.form.addEventListener('change', (event) => this.update(event))
  }

  update (event) {
    if (this.section.contains(event.target)) return this.choose(event.target)

    const offered = this.offered()
    this.section.hidden = !offered.length
    this.shown.value = offered.length ? '1' : ''
    const beforeFirst = offered.length > 0 && this.startsBeforeFirst()
    this.beforeFirst.hidden = !beforeFirst
    this.hint.hidden = beforeFirst
    this.select(offered, beforeFirst)
    this.changed.hidden = beforeFirst || !this.chosen || offered.includes(this.chosen)
  }

  choose (radio) {
    this.chosen = Number(radio.value)
    this.changed.hidden = true
  }

  offered () {
    const { firstYear, lastStartDate, yearTwoEntry } = this.section.dataset
    const start = dateFrom(this.form, 'itt_start_date')
    const end = dateFrom(this.form, 'itt_end_date')
    if (!start || !end || end <= start) return []
    // Too far ahead: Register doesn't accept the date, or doesn't have its academic year.
    if (start > new Date(`${lastStartDate}T00:00:00`)) return []

    // A course that starts before Cohort 1 can only join Cohort 1.
    if (this.startsBeforeFirst()) return [1]

    const number = cohortNumber(start, Number(firstYear))
    return (yearTwoEntry === 'true' ? [number - 1, number] : [number]).filter((cohort) => cohort > 0)
  }

  startsBeforeFirst () {
    const start = dateFrom(this.form, 'itt_start_date')
    return !!start && cohortNumber(start, Number(this.section.dataset.firstYear)) < 1
  }

  // Keep the provider's choice while it's offered. If it's the only cohort and
  // they haven't answered, select it for them, unless they can leave it blank.
  select (offered, beforeFirst) {
    const only = this.section.dataset.preselect === 'true' && !beforeFirst && !this.chosen && offered.length === 1
    const selected = only ? offered[0] : this.chosen

    this.options.forEach((option) => {
      const number = Number(option.dataset.cohort)
      option.hidden = !offered.includes(number)
      option.querySelector('input').checked = !option.hidden && number === selected
    })
  }
}
