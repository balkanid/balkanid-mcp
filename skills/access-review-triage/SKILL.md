---
name: access-review-triage
description: Triage a BalkanID access review (UAR) campaign. Lists pending review items, then approves, rejects or delegates them. Use for access reviews, certifications and campaign review queues.
license: Apache-2.0
compatibility: Needs the BalkanID MCP server connected, with write scope to act on reviews.
---

# Access review triage

Work through pending access review items with the user, then apply the decisions they confirm.
The user decides; you prepare the queue, point out what needs a closer look, and execute.

## 1. Check who is reviewing

Call `whoami()`. Note the email and roles.

- **reviewer**: sees and acts only on reviews assigned to them.
- **riskmanager** or **admin**: can also list campaigns and look at another reviewer's queue.

If the write tools are missing, the connection has no write scope. Say so and stop after step 4.

## 2. Find the campaign

- Risk manager or admin, campaign named: `list_campaigns(page_size=100)` and match on name.
  If it isn't on the first page, pass `page_info.endCursor` as `page_after`.
- Reviewer: skip this step. Step 3 without `campaign_id` returns every item assigned to them;
  group by `campaign.name`. Keep only items with a `campaign`; the others come from access
  requests.
- Risk manager or admin, no campaign named: pass `reviewer_email` (their own, or the reviewer
  they are helping) in step 3 instead of `campaign_id`. One of the two is required.

## 3. Load the queue

Call `list_campaign_access_reviews(campaign_id="...", status="PENDING", page_size=100)`, then
again with `status="OVERDUE"`. Pass `pagination.end_cursor` as `page_after` while
`pagination.has_next_page` is true. Risk managers and admins can add `reviewer_email` to narrow
a campaign to one reviewer's queue.

Other open statuses (such as WAITING_FOR_INFO) come from
`filter_dimension_options(filter_type="REVIEWS", field_name="status")`. Don't guess them.

## 4. Triage

Show a compact table, grouped by app and then by entity: employee, identity, entity under
review, insights. Put first the items that need a closer look:

- no linked employee, or an employee who looks terminated or has moved team;
- privileged-sounding or admin entities;
- any `entityInsights` or `parentEntityInsights`.

Suggest a decision per group with a one-line reason, then ask the user to confirm or change it.
[references/review-fields.md](references/review-fields.md) explains each field.

## 5. Act on confirmed items only

Repeat the exact review IDs and decision back, get an explicit yes, then call one tool per
decision:

- `approve_reviews(review_ids=[...], reason="...")`
- `reject_reviews(review_ids=[...], reason="...")`
- `delegate_reviews(review_ids=[...], assign_to_employee_email="...", current_reviewer_id="...", reason="...")`

For `delegate_reviews`, `current_reviewer_id` is the email of the reviewer the items sit with
now: the caller's own email from `whoami()` when delegating their own items. Always pass a
`reason`; it goes into the audit trail.

Decisions can still change until the campaign is completed. Then denied access is removed,
ticketed or sent to its owners as a notification, depending on how the tenant is set up
([review statuses](https://docs.balkan.id/user-access-reviews/access-review-management/tracking-campaigns-and-performing-access-reviews/understanding-review-statuses)).
Make sure the user knows that before rejecting.

## 6. Report

From each response, report the succeeded count, then every skipped or failed item with its
reason, and any items "not found or not assigned to you". If the response has `event_ids`
(more than 100 items), the work is running in the background: list the queue again to confirm.
Finish by showing what is still pending.

## Don't

- Approve or reject anything the user hasn't confirmed item by item or group by group.
- Use `approve_request(...)` or `reject_request(...)` here. Those act on access requests, not
  campaign reviews.
- Invent review IDs, emails or status values.
