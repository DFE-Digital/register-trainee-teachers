import EytdaCohort, { cohortNumber } from './eytda_cohort'

const dateFields = (name, [day, month, year]) => `
  <input id="${name}_3i" name="course_details_form[${name}(3i)]" value="${day}">
  <input id="${name}_2i" name="course_details_form[${name}(2i)]" value="${month}">
  <input id="${name}_1i" name="course_details_form[${name}(1i)]" value="${year}">`

const setUp = ({ yearTwoEntry, chosen = '', preselect = true, start = ['', '', ''], end = ['', '', ''] }) => {
  document.body.innerHTML = `
<form>
  ${dateFields('itt_start_date', start)}
  ${dateFields('itt_end_date', end)}
  <div data-module="app-eytda-cohort" data-first-year="2026" data-last-start-date="2027-12-31" data-year-two-entry="${yearTwoEntry}" data-preselect="${preselect}" data-chosen="${chosen}" hidden>
    <input type="hidden" data-cohort-question-shown value="">
    <div data-cohort-changed hidden></div>
    <span data-cohort-hint></span>
    <div data-cohort-before-first hidden></div>
    ${[1, 2, 3].map((number) => `<div data-cohort="${number}" hidden><input type="radio" name="course_details_form[cohort_number]" value="${number}"></div>`).join('')}
  </div>
</form>`
  EytdaCohort.init()
}

const setDate = (name, values) => {
  ['3i', '2i', '1i'].forEach((part, index) => {
    const input = document.getElementById(`${name}_${part}`)
    input.value = values[index]
    input.dispatchEvent(new Event('input', { bubbles: true }))
  })
}
const section = () => document.querySelector('[data-module="app-eytda-cohort"]')
const shown = () => document.querySelector('[data-cohort-question-shown]').value
const changed = () => !document.querySelector('[data-cohort-changed]').hidden
const offered = () => [...document.querySelectorAll('[data-cohort]')].filter((option) => !option.hidden).map((option) => Number(option.dataset.cohort))
const selected = () => Number(document.querySelector('[type=radio]:checked')?.value) || null
const beforeFirst = () => !document.querySelector('[data-cohort-before-first]').hidden
const hint = () => !document.querySelector('[data-cohort-hint]').hidden

describe('cohortNumber', () => {
  it('uses the academic year, 1 August to 31 July', () => {
    expect(cohortNumber(new Date(2026, 6, 31), 2026)).toEqual(0)
    expect(cohortNumber(new Date(2026, 7, 1), 2026)).toEqual(1)
    expect(cohortNumber(new Date(2027, 0, 11), 2026)).toEqual(1)
    expect(cohortNumber(new Date(2027, 8, 1), 2026)).toEqual(2)
  })
})

describe('EytdaCohort', () => {
  it('shows two cohorts for Year 2 entry once both dates are entered, with none selected', () => {
    setUp({ yearTwoEntry: true })
    setDate('itt_start_date', ['1', '9', '2027'])
    expect(section().hidden).toBe(true)
    expect(shown()).toEqual('')

    setDate('itt_end_date', ['31', '5', '2029'])
    expect(section().hidden).toBe(false)
    expect(shown()).toEqual('1')
    expect(offered()).toEqual([1, 2])
    expect(selected()).toBeNull()
  })

  it('selects the only cohort, and follows the start date', () => {
    setUp({ yearTwoEntry: false, end: ['31', '5', '2030'] })
    setDate('itt_start_date', ['1', '9', '2027'])
    expect(offered()).toEqual([2])
    expect(selected()).toEqual(2)

    setDate('itt_start_date', ['1', '9', '2026'])
    expect(selected()).toEqual(1)
    expect(changed()).toBe(false)
  })

  it('does not select one for a registered trainee', () => {
    setUp({ yearTwoEntry: false, preselect: false, end: ['31', '5', '2030'] })
    setDate('itt_start_date', ['1', '9', '2027'])
    expect(offered()).toEqual([2])
    expect(selected()).toBeNull()
  })

  it('clears a choice that is no longer offered, and restores it if the dates go back', () => {
    setUp({ yearTwoEntry: false, chosen: 2, start: ['1', '9', '2027'], end: ['31', '5', '2030'] })
    setDate('itt_start_date', ['1', '9', '2026'])
    expect(offered()).toEqual([1])
    expect(selected()).toBeNull()
    expect(changed()).toBe(true)

    setDate('itt_start_date', ['1', '9', '2027'])
    expect(selected()).toEqual(2)
    expect(changed()).toBe(false)
  })

  it('keeps a choice that is still offered', () => {
    setUp({ yearTwoEntry: true, start: ['1', '9', '2027'], end: ['31', '5', '2029'] })
    setDate('itt_end_date', ['30', '6', '2029'])
    document.querySelector('[value="1"][type=radio]').click()
    setDate('itt_start_date', ['1', '9', '2026'])
    expect(offered()).toEqual([1])
    expect(selected()).toEqual(1)
    expect(changed()).toBe(false)
  })

  it('hides the warning once another cohort is chosen', () => {
    setUp({ yearTwoEntry: false, chosen: 2, end: ['31', '5', '2030'] })
    setDate('itt_start_date', ['1', '9', '2026'])
    document.querySelector('[value="1"][type=radio]').click()
    expect(changed()).toBe(false)
  })

  it.each([true, false])('hides the question when the start date is too far ahead (Year 2 entry: %s)', (yearTwoEntry) => {
    setUp({ yearTwoEntry, end: ['31', '5', '2033'] })
    for (const start of [['1', '1', '2028'], ['1', '9', '2028'], ['1', '9', '2030']]) {
      setDate('itt_start_date', start)
      expect(section().hidden).toBe(true)
      expect(shown()).toEqual('')
      expect(selected()).toBeNull()
    }

    setDate('itt_start_date', ['31', '12', '2027'])
    expect(section().hidden).toBe(false)
    expect(offered()).toEqual(yearTwoEntry ? [1, 2] : [2])
  })

  it.each([true, false])('offers Cohort 1 with a message, and none selected, before 1 August 2026 (Year 2 entry: %s)', (yearTwoEntry) => {
    setUp({ yearTwoEntry, end: ['31', '5', '2028'] })
    for (const start of [['1', '9', '2025'], ['31', '7', '2026']]) {
      setDate('itt_start_date', start)
      expect(section().hidden).toBe(false)
      expect(beforeFirst()).toBe(true)
      expect(hint()).toBe(false)
      expect(offered()).toEqual([1])
      expect(selected()).toBeNull()
    }

    setDate('itt_start_date', ['1', '8', '2026'])
    expect(beforeFirst()).toBe(false)
    expect(hint()).toBe(true)
    expect(selected()).toEqual(1)
  })

  it('does not ask for another cohort when the start date moves before Cohort 1', () => {
    setUp({ yearTwoEntry: false, chosen: 2, start: ['1', '9', '2027'], end: ['31', '5', '2030'] })
    setDate('itt_start_date', ['1', '7', '2026'])
    expect(selected()).toBeNull()
    expect(changed()).toBe(false)
  })

  it('hides the question when the end date is not after the start', () => {
    setUp({ yearTwoEntry: true, start: ['1', '9', '2026'], end: ['31', '5', '2028'] })
    setDate('itt_start_date', ['1', '9', '2028'])
    expect(section().hidden).toBe(true)
  })
})
