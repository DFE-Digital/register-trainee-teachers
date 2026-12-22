# Support Playbook

## Making data changes

If you’re making a data change, you must include an `audit_comment` so that we can see why we did this. For example:

```ruby
trainee.update(date_of_birth: <whatevs>, audit_comment: 'Update from the trainee via TRS')
```

## Clearing a user's DfE Sign-in ID

When a user is refused at sign-in because their Register account is linked to a different DfE
Sign-in account, the logs include `user_id=` but not the email or DSI ID. Clear the stored ID so
their next sign-in can link the current DfE Sign-in account:

```ruby
user = User.kept.find(<id>) # from the refusal log user_id=
user.update!(dfe_sign_in_uid: nil)
```

Before clearing, confirm the person is who they say they are through their provider or
organisation. After the ID is cleared, the next sign-in with that email gets linked, including
someone who has registered a recycled address. Checking which DfE Sign-in account they expect to
use is not enough. DfE Sign-in cannot restore a previous `sub`.

## Changing training route

Sometimes support will ask a dev to update the training route. Here is an example for updating a route to `school_direct_salaried`.

```ruby
trainee = Trainee.find_by(slug: "XXX")
manager = RouteDataManager.new(trainee: trainee)
manager.update_training_route!("school_direct_salaried")
```

A bunch of fields will be set to `nil`, see `RouteDataManager` class. Ask support to communicate with the user to update the Trainee record for the missing information.

`update_training_route!` no longer kicks off an update to TRS so that will need to be done manually if needed.

## Changing the withdrawal date for a withdrawn trainee

Sometimes support will ask a dev to change the withdrawal date for a trainee.

```ruby
trainee = Trainee.find_by(slug: "XXX")
trainee.current_withdrawal.update!(date: Date.new(2024, 3, 3), audit_comment: "Reason for changing the date")
```

## Unwithdrawing a withdrawn trainee

Sometimes support will ask a dev to unwithdraw a trainee which has been
withdrawn in error. When logged in as a system admin the trainee's withdrawal
can be reverted by clicking on `Undo withdrawal` at the `Withdrawal details`
section in the trainee show page `/trainees/:slug`

## Backfilling a trainee with an existing TRN (bypassing TRS)

Use this when a trainee already has a TRN (for example, from the data pipeline) and must be backfilled without sending a TRN request or professional-status update to TRS. This sets the final state and all dates directly in one operation, avoiding the state events that stamp current timestamps. This example is for `early_years_undergrad` (EYTS); for other routes, see the signpost below.

```ruby
provider = Provider.find(provider_id)

# Set these explicitly for the backfill rather than relying on event side effects
submitted_for_trn_at = Time.zone.local(2017, 9, 1)
recommended_for_award_at = Time.zone.local(2018, 7, 1)
outcome_date = Date.new(2018, 7, 31)
awarded_at = outcome_date

attrs = {
  first_names: "first_names",
  last_name: "last_name",
  sex: "female",
  date_of_birth: Date.new(1997, 7, 2),
  ethnic_group: "white_ethnic_group",
  ethnic_background: "British, English, Northern Irish, Scottish, or Welsh",
  diversity_disclosure: "diversity_disclosed",
  disability_disclosure: "no_disability",
  provider_trainee_id: "xxx xxxx",
  training_route: "early_years_undergrad",
  email: "test@example.com",
  nationality_ids: [Nationality.find_by!(name: "british").id],
  itt_start_date: Date.new(2017, 9, 1),
  itt_end_date: Date.new(2018, 7, 31),
  study_mode: "full_time",
  trainee_start_date: Date.new(2017, 9, 1),
  record_source: "manual",
  training_initiative: "no_initiative",
  placement_detail: "no_placement_detail",
  training_partner_not_applicable: true,
  trn: "1770318",
  submitted_for_trn_at: submitted_for_trn_at,
  recommended_for_award_at: recommended_for_award_at,
  outcome_date: outcome_date,
  awarded_at: awarded_at,
  state: :awarded,
  audit_comment: "Backfill from data pipeline",
}

trainee = provider.trainees.new(attrs)
trainee.set_early_years_course_details
trainee.save!
```

This does not call `submit_for_trn!`, `recommend_for_award!`, or `award_qts!`, so it does not enqueue TRS jobs or stamp `submitted_for_trn_at`/`recommended_for_award_at` with the current time. Check `Trainee.find_by(trn: "1770318")` before creating the record to avoid duplicating an existing trainee.

