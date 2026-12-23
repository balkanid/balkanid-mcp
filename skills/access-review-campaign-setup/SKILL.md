---
name: access-review-campaign-setup
description: Design and create a BalkanID access review (UAR) campaign as a draft. Builds its filter from live values or a saved filter, previews the review count and sets reviewers. Use for certifications.
license: Apache-2.0
compatibility: Needs the BalkanID MCP server connected with write scope, as a Risk Manager or Administrator.
metadata:
  role: riskmanager
  scope: write
---

# Access review campaign setup

The goal is a draft campaign whose filter, review count and reviewers the user has seen and agreed
to. Creating a draft sends nothing to anyone. Never launch a campaign in this workflow unless the
user asks for it in so many words (step 8).

Call `whoami()` first. Creating campaigns needs the Risk Manager or Administrator role.

## 1. Agree what the campaign is for

Ask only what the user hasn't already said:

- **Kind of review.** Manager review (each person's access, reviewed by their manager),
  application owner review (all access to an application, reviewed by its owner), privileged or
  elevated access only, orphaned or unmapped accounts, non-human identities, or a named population
  such as contractors.
- **Applications.** One campaign per application is the most common setup: each owner gets one
  campaign, and evidence is filed per application. One combined campaign suits a manager review.
- **Period, start and due date, and a name** that includes the period, such as
  "Okta 2027 Q1 access review", so campaigns from different periods can't be confused.
- **Reviewers and a backstop** for when the usual reviewer can't act (step 5).
- **A saved filter to start from.** Check
  `list_saved_filters(filter_type="ENTITY_RELATIONS", name="...")` first. If one fits, follow
  "Reusing a saved filter" below and skip step 3: that saves most of the work.
- **A previous campaign to start from.** Find it with `list_campaigns(page_size=100)` and read it
  with `get_campaign(campaign_id="...")`. Reuse its filter, reviewer precedence and description,
  and change the name and dates. Its description may record how its rules were defined (step 3).

### Reusing a saved filter

Saved filters of type `ENTITY_RELATIONS` are the ones the app's campaign editor offers, whether
saved there or here.

1. Preview it with `preview_campaign_filter(saved_filter_id="...")` and show the counts as in step 4.
   Access changes between campaigns, so preview it every time.
2. Check it for new values. A filter that keeps only listed values leaves out any value added
   since it was saved. Read it with `get_saved_filter(saved_filter_id="...")`,
   list the current values of each field it filters on for its integrations (step 3), and show the
   user only the values the filter doesn't mention. If they classify any, update it with
   `update_saved_filter(saved_filter_id="...", filter={...})`.
3. A filter saved in the app doesn't leave out credentials: the app's editor adds that exclusion
   separately. Ask whether they belong in this campaign.
4. Pass `saved_filter_id="..."` to `create_campaign` instead of the filter. The campaign keeps its
   own copy, so later changes to the saved filter don't change it. If the `review_count` it
   returns differs from the preview, the saved filter may have changed in between: tell the user
   and check the draft with `get_campaign` before going on.

## 2. Find the integrations

List the integrations as filters name them with
`filter_dimension_options(filter_type="ENTITY_RELATIONS", field_name="integration")`. Each
option's value (such as `google/<id>`) is what `integration` takes in a filter and what
`integration_id` takes in the calls below; its display is the name to match against the user's
words. Prefer `integration` to `app`, which must match the application id (such as `okta`) or
the display name exactly.

`list_integrations(status="")` shows each integration's owners, status and last sync, inactive
ones included. A campaign is a
snapshot of access when its reviews are built: point out any integration in the campaign that hasn't
synced recently or isn't active, and suggest syncing it first.

## 3. Turn each rule into a filter

Business rules such as "active accounts only", "no base access", "no groups" or "no contractors"
mean different values in every application. Never guess them. For each rule:

1. List the real values per integration, for example
   `filter_dimension_options(filter_type="ENTITY_RELATIONS", field_name="fromEntity.status", integration_id="<app>/<id>")`.
   Use `toEntity.name` or `permission` for roles, `toEntity.sourceType` for kinds of access such
   as groups, `fromEntity.identityType` and `fromEntity.mappingStatus` for who holds the access,
   and `fromEntity.employee.department` or `fromEntity.employee.employmentType` for who the
   account belongs to in HR data. Narrow long lists with `search_text`.
2. Show the values integration by integration and ask the user to classify them, for example
   which statuses count as active and which roles everyone gets by default.
3. Prefer keeping what qualifies (`_in` lists) over removing what doesn't. A value that appears
   later is then left out until someone classifies it, instead of slipping into the campaign.
4. Put the classification in the campaign's description, so the next campaign can reuse it.

Ask before assuming:

- **"No groups"** can mean leaving out the group memberships themselves, or leaving out access a
  person only has through a group. These are different filters.
- **Credentials** (API keys, tokens): the filter is applied as sent, so they are reviewed unless
  the filter leaves them out. The app's own filter editor leaves them out.
- **Leaving out a group of people** (a sister company, a vendor's staff, contractors): HR fields
  only match accounts linked to an employee. Preview the unlinked accounts with the rule to see
  who it misses, and cover them by the account's own email or a list of account emails.
- **Integrations without the field.** Some don't report a status for accounts at all (the
  statuses listed may belong to other entities, such as credentials); a status rule would drop
  all their access unless they get their own clause. Preview with and without the rule.

If a rule depends on data BalkanID doesn't hold, such as how a group membership was granted, say
so and offer the closest filter that can be built, named as an approximation.

Filter recipes are in [filter recipes](references/filter-recipes.md); fields, operators and gotchas
are in the [filter reference](references/filter-reference.md).

## 4. Preview, then adjust

Run `preview_campaign_filter(entity_relation_filter={...})` on every version of the filter. Each
matching access is one review, so the total is the campaign's size. Show the user:

- The total and the count per integration. Zero for an integration that should be in the campaign
  usually means a wrong value or name; recheck it with `filter_dimension_options`. Null isn't zero:
  the filter matches too much to count in time, so narrow it before creating the campaign.
- A few sample rows, so they can see what reviewers will get.
- Anything surprising: a count far above what they expect usually means a missing exclusion.

Repeat until the user agrees with the numbers. Very large campaigns (tens of thousands of reviews)
are slow for reviewers; suggest splitting by application or tightening the filter.

## 5. Reviewers

Without reviewer precedence, each review uses its integration's reviewer precedence, and failing
that the application owners or the risk manager. To set it on the campaign:

- Find the built-in groups with `list_reviewer_groups(computed_only=True)`: first-line manager
  for a manager review, application owner for an application owner review.
- For an application owner review, check each integration in the campaign has an owner in
  `list_integrations()`. Reviews of an integration without one have nobody to review them.
- Add a named fallback reviewer. People can't review their own access, and a manager or owner
  group can resolve to the very person under review. Get the employee id from
  `list_employees(email="...")`.
- Ask whether a level that nobody can fill should be skipped or held for someone to fix.

Level shapes and examples are in [reviewers and settings](references/reviewers-and-settings.md).

## 6. Settings

Agree on start and due dates, reminders and escalation. Ask about notifications every time:
reviewers and their managers get emails from the campaign, so a test campaign should have them
off. For a review repeated every period with the same filter, offer recurrence: the campaign then
repeats on schedule with no further setup. Add it only on a yes.

## 7. Confirm and create

Read back the name, dates, the filter in plain words with the count per integration, reviewers and
settings. On a yes, create the draft:

`create_campaign(name="...", start_date="...", end_date="...", entity_relation_filter={...}, description="...", reviewer_precedence=[...], notifications_enabled=False)`

From a saved filter, pass `saved_filter_id="..."` instead of `entity_relation_filter`. For one
campaign per application, confirm the full list first, then make one call per campaign.

The reviews are built in the background. Call `get_campaign(campaign_id="...")` until
`processingStatus` is null. A `FAILED_` value comes with `processingError`: report it, and fix the
draft with `update_campaign(campaign_id="...", entity_relation_filter={...})`.

Then tell the user:

- The campaign is a draft and nothing has been sent.
- What can only be set in the app: a campaign policy, reassigning terminated reviewers to their
  manager, automatic reassignment after escalation, the timezone, and reviewer insight escalation.
- To change the filter later, use `update_campaign`. The app's filter editor may not be able to
  show every filter built here.

If the filter was built in this session, offer to save it so the next campaign can start from it:
`create_saved_filter(name="...", filter_type="ENTITY_RELATIONS", filter={...})`, with a name that
says what it covers, such as "Okta active accounts, no base roles". A saved filter has no
description, so the value classification stays in the campaign's description.

## 8. Launching (only when asked)

When the user asks to launch, check whether an integration synced since the draft was built. If
one did, offer to rebuild the draft first with
`update_campaign(campaign_id="...", rebuild_reviews=True)`, and say that a rebuild undoes any
reviewer reassignments made on the draft. After a rebuild, wait for `get_campaign` to settle.

Then name the campaign, its current review count and its reviewers, and get a yes. Launch with
`update_campaign(campaign_id="...", start=True)`.

## Don't

- Launch, or pass `start`, without an explicit request.
- Guess application names, ids, statuses or role names.
- Create a campaign from a filter the user hasn't seen counted.
- Count a campaign by paging through its reviews; use the totals from `preview_campaign_filter`
  and `get_campaign`.
- Change or delete a saved filter without the user's yes.
- Change integration reviewer settings, owners or tenant settings from this workflow.
