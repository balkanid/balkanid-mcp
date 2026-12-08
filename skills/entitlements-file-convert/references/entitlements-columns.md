# How BalkanID reads an entitlements file

What BalkanID does with each column and row. Most conversion mistakes come from a rule here, not
from a wrong column match.

## The file

- CSV in UTF-8, comma-separated, header on the first line. Other encodings (UTF-16, Latin-1) break
  the header match and the file fails. A UTF-8 byte order mark is fine as long as the first column
  is Entity Name or Project, unquoted.
- Header names are matched ignoring case, and `_` matches a space. Nothing else is forgiven: inner
  spacing and the ` - ` in the Has Access To names must be exact. Columns can be in any order. Don't
  repeat a header: only the last of two same-named columns is read.
- Quoting is strict. Write the file with a CSV library so a cell holding a comma, a quote or a line
  break is quoted and each `"` inside it doubled. A `"` inside an unquoted cell is an error.
- A row with a different number of cells than the header, or a quote error, stops reading at that
  line. Usually the file then fails and nothing changes; but if an earlier row was skipped (below),
  the rows read so far are applied and everything after the bad line is removed. Check every row's
  cell count before uploading.
- Spaces at either end of a cell, and any `"` or `'` at either end of its value, are dropped.
- Leave a blank cell empty: a cell of spaces counts as filled for a required column but is read as
  blank.
- A file with a header and no data rows fails.

## What one upload changes

- It replaces the application's data. For each entity type the file uses (identity, connection,
  resource, credential, in either type column), entities left out are removed. Resources are always
  replaced, and all relations are replaced.
- A row with a required value missing, or a date that can't be read, is skipped and the rest is
  applied. Because the upload replaces, the account and access on that row are removed unless
  another row carries them.
- A missing required column fails the whole file. So does a Permission Name column without a
  Permission Value column. A row with a Permission Name but a blank Permission Value is skipped.

## Columns