> **Other routes:** this example assumes `early_years_undergrad`, where the course subject/phase/age range are set by `set_early_years_course_details`. For QTS routes and other routes, populate the route-specific course details and required data (for example degrees where `requires_degree?`, placements where `requires_placements?`, training partner/employing school as applicable) using the normal manual/UI flow, then set the same final `state`, dates, and `trn` directly. The award type is determined by the route (`Trainee#award_type`: EYTS for early years routes, QTS for QTS routes).

## Error codes on TRS trainee jobs

Sometimes the different jobs that send trainee info to TRS (such as
`Trs::UpdateTraineeJob` and `Trs::UpdateProfessionalStatus`) will produce an
error. You can view these failed jobs under Failed jobs in Mission Control
(`/system-admin/jobs`).

Sometimes a trainee will have both a failed update job, and a failed update
professional status job. In this case, make sure to re-run the update job
first. If you run the professional status job first and then try to run the
update job, the update will fail as the trainee will already have QTS (and
therefore can no longer be updated on TRS’s end).

We have a couple of services you can call which retrieve data about the trainee
in TRS.

If the trainee has a TRN already, call this (where `t` is the trainee):

```ruby
Trs::RetrieveTeacher.call(trainee: t)
```

This list is not exhaustive, but here are some common errors types that we see:

### 500 error

This is a cloud server error. You can usually just rerun these jobs and they’ll
succeed. If not, speak with the TRS team about the trainee.

### 404 error

This is triggered by `Trs::RetrieveTeacher` when TRS cannot find the trainee on their side.

```json
status: 404, body: {"title": "Person not found.", "status": 404, "detail": "TRN: '1234567890'","errorCode":10001}
```


and by `Trs::RetrieveTrnRequest` when TRS cannot find the TRN request on their side:

```json
status: 404, body: {"title": "TRN request does not exist.","status": 404, "detail": "TRN request ID: 'fe7711e7-5f0d-478a-9ce2-a9b1b9835c36'", "errorCode": 10031}
```

* You may also see this error come up when the trainee’s TRN is inactive on the TRS side

Speak with the TRS team to work out if it’s one of the above issues. Align the date of birth on both services and re-run the job.

### 400 error

This error means there is an unprocessable entry. This normally means there is
some kind of validation error in the payload which will need to be
investigated.

```json
status: 400, body: {"type":"https://tools.ietf.org/html/rfc9110#section-15.5.1","title":"One or more validation errors occurred.","status":400,"errors":{"holdsFrom":["Holds from date must be specified when status is 'Holds'."]}
```

* There might be a trainee state mismatch here between TRS and Register
* We’ve seen this error when a trainee has been withdrawn on TRS and awarded QTS on Register
* We have some known examples of trainees like this so it’s worth checking with our support team to see if there are existing comms about the trainee
* In this case you might need to check with the provider what the state of the record should be

```json
status: 400, body: {"title":"Teacher has no incomplete ITT record", "status":400, "errorCode":10005}
```

* If this error came from the changing status for QTS job, then the trainee might be stuck in change status for gaining QTS state
* If everything matches on TRS’s side (trainee details, the provider) then you may be able to just change the trainees’ QTS status on Register’s side
* If any doubt then check with the provider
* We’ve also seen this error on the withdraw job - cross-reference with TRS and check with provider if necessary to see what state the trainee should be in

```json
"qualification.providerUkprn":["Organisation not found"]
```

* We send the UKPRN of the trainee’s degree institution to TRS
* This error happens when TRS do not have a matching UKPRN on their end for the trainee’s degree organisation
* Locate the institution_uuid for the failing trainee and look up the UKPRN in the DfE Reference Data gem repo
* Send the UKPRN and degree institution details over to TRS so they can add on their side and re-run the job

```json
{"initialTeacherTraining.programmeType":["Teacher already has QTS/EYTS date"]}
```

* We’ve noticed there is likely a race condition sometimes causing this error
* When we run an award job, an update job is also kicked off
* We think that sometimes the award job succeeds before the update job, which causes this error on the update job
* Cross reference the trainee details on Register with the trainee details on TRS, you can use the TRS API for this - checking the trainee timeline on Register can also be helpful

  ```ruby
  Trs::RetrieveTeacher.call(trainee:)
  ```

