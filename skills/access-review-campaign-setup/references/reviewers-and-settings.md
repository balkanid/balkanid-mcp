# Reviewers and settings

## How reviewers are chosen

A review uses the first of these that applies:

1. A campaign policy clause that matches it (policies are attached in the app).
2. The campaign's reviewer precedence.
3. The integration's reviewer precedence.
4. The default: the application owners, or the risk manager.

Reviewer precedence is a list of levels. A review goes through them in order and is approved when
the last level approves; a rejection at any level ends it.

```json
[{
  "level": 1,
  "required": 1,
  "reviewers": [{"kind": "GROUP", "id": "<group id>"}],
  "fallthrough": false,
  "fallback": [{"kind": "EMPLOYEE", "id": "<employee id>"}]
}]
```

- `reviewers`: groups from `list_reviewer_groups` or employees from `list_employees`.
- `required`: approvals needed at the level (1 to 99).
- `fallback`: named employees added when the level's reviewers can't meet `required`.
- `fallthrough: true`: skip the level when nobody can act, instead of using the fallback.

## Common setups

- **Manager review**: one level, the first-line manager group, with a named fallback for people
  with no manager in the HR system.
- **Application owner review**: one level, the application owner group, with a named fallback.
  Check every integration in the campaign has an owner.
- **Two-step review**: level 1 the manager, level 2 the application owner or a named approver.
  Keep `fallthrough` false on a level that must not be skipped.

## Who can't review

- Nobody reviews their own access. A manager or owner group can resolve to the person under
  review, which is why a fallback matters.
- Terminated employees, and employees whose account is suspended or deprovisioned, can't act.
- When a level can't be filled, the tenant's Strict Approver Quotas setting decides whether the
  review goes ahead with fewer reviewers or is held as Invalid until someone reassigns it. Only
  Risk Managers and Administrators see Invalid reviews.

## Settings

- Dates: ISO 8601, `YYYY-MM-DDTHH:MM:SSZ`, or `YYYY-MM-DD` for midnight UTC.
- `reminder_schedule`: `{"type": "DAILY" | "EVERY_N_DAYS" | "WEEKLY" | "DAYS_BEFORE_DUE", "value": n}`,
  with `reminder_enabled=True`. Only reviewers with pending reviews are reminded.
- `escalation_config`: `{"type": "DAYS_AFTER_LAUNCH" | "DAYS_BEFORE_DUE" | "DAYS_AFTER_DUE", "value": n}`.
  Escalations notify the reviewer and their manager.
- `notifications_enabled`: the campaign's own notifications switch. Reviewers' and the tenant's
  notification preferences still apply.
- `recurrence`: an RFC 5545 rule such as `RRULE:FREQ=MONTHLY;INTERVAL=3`. A month without the
  start's day is skipped; add `BYMONTHDAY=-1` to run on the last day instead. Each occurrence
  keeps the original name, so check names once it recurs.
- `question_set_id`: an attestation set the reviewer answers on every decision, if the tenant
  uses them. It can't be swapped once the campaign starts.

## Only in the app

Campaign policy, reassigning terminated reviewers to their manager, automatic reassignment after
escalation, timezone, and reviewer insight escalation.