| Column | Need | Meaning |
| --- | --- | --- |
| Entity Name | Required | The account's display name, shown as its name (or the role's name, on a role's grant row). First and Last Name are never combined into it. |
| Entity Type | Required | `identity` for accounts; `connection`, `resource` or `credential` otherwise. Not validated: a typo becomes a new entity type. |
| Entity Source Type | Required | What the account is. See [Human and non-human accounts](#human-and-non-human-accounts). |
| Entity Source ID | Required | The account's stable id in the app. |
| Entity - Has Access To Name | Required column | Name of the role, group, permission or object. Blank when the account has no access. |
| Entity - Has Access To Source ID | Required column | Its id in the app; the name again when there is no id. Blank when no access. |
| Entity - Has Access To Entity Type | Required column | `connection` for a role, group or permission set; `resource` for an object in the app. |
| Entity - Has Access To Source Type | Required column | What the app calls it: `role`, `group`, `permission_set`, `license`, `repository`. |
| Entity - Has Access To Permission Name | Optional | Level of the access, such as `read` or `admin`. Stored lower case. Blank means `member` when the source type is exactly `group`, `access` otherwise. |
| Entity - Has Access To Permission Value | Needed with Permission Name | Only `false`, `f` or `0` (any case) is an explicit deny. Anything else, including `no` and `deny`, means allowed. |
| Project | Optional | Top level the access sits in (organization, account, workspace, site). |
| Entity Username | Optional | Login name, shown as the account's handle. Without it the handle is Entity Name. |
| Entity Email | Optional | Work email. Links the account to an employee; see [Linking accounts to employees](#linking-accounts-to-employees). |
| Entity Status | Optional | See [Status](#status). |
| Entity First Name, Entity Last Name | Optional | Name parts, used to link the account to an employee. |
| Entity LastLoginTime | Optional | Last sign-in, a date. Shown, date only, as the account's last access, which dormant-account counts use. |
| Entity LastPasswordChangedTime, Entity Creation Date, Entity Last Locked Out, Entity Last Updated | Optional | Dates. |
| Entity MfaEnabled | Optional | `true` or `false`, kept as a detail. |
| Entity User Type | Optional | The app's own user kind (`employee`, `contractor`, `guest`), kept as a detail. |
| Entity Auth Provider, Entity Location, Entity Application Group, Entity Created By, Entity Instances, Entity Prime Brokers, Entity Is User Locked Out, Entity Last Failed Password, Entity Last Updated By User | Optional | Kept as details, as named. |

A row with both Has Access To Name and Has Access To Source ID blank lists an account with no
access: only the four required Entity columns need values. Every other row needs all eight; a row
with only one of the two, or with a blank type column, is skipped, account included.

## Human and non-human accounts

BalkanID decides this from Entity Source Type: `user` (any case) is a human account, and **every
other value is non-human**. This is the account type BalkanID shows.

- Every person's account is `user`, whatever the app calls it. Writing `employee`, `member`,
  `human`, `person` or `staff` here turns people into non-human accounts.
- Service accounts, bots, API keys and integrations get their own word: `service_account`, `bot`,
  `api_key`, `integration`, or what the app calls them.
- The app's own kind of user (employee, contractor, guest) goes in Entity User Type.
- An extra column named exactly `Is Non Human Identity` or `Is Service Account` set to `true` or `1`
  also marks an account non-human (`yes` doesn't). Map an app's machine-account flag to the source
  type instead when you can.

## Linking accounts to employees

BalkanID links each account to an employee from the HR system. A link set by hand in BalkanID always
wins; otherwise it tries, in order:

1. Entity Email against the employee's work email, ignoring case. Other employee emails aren't used.
2. Entity First Name and Entity Last Name against the employee's first and last name.
3. An extra column `Name`, `Full Name` or `Display Name` against the employee's full name, when
   exactly one employee matches.
4. Looser matches of Entity Name, the email's local part and the username against employee names
   and emails, when exactly one employee matches.

- Put the work email the HR system has, not a personal or alias address. If the app only has
  aliases, keep them and say so to the user: those accounts may not link.
- Fill First and Last Name when the app has them; they rescue accounts whose email differs.
- Marking an account non-human does not stop this. Never put a person's email or name on a service
  account, or BalkanID can link it to that person: give it its own name, and put the owner in an
  extra column such as `Owner Email`.

## Status

Entity Status is the app's own status, stored in lower case, and reviewers filter on it. Keep the
app's states (`staged`, `invited`, `pending`, `locked`, `deprovisioned`, ...) rather than mapping
them onto a smaller set, with one exception: write the state of accounts that can sign in as
`active`.

- Some of BalkanID's dashboard counts look for that word: they count an account as active only when
  its status is `active` or blank (a few also accept `provisioned`). An app's `Enabled` or
  `Active User` would count those accounts as not active there.
- Keep one spelling per state: `Active` and `active` are the same, but `Active` and `Enabled` for the
  same state are two values.
- If the app has only a flag such as `Enabled`, turn it into words (`active`, `disabled`) instead of
  `true` and `false`.

## Accounts and accesses

- Give an id the same name on every row, for accounts and for accesses alike. With `Cara Diaz` on
  one row and `Cara D` on another, BalkanID keeps one of the two names, and which one can change
  between syncs.
- An account's details all come from its last row: each row replaces the details of the rows before
  it. Repeat the same details (email, status, dates) on every row of the account.
- An access is the account id, the access id and the permission name (lower case, after the
  default) together. Rows that match on all three collapse into one, and the last row wins even if
  its Permission Value differs. Give each distinct access its own id.
- When `Project` is set, BalkanID adds it to both ids as `<id>|<project>`, role grant rows included.
  Use it on every row or none.
- Don't name an access `No Access` or give it the id `no_access`: BalkanID uses both for accounts
  without access, and leaves accesses named `No Access` out of some views.

## What a role grants

If the export also says what each role or group gives access to, add one row per grant with the
role as the entity:

| Entity Name | Entity Type | Entity Source Type | Entity Source ID | Has Access To Name | Has Access To Source ID | Has Access To Entity Type | Has Access To Source Type |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Admin | connection | role | r-admin | Billing DB | res-db | resource | database |

BalkanID then gives every account holding that role the resource too, through the role, so a
reviewer sees what the role actually opens.

- The account rows must give the role as Has Access To Entity Type `connection`, and the grant rows
  must use Entity Type `connection` and Has Access To Entity Type `resource`. The role is matched by
  its source id; any source type (`role`, `group`) works.
- Only one level is followed: a group inside a group is not expanded.
- Accounts get each resource once per role, with only one of the role's permission names on it:
  a role with `view` and `withdraw` on one account passes on just one of them.
- A role's own details don't survive: account rows that name it rewrite it with only its name and
  types.

## Dates

- Write `YYYY-MM-DD` or `YYYY-MM-DD HH:MM:SS`. A time without a zone is read as UTC; for another
  zone write a numeric offset (`2025-03-04T09:15:00+05:30`), never an abbreviation like `EST` or
  `IST`, which can be misread. BalkanID stores dates as UTC.
- BalkanID reads dates **month first**. A day-first `03/04/2025` (3 April) is read as 4 March
  without an error, and `13/04/2025` is an error. Always convert from the app's own format.
- Unix timestamps in seconds or milliseconds are read; Excel serial numbers (`45720`) are an error.
- Blank, `NA`, `N/A`, `null`, `none`, `nil`, `-`, `--`, `#N/A`, `not available` and similar
  placeholders (any case) mean no date. Any other text ("Never", "Unknown") is an error that skips
  the whole row: blank it.
- Besides the date columns above, BalkanID reads an extra column as a date when its name:
  - starts or ends with the word `date` (`Hire Date`, `Date Joined`), or is `Date`;
  - contains `timestamp` or `datetime`;
  - ends in `time` and mentions login, password, created, updated, locked, expired or activity;
  - or is `Last Updated` or `Last Locked Out`.

  "Ends in `time`" is literal: `Password Lifetime` is a date column, and a number in it skips the
  row. Convert those values, rename the column, or leave it out.

## Extra columns

Any other column is kept as a detail of the account and of its access on that row, named in
camelCase (`Cost Center` becomes `costCenter`; only spaces split words, so `Cost-Center` stays
`cost-center`). Blank cells are left out. Keep columns that help a reviewer (Department, Manager,
Title), and leave out passwords, secrets, tokens and anything personal the review doesn't need.

Some extra names collide with what BalkanID already reads; rename them (`App Email`, `App Status`):

- `Email`, `Status`, `Username`, `First Name`, `Last Name` and `Last Login Time` land on the same key
  as the Entity column, and which value wins is random.
- `Last Activity` overrides Entity LastLoginTime as the account's last access, and isn't checked as a
  date.
- `Name`, `Full Name` and `Display Name` are used to link employees (above).
- `App` and `Entity - Has Access To Connection Type` are ignored.