* If there are no differences, it is likely a race condition and you can delete the failed update job
* If there are differences, speak to TRS and maybe contact provider to see what needs updating

### Trs::RetrieveTrnJob for Trainee id: xxx has timed out after 4 days

We see this error on Teams when our polling job times out before we receive a
TRN from TRS. The default timeout is four days from the trainee’s
`submitted_for_trn_at` date.

We need to understand from TRS why the TRN is taking a while to assign. Is there
a problem we need to address?

If there is no issue, we can kick off another polling job with a timeout in the
future:

```ruby
Trs::RetrieveTrnJob.perform_later(t.trs_trn_request, Date.today + 4.days)
```

### 500 error

Generally returned without a response body, often indicates a duplicate provider record on the TRS side. You'll need to liaise with the TRS team to resolve this.

### 503 error

May indicate that TRS is down.

```json
status: 503, body: {"type":"https://tools.ietf.org/html/rfc9110#section-15.6.4","title":"Service Unavailable","status":503,"traceId":"00-d25977e8c3bea5a9d8fcfd2041e1e4ae-229da0abb1de21bc-00"}
```

## Incorrectly awarded trainee

If a trainee has incorrectly had their status changed for QTS or EYTS in register this will also impact TRS.

In this scenario we must also contact TRS to fix the trainee status change and update the trainee status in register.

```ruby
trainee = Trainee.find_by(slug: "limax")

trainee.update(state: :trn_received, recommended_for_award_at: nil, awarded_at: nil, outcome_date: nil, audit_comment: 'fill in the blanks')
```

All record changes should be sent to TRS unless otherwise specified or impossible (for example, we cannot send a DOB update). If TRS already has that info (for example, they’re awarded on TRS, and we’re just awarding on Register) we should not send any information.

Register support may need to communicate with the trainee and provider to ensure that they understand the error and the resolution.

## Managing the Solid Queue queue

Mission Control (`/system-admin/jobs`) shows the queues, failed jobs, workers and
recurring tasks. Failed jobs can be retried or discarded there. Recurring tasks
can be started with Run now.

### Console commands

#### Inspect jobs in a queue

```ruby
SolidQueue::Job.where(queue_name: "trs", finished_at: nil).select { _1.arguments.to_s.include? "122803" } # select jobs containing user id value 122803
```

#### Tally by job type

```ruby
SolidQueue::Job.where(queue_name: "default", finished_at: nil).group(:class_name).count
```

#### Failed jobs

```ruby
include Hashable

failed = SolidQueue::FailedExecution.includes(:job)

# unique user ids
failed.map { deep_dig(_1.job.arguments["arguments"][0], "_aj_globalid").split("/").last }.uniq.count
# eg count 405 errors
failed.select { _1.message.starts_with? "status: 405" }.count
# retry
failed.select { _1.message.starts_with? "status: 405" }.each(&:retry)
```

## Settings

Sometimes we need to toggle/change features and settings. This can be done using the `kubectl set env` command. For example:

```sh
# set the ENV, the pods will automatically restart once the process has gone through
kubectl -n bat-production set env deployment/production SETTINGS__FEATURES__SIGN_IN_METHOD=otp
```

