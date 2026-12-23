---
name: entitlements-file-upload
description: Upload a user and access file to a BalkanID custom application, then check that BalkanID synced every account and access in it.
license: Apache-2.0
compatibility: Needs the BalkanID MCP server connected with write scope, as an Administrator. Code execution makes the check exact.
metadata:
  role: admin
  scope: write
---

# Upload an app's access file and verify the sync

An upload replaces everything BalkanID has for the application: accounts left out of the file and
access left out of the file are removed. The user approves before anything is sent, and you check
afterwards that BalkanID holds exactly what the file says.

The file must already be in BalkanID's entitlements columns. If it isn't (an export straight from
the app, Excel, PDF), convert it first with the `entitlements-file-convert` skill.

## 1. Find the application

- Call `list_integrations(name="<app name>", status="")` and pick the custom application the user
  means. Confirm the name and id with them if more than one matches.
- If none matches, offer to create it: `create_integration(name="<app name>", owner_id="<employee
  id>")`, with the owner's id from `list_employees`. Get the user's yes on the name and owner
  first. A new one has no `lastSyncAt` until its first sync finishes.
- Note its `lastSyncAt`; you will use it to see the sync finish.

## 2. Work out what BalkanID should hold

From the file, with code:

- Accounts: distinct Entity Source ID values on rows whose Entity Type is `identity` (role grant
  rows are not accounts). With Project, BalkanID stores them as `<id>|<project>`, so build them that
  way.
- For each account: Entity Name, Entity Email, Entity Source Type, Entity Status, and whether it is
  human (source type `user`) or non-human (anything else).
- Direct accesses: distinct sets of account id, Has Access To Source ID and permission name (lower
  case; blank is `member` when the source type is exactly `group`, `access` otherwise), from account
  rows that have access.
- Inherited accesses: when the file has role rows (Entity Type `connection` with access to a
  `resource`), each account holding that role also gets each of its resources, once per role and
  resource however many permission names the role has on it.
- Accounts with no access: accounts that end up with no access, including rows whose Has Access To
  Name and Source ID are blank or only spaces.

## 3. Show the user and get a yes

- Rows, accounts, accesses and accounts with no access, from step 2.
- If you converted the file, the conversion summary too.

Say plainly that the upload replaces the application's current accounts and access. Upload only
after the user says yes.

## 4. Upload and wait for the sync

- Call `upload_entitlements_file(integration_id="<id>", file_content="<csv>",
  file_name="<original name>")`. It refuses a file missing a required column.
- The upload starts the sync on its own. Don't call `sync_integration`.
- After a few minutes call `list_integrations(integration_id="<id>", status="")`. A `lastSyncAt`
  newer than the one from step 1 means the sync finished; until then, wait and check again.
- Don't upload again until that sync has finished. A second upload waits for the running sync,
  and the first sync's `lastSyncAt` would look like the second one finishing.

## 5. Verify what BalkanID synced

Compare BalkanID with step 2: by count always, and record by record when the size allows. Compare
with code, feeding it the ids and fields from each page, not by reading the pages.

- Counts first:
  - `list_identities(integration="<id>", page_size=1)`: `total_count` must equal the accounts.
  - `list_entity_relations(integration="<id>", from_type="identity", page_size=1)`: `total_count`
    must equal direct accesses, plus inherited accesses, plus accounts with no access. Each account
    with no access has one relation to a resource named No Access, source id `no_access`.
  - When `hasSoftTotal` is true the count is an estimate, and when `total_count` is null it couldn't
    be counted in time (not zero); rely on the record check below. If that check is only a sample,
    tell the user the number of accesses could not be verified.
  - The same call with `to_type="connection"`, `"resource"` and `"identity"` splits the total:
    accesses to roles and groups, accesses to resources plus No Access, and accesses that went to
    an account because an access id equals an account id (must be 0).
  - `list_identities(integration="<id>", identity_type="NON_HUMAN", page_size=1)`: `total_count`
    must equal the non-human accounts.
  - `identityStatus` can come back empty even when the status was stored, so check statuses by
    count: for each status in the file, `list_identities(integration="<id>",
    identity_status="<status, lower case>", page_size=1)` gives `total_count`.
- Record by record only when your host keeps tool results out of the conversation (saves them where
  your code reads them), or when accounts and accesses together are under about 150. A page of 100
  is about 35k tokens for accounts and 50k for accesses. Otherwise check a sample: list the
  non-human accounts with `identity_type="NON_HUMAN"` (their email is blank when the conversion
  moved it to an extra column), look up ten other accounts with `email=` or `fullname=`, and say
  the check was by count and sample.
- Record by record, `page_size=100`, following `page_after` to the last page:
  - Accounts from `list_identities(integration="<id>", page_size=100)`: match `sourceId` to the
    account id, then compare `fullName`, `email` and `sourceType` with the file, `identityType`
    (`HUMAN` or `NON_HUMAN`) with what you expected, and `identityStatus` when it has a value.
  - Accesses from `list_entity_relations(integration="<id>", from_type="identity", page_size=100)`:
    the pair is `fromEntity.sourceId` and `toEntity.sourceId`. The permission name isn't returned,
    so a direct pair repeats once per permission name the file gives it; an inherited pair
    appears once per role. `toEntity.entityType` is `connection` or `resource`; `identity` means
    an access id equals an account id and the access went to that account. Inherited ones have
    `connectionProviderId` set; direct ones and No Access have it empty.
- Not mismatches: `handle` is Entity Username, or Entity Name when there is none; `lastAccess`
  keeps only the date of Entity LastLoginTime; blank file values come back empty; `sourceType` is
  lower case; a file where no account has any access gets no No Access relations at all, so its
  relation count is 0.
- Mismatches worth raising even when counts match: people showing `NON_HUMAN` (their source type
  isn't `user`), and an account whose name differs from the file (the file gave its id two names).

## 6. Report

- Synced: the counts from step 5 against step 2.
- Missing from BalkanID, extra in BalkanID, and fields that differ, with up to ten examples each.
- Likely causes for what's missing:
  - a date BalkanID couldn't read, or a required value missing, skips the whole row;
  - a row with only one of Has Access To Name and Source ID, or a blank type column, is skipped;
  - a row with the wrong number of cells stops reading there, and everything after it is dropped;
  - rows giving one account the same access id and permission name keep only one.

If anything is missing or wrong, fix the file and ask the user before uploading again: the next
upload replaces this one.

## Don't

- Don't upload before the user has seen step 3 and said yes.
- Don't upload a partial file to "test": everything not in it is removed.
- Don't report the upload as done until step 5 has run.
- Don't retry an upload that timed out until `lastSyncAt` shows it didn't arrive and the user agrees.
- Large files: the tool takes the file inline, up to 3 MB. If your host can't send that much in one
  call, tell the user to upload the file in the app; steps 1, 2, 4 and 5 still apply.
