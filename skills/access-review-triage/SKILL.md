---
name: access-review-triage
description: Work through a BalkanID access review (UAR) queue. Loads open items, flags the risky ones, and approves, rejects or delegates what the user confirms. Use for review queues and certifications.
license: Apache-2.0
compatibility: Needs the BalkanID MCP server connected, with write scope to act on reviews.
metadata:
  role: reviewer
  scope: write
---

# Access review triage

The user makes every decision. Get the whole queue in front of them, point out what deserves a
closer look, and apply what they confirm.

## 1. Load the whole queue

- Call `whoami()` for the user's email and role.
- Reviewer: call `list_campaign_access_reviews` without `campaign_id`. It returns everything
  assigned to them across campaigns. Drop items with no `campaign`: those are access request
  reviews, not campaign reviews. If the user named a campaign, keep only its items.
- Risk Manager or Administrator: find the campaign with `list_campaigns` and pass its
  `campaign_id`. Add `reviewer_email` to see one reviewer's queue. Without a campaign, pass
  `reviewer_email`; the tool needs one of the two.
- Open items are `PENDING`, `OVERDUE`, `WAITING_FOR_INFO` and `OVERDUE_WAITING_FOR_INFO`. The
  `status` filter takes one value, so fetch each with `page_size=100`, following
  `pagination.end_cursor` until `pagination.has_next_page` is false. `list_campaigns` pages with
  `page_info.endCursor` instead.

## 2. Triage

Group items by app, then by the access under review (`entityName`). Most queues are the same
role held by many people, so decide per group rather than per row.

Put these groups first and say why:

- Items with no `employee`: orphaned, shared or service accounts.
- Items with `entityInsights` or `parentEntityInsights`: risks BalkanID has already found. Name
  them.
- Admin or write access held by someone whose `title` or `department` doesn't obviously need it.

Suggest one decision per group and say in a line why. That note is for the user, not the audit
trail. Split off any item whose flags differ from the rest of its group. Don't suggest rejecting
on a hunch: if the data doesn't show a problem, say what needs checking and offer to delegate the
items to someone who knows, such as the person's manager.

## 3. Act on what the user confirms

Read back the review IDs, the decision and, for a delegation, who receives the items. Get a yes,
then call:

- `approve_reviews(review_ids, reason)`
- `reject_reviews(review_ids, reason)`
- `delegate_reviews(review_ids, assign_to_employee_email, current_reviewer_id, reason)`.
  `current_reviewer_id` is the email of the reviewer to replace, from the item's `reviewers`
  and usually the user's own, so make one call per current reviewer. A Reviewer can only name
  themselves.

`reason` goes into the audit trail as the reviewer's own words. Pass the user's own reason exactly
as given, else omit it or ask. Never pass your triage note or write one for them.

Before the first rejection, tell the user what it leads to. Decisions can change until the
campaign is completed. After that, rejected access is removed, ticketed or sent to its owner,
depending on the tenant's setup
([review statuses](https://docs.balkan.id/user-access-reviews/access-review-management/tracking-campaigns-and-performing-access-reviews/understanding-review-statuses)).

Don't use `approve_request` or `reject_request` here. They act on access requests, not campaign
reviews.

## 4. Report

For each call, give the number that succeeded, then every skipped or failed item with its reason,
including "not found, not started, or not assigned to you". Calls on more than 100 items finish
in the background: the response has `event_ids` instead of per-item results, and no tool reports
when they are done. List the queue again and report items still open as possibly still
processing, not as failed. End with what is still open.