This process can take a short while, follow [Verifying settings has been changed](#verifying-settings-has-been-changed)

The format of the ENV you set is important. Double underscores `__` are the equivalent of subsections in `settings.yml` so the above is equivalent to:

```yml
# config/settings.yml

features:
  sign_in_method: otp
```

### Verifying settings has been changed

To check how the process is going. Use `kubectl get pods`. For example:

```sh
# Check that the old pods now have a status showing `Terminating`` and the new ones show `Running``.
kubectl -n bat-production get pods
```

To check that the environment variable has ben set. Use `kubectl describe`

```sh
kubectl -n bat-production describe deployment/register-production
```

### Disable DfE Analytics

Previously `DfE Analytics` caused a exponential spike on system load, leading to the system becoming non-responsive, for a extended period of time, with the initial cause being a few days prior.

By setting the `send_data_to_big_query` to `false` it in turns set DfE Analytics’ `enable_analytics`.

This will disables DfE Analytics.

> A machine restart is required so either via a PR or via terminal `kubectl`.
> This stop all of `DfE Analytics`.

```yml
# config/settings.yml
# config/settings/production.yml
features:
  google:
    send_data_to_big_query: false
```

```sh
# set the ENV, the pods will automatically restart once the process has gone through
kubectl -n bat-production set env deployment/production SETTINGS__FEATURES__GOOGLE__SEND_DATA_TO_BIG_QUERY=false
```

### Removing Duplicate Trainees

The `trainee:remove_duplicates` task is used to remove duplicate trainees from the database based on email address. The task requires a CSV file with trainee IDs as input.

Here’s how to use it:

**Syntax:**

```
rake trainee:remove_duplicates <path_to_csv_file>
```

**Parameters:**

* `path_to_csv_file`: This should be replaced with the path to the CSV file that contains the trainee IDs. The CSV file should contain a header row with an “trainee_id” and an “email” field. See below:

```csv
trainee_id,email
123,duplicate@example.com
456,duplicate@example.com
789,duplicate@example.com
890,unique@example.com
```

**Example:**

Suppose you have a CSV file named `trainees.csv` in the root directory of your project. To run the Rake task, you would use:

```
bundle exec rake trainee:remove_duplicates\[trainees.csv\]
```

This command will:

1. Open the `trainees.csv` file.
2. Run through each row, using the “id” field to find the corresponding trainee in the database.
3. If found, it will find and discard any other trainee that has the same email address.
4. If not found, it will print a message stating that the trainee was not found.
5. Once the task finishes running through all rows in the CSV, it will print “Task completed.”

## Resolving Incorrect `provider_type` on Publish: Ensuring Trainees are Created on Register

**Steps to Take:**

1. **Correct the `provider_type` on Publish**
    * Once the provider type is corrected, the Apply applications will be imported, and new trainees will be created.
2. **Identify the `apply_id` on Register**
    * Retrieve the `apply_id` from the `ApplyApplication` table using the following query:

      ```ruby
      application_choice_ids = ApplyApplication.where(accredited_body_code: "2N2", recruitment_cycle_year: 2024, state: :non_importable_hei).pluck(:apply_id)
      ```

3. **Touch All Relevant `ApplicationChoice` Entries on Apply**

    * Touch the relevant `ApplicationChoice` records so that when Register calls the API endpoint with the `changed_since` parameter it will return the applications again:

      ```ruby
      ApplicationChoice.where(id: application_choice_ids).touch_all
      ```

4. **Delete Related `ApplyApplication` Entries on Register**

    * Remove the associated `ApplyApplication` records from the Register:

      ```ruby
      ApplyApplication.where(apply_id: application_choice_ids).delete_all
      ```

5. **Initiate Jobs on Register**
    * Trigger the following recurring tasks with Run now in Mission Control (`/system-admin/jobs`) to complete the process:
      * `import_applications_from_apply`
      * `create_trainees_from_apply`

Note: This process will import a fresh copy of the applicants’ details and use them to create new records. This ensures that the system realigns with its normal mode of operation, correcting any issues caused by previously imported, potentially stale data.

## Training partners

### Converting a provider into training partner

If a provider loses accreditation and needs to be converted into a training partner, do the following

* Find the ids of all providers that need to be converted
* run the following task including the apostrophes

```
bundle exec rails 'copy_providers_to_lead_partners:copy[<provider ids separated by spaces>, <provider type, eg hei or scitt>]'
```

This task should create the new training partner and associate the providers' users with the new training partner record.

### Creating a training partner from a school

Ensure that the schools data are up to date see docs/setup-development.md

There is UI that the support agent that can use, so no need for a dev.

1. Find the school in question, <https://www.register-trainee-teachers.service.gov.uk/system-admin/schools>
2. Change `Is a training partner?` from `No` to `Yes`
3. Confirm it
4. Verify it, <https://www.register-trainee-teachers.service.gov.uk/system-admin/training-partners>

### Adding a previous trainee for a former accredited provider

Given a training partner and the former accredited provider is the same.

```ruby

lead_partner = LeadPartner.find(1363)

lead_partner.name == lead_partner.provider.name && lead_partner.provider.accredited? == false

trainee = Trainee.new(provider: lead_partner.provider, state: :draft)
```

Create a `draft` trainee for `lead_partner.provider` and ask the support agent to liaise with the provider to ensure that the details are correct, and the dates are correct.

May need overseeing from `draft` to `awarded`.

## Maintenance mode

If we need to put the system into maintenance mode, we can do so by running the
`Set maintenance mode` Github action. This can be run on `production`,
`staging` or `qa`. Maintenance mode consists of a simple static page, the
source for which can be found in the main repository under `maintenance/html`.
