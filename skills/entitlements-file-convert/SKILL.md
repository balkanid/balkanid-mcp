---
name: entitlements-file-convert
description: Convert an app's user and access export (CSV, Excel, PDF) into BalkanID's entitlements CSV, using a profile of its columns and the app's own access model.
license: Apache-2.0
compatibility: Needs code execution to read and convert the file. Web search helps but is optional. Admins only, like uploads.
metadata:
  role: admin
  scope: write
---

# Convert an app's access file to BalkanID's columns

This skill only builds the file. Uploading it, and checking that BalkanID synced all of it, is the
`entitlements-file-upload` skill's job.

You decide the mapping from a profile of the whole file; code does the conversion for every row.
Never retype data by hand, and never paste the whole file into the conversation.

## 1. Profile the whole file

A handful of rows misses what breaks a conversion: "Never" in a date column on row 4,000, a second
separator in role cells, a type value that shows up once. Profile every row with code instead; the
profile stays the same size however long the file is.

- Get the file into a table with code. Check the encoding (a byte order mark, UTF-16) and the
  separator (comma, tab, semicolon) before reading: a ".csv" export can be UTF-16 and tab-separated.
  Excel: the sheet that lists accounts (ask which if several do). Skip blank padding rows, read a
  cell missing from the sheet as blank, and check each column's number format: dates arrive as
  serial numbers and true/false as 1/0. PDF: extract the table; if rows don't come out whole and in
  order, ask for a CSV or Excel export instead.
- Print the row count and the first five rows whole, to see how columns relate on one row.
- For each column, print:
  - filled and blank counts, and the number of distinct values;
  - the ten most common values, and up to five that appear only once or twice;
  - value shapes with counts: each value with digits turned into `9` and letters into `a`, so
    `2024-01-31`, `31/01/2024` and `Never` show as `9999-99-99`, `99/99/9999` and `aaaaa`;
  - how many cells hold a separator (`;`, `|`, `,`, a line break), with two examples.
- Cap every list so the profile fits on a few screens.
- From the profile, note what each column holds: account id, name, email, status, role, group,
  permission, date, project or workspace, or something else.

## 2. Understand the app's access model

Before mapping, find out how the app grants access. This decides which values are roles or groups
(`connection`), which are objects (`resource`), and what the top level is (`Project`).

- If you can search the web, read the app's own docs on users, roles and permissions, and on the
  export or report the file came from: they often define each exported column. Answer:
  - What can be granted to an account: roles, groups, permission sets, licences, or objects such as
    projects or repositories?
  - Do grants sit inside a higher level (organization, workspace, account, site)?
  - Which user field is stable: an id, a username or an email?
  - What do this export's columns and values mean, such as a status or a permission level?
- Search by the app's name and export or report name only; never put values from the file in a
  query.
- No search, or an in-house app with no public docs: use what you know about the app, the column
  names and the profile, and ask the user what you still can't tell.
- The file decides what exists. Use the model to name and type what's in it, never to add accesses
  the file doesn't show. List what you assumed about the app so the user can correct it.

## 3. Decide the mapping

Read [references/entitlements-columns.md](references/entitlements-columns.md) first: it says how
BalkanID reads each column and row. Then map every column by meaning, not by header name:

- One row per account per access. A cell listing several roles ("Admin; Viewer") becomes one row
  per role, once each even if the cell repeats one. Split only on a separator no value contains:
  each piece should also appear alone or be a name the app uses. A matching id column ("r1; r2")
  splits the same way and pairs up in order.
- An account with no access keeps one row with the four "Has Access To" columns blank. A file with
  no access column at all is an accounts-only file: every row like that.
- Entity Type is `identity` for every account, human or not.
- Entity Source Type is `user` for every person, whatever the app calls them; anything else makes
  BalkanID treat the account as non-human. Service accounts, bots and API keys get their own word
  (`service_account`, `bot`), and so do shared mailboxes and test or built-in accounts (`admin`,
  `guest`). With no flag in the file, judge from the id, name and email, and list the accounts you
  marked. The app's kind of user (employee, contractor, guest) goes in Entity User Type, only when
  the file says so.
