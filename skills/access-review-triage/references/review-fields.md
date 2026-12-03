# Review item fields

What `list_campaign_access_reviews` returns for each item in `reviews`, and how to use it in triage.

| Field | Meaning | Triage use |
| --- | --- | --- |
| `id` | Review ID | Pass in `review_ids` to act on it |
| `status` | `PENDING`, `OVERDUE`, `WAITING_FOR_INFO`, `APPROVED`, ... | Only act on open items |
| `type` | What the review decides on | Context only |
| `campaign` | `id`, `name`, `description`, `status` | Group by campaign |
| `employee` | Employee linked to the identity: `fullName`, `email`, `title`, `department` | Missing employee: orphan or shared account, look closer |
| `identity` | Account in the connected system: `handle`, `email`, `identityType` | Shows which account holds the access |
| `app`, `integration` | Application and integration instance the access lives in | Group by app |
| `entityName`, `entityType` | The access under review, such as a role, group or resource | The thing being kept or removed |
| `parentEntityName`, `parentEntityType` | What that access hangs off, such as a parent role | Explains nested or inherited access |
| `entityInsights`, `parentEntityInsights` | Names of risk insights BalkanID computed for the entity | Surface them; a reason to look closer, not an automatic rejection |
| `reviewers` | Who the item is assigned to | Use for `current_reviewer_id` when delegating |
| `lastActioningReviewer` | Last reviewer who acted on it | Context for multi-level reviews |

`entityMetadata` and `parentEntityMetadata` carry source-system details. Show them only when the user asks.
