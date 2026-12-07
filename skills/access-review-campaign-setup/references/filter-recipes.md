# Filter recipes

Building blocks for `entity_relation_filter`. Replace every `<...>` with a value from
`filter_dimension_options`, never a guess. Integration values look like `<app>/<id>`: take them
from `field_name="integration"`. Combine blocks with `_and`, and
preview each version with `preview_campaign_filter`.

Each matching row is one access: who has it (`fromEntity`, usually an identity) and what it is
(`toEntity`, such as a role, group or resource). A person with three roles gets three reviews.

## Applications to review

```json
{"integration": {"_in": ["<app>/<id>", "<app>/<id>"]}}
```

For one campaign per application, use one id per campaign.

## Active accounts only

Statuses differ per integration, so give each integration its own allow-list. An integration that
reports no status for accounts gets a clause with no status condition, or the rule drops all its
access. The statuses listed for an integration can belong to other entities, such as
credentials, so check a sample: add `"entityType": {"_eq": "identity"}` to the `fromEntity`
part and preview.

```json
{"_or": [
  {"integration": {"_eq": "<integration A>"}, "fromEntity": {"status": {"_in": ["<active status>", "<active status>"]}}},
  {"integration": {"_eq": "<integration B>"}, "fromEntity": {"status": {"_in": ["<active status>"]}}},
  {"integration": {"_eq": "<integration without statuses>"}}
]}
```

## Leave out default or base-level access

The access everyone gets by default is usually one or two roles per application. Leave those out:

```json
{"_not": {"_or": [
  {"integration": {"_eq": "<integration A>"}, "toEntity": {"name": {"_in": ["<default role>"]}}},
  {"integration": {"_eq": "<integration B>"}, "permission": {"_in": ["<default permission>"]}}
]}}
```

Or keep only the roles the user calls elevated, for example in applications everyone has where
only admin and owner roles need review, while every other application keeps all its access:

```json
{"_or": [
  {"integration": {"_eq": "<integration A>"}, "toEntity": {"name": {"_in": ["<elevated role>", "<elevated role>"]}}},
  {"integration": {"_eq": "<integration B>"}, "toEntity": {"name": {"_in": ["<elevated role>"]}}},
  {"_not": {"integration": {"_in": ["<integration A>", "<integration B>"]}}}
]}
```

Find the role names with `search_text`, such as `"admin"` and `"owner"`, on `toEntity.name`.

## Leave out group memberships

The rows where the access itself is a group. Find the group's source type for the integration
with `field_name="toEntity.sourceType"`:

```json
{"_not": {"integration": {"_eq": "<app>/<id>"}, "toEntity": {"sourceType": {"_in": ["<group source type>"]}}}}
```

## Direct access only

Leaves out access a person holds only through a group or role (the app's "include nested
entities" turned off):

```json
{"_or": [{"connectionProviderName": {"_eq": ""}}, {"connectionProviderType": {"_eq": ""}}]}
```

## Leave out credentials

API keys, tokens and other credentials. The app's filter editor adds these two blocks:

```json
{"_not": {"fromEntity": {"entityType": {"_eq": "credential"}}}}
{"_not": {"toEntity": {"entityType": {"_eq": "credential"}}}}
```

## People or non-human identities

Values from `field_name="fromEntity.identityType"`:

```json
{"fromEntity": {"identityType": {"_eq": "<human or non-human value>"}}}
```

## Orphaned or unmapped accounts

Accounts not linked to any employee. Values from `field_name="fromEntity.mappingStatus"`:

```json
{"fromEntity": {"mappingStatus": {"_eq": "<unmapped value>"}}}
```

## Leave out a group of people

For example a sister company, an outsourcing vendor's staff, or contractors. There are three ways
to recognize them; most groups need more than one.

By their HR record, which only works for accounts linked to an employee
(values from `field_name="fromEntity.employee.department"` or `"fromEntity.employee.employmentType"`):

```json
{"_not": {"fromEntity": {"employee": {"department": {"_in": ["<department>"]}}}}}
```

By the account's own email, which works whether or not the account is linked:

```json
{"_not": {"fromEntity": {"email": {"_regex": "@<domain>$"}}}}
```

Escape dots in the domain (`example\\.com` inside JSON). To cover both the HR email and the
account email in one block:

```json
{"_not": {"fromEntity": {"_or": [
  {"email": {"_regex": "@<domain>$"}},
  {"employee": {"email": {"_regex": "@<domain>$"}}}
]}}}
```

By a list of account emails, for people whose accounts use the main company's addresses and
aren't linked or recognizable from HR data (from `field_name="fromEntity.email"`):

```json
{"_not": {"fromEntity": {"email": {"_in": ["<account email>", "<account email>"]}}}}
```

To see who an HR rule misses, preview the unlinked accounts (`fromEntity.mappingStatus`) with
the rest of the filter and show the user a sample.

## Putting it together

```json
{"_and": [
  {"integration": {"_in": ["<integration A>", "<integration B>"]}},
  {"_or": [ "...active accounts clauses..." ]},
  {"_not": { "...default roles..." }},
  {"_not": {"fromEntity": {"entityType": {"_eq": "credential"}}}},
  {"_not": {"toEntity": {"entityType": {"_eq": "credential"}}}}
]}
```