- Entity Source ID is the account's stable id in the app (user id, else username, else email),
  written as the app writes it. Each id keeps one name and the same details on every row. A row
  with no id falls back down that list; list it. A file with only names uses the name, and says
  that two people with one name become one account.
- Entity Name is the person's full name, Entity Email their work email, and First and Last Name
  when the app has them: BalkanID links accounts to employees with these. A blank or placeholder
  name ("undefined") becomes the email or id; list those. Non-human accounts keep any address in an
  extra column (`Mailbox`), not Entity Email, and no person's name.
- Rename extra columns that collide with what BalkanID reads (`Email`, `Status`, `Name`,
  `Last Activity`; see "Extra columns").
- Entity Status keeps the app's own states (`staged`, `locked`, `deprovisioned`), one spelling per
  state, except that accounts that can sign in are `active`: some BalkanID dashboard counts look
  for that word. A true/false flag such as `Enabled` becomes words (`active`, `disabled`). No status
  in the file: leave it blank, which BalkanID counts as active, and give only accounts the file
  shows can't sign in a word of their own.
- Permission Value is `true` or `false`: only `false`, `f` or `0` deny, so `no` or `deny` would
  read as allowed.
- Has Access To Entity Type is `connection` for a role, group, permission set or licence tier,
  `resource` for an object in the app. Source types use the app's own words (`role`, `group`,
  `license`). A tier that means no access (`Unlicensed`) is a no-access row, not an access.
- An access id must not equal any account's id: BalkanID links the access to that account instead
  (a role `admin` and an account `admin`). Give such an access a different id (`role:admin`) and
  keep its name.
- A role held on an object ("Admin on account X"): the object is the `resource` and the role its
  Permission Name, with Permission Value `true`. Project would split the person into one account
  per object.
- Flags such as "Is Admin" stay as extra columns; don't turn them into accesses. Details of one
  grant (direct or through a group) have no column: extra columns are account details, and the
  last row wins. Leave them out and say so.
- If the export says what each role grants, add the role's own rows (see "What a role grants").
- The app's higher level (workspace, organization) goes in Project, on every row or none.
- Dates become `YYYY-MM-DD` or `YYYY-MM-DD HH:MM:SS`, converted from the app's own order: BalkanID
  reads `03/04/2025` month first. Excel serial numbers count days from 1899-12-30, and relative
  dates ("3 days ago") count back from the report's own date. Text that isn't a date ("Never")
  becomes blank, or BalkanID skips the row and removes the account.
- Extra columns (Department, Manager) can stay. Leave out passwords, secrets and tokens.

## 4. Convert the whole file with code

- Write the mapping as a script and run it on every row. Write the output with a CSV library,
  comma-separated, so cells with commas or line breaks are quoted.
- Then profile the output the same way, and check with code, not by eye:
  - rows in and out, accounts, distinct accesses;
  - distinct values of each type, status and permission column;
  - values your date rules blanked or couldn't read;
  - blank or duplicate account ids, repeated accesses, and rows where a split gave unequal counts;
  - access ids that equal an account id;
  - the counts the `entitlements-file-upload` skill checks after the sync: accounts, direct
    accesses, inherited accesses and accounts with no access (its step 2).
- Anything you didn't expect means the mapping is wrong: fix the script and run it again. Stop and
  ask about rows you can't convert.

## 5. Show the user

- The mapping (BalkanID column ← file column or fixed value), and what you assumed about the app's
  access model.
- The counts from step 4 and the first five converted rows.
- Everything changed or dropped: split cells, blanked dates, left-out columns, rows not converted.

Keep the original file. To load the result, use the `entitlements-file-upload` skill, or upload the
CSV in the BalkanID app if it's over 3 MB.

## Don't

- Don't map from the first rows alone, or convert by retyping rows.
- Don't guess an id column, or invent values beyond the fallbacks above; ask.
- Don't send file contents to web search.
