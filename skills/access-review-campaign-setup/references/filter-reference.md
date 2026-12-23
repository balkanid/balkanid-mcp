# Filter reference

`entity_relation_filter` is the public API's `EntityRelationFilterInput`, the filter behind the
`entityRelations` query. `preview_campaign_filter` and the campaign use the same filter, so the
preview count is the campaign's review count.

## Fields

Access-level fields:

- `integration`: the integration as `<app>/<id>`, listed by
  `filter_dimension_options(filter_type="ENTITY_RELATIONS", field_name="integration")`.
  Prefer it to `app`.
- `app`: the application id, such as `okta`, which matches every integration of that application,
  or an integration's display name. `_eq`, `_in` and `_regex` are case-sensitive, so `Okta` matches
  only an integration named `Okta`; `_containing` and `_containingIn` ignore case.
- `permission`: the permission or privilege the access grants.
- `connectionProviderName`, `connectionProviderType`: the group or role the access comes
  through; empty for direct access.

`fromEntity` (who holds the access) and `toEntity` (what the access is) take:

- `name`, `email`, `status`, `entityType` (identity, connection, resource, credential),
  `sourceType` (the application's own kind, such as a group or a role), `integration`.
- On `fromEntity` only: `identityType` (people or non-human) and `mappingStatus` (linked to an
  employee or not).
- On `fromEntity` only: `employee`, the employee the account is linked to, with the HR fields
  `email`, `fullName`, `title`, `department`, `team`, `employmentType`, `employmentStatus` and
  `managerId`. An account that isn't linked to an employee never matches an `employee` condition,
  so `_not` on one keeps every unlinked account.

List any field's values with
`filter_dimension_options(filter_type="ENTITY_RELATIONS", field_name="<field>", integration_id="<app>/<id>")`.
For `fromEntity` and `toEntity` fields, prefix the field, as in `fromEntity.status`, and
`fromEntity.employee.department` for HR fields. Pass `search_text` to narrow a long list, such as
`search_text="admin"` to find admin roles among `toEntity.name` values.

## Operators

- `_eq` (one value), `_in` (a list), `_regex`, `_containing`, `_containingIn`.
- Id fields take only `_eq` or `_in`, and exactly one of them: `integration` (at the top level
  and on `fromEntity` / `toEntity`) and `fromEntity.employee.managerId`. To match every
  integration of one application, use `app` with the application id, such as `okta`. Then pass
  those integrations as `integration_ids` to `preview_campaign_filter` to get the count per
  integration.
- There is no not-equal and no not-in. Negate with `_not`.
- Fields in one object must all match (AND). Use `_or: [...]` for alternatives and
  `_and: [...]` to combine blocks. `_and`, `_or` and `_not` work at every level, including inside
  `fromEntity` and `toEntity`.

## Gotchas

- Values aren't checked against your data. A misspelled status, role or name is accepted and
  quietly matches nothing, which is why every filter gets a preview.
- Statuses are stored in lowercase. The tools lowercase `status` values for you; take them from
  `filter_dimension_options` anyway.
- The status list for an integration covers every kind of entity in it, not only accounts. An
  integration can report statuses for credentials but none for accounts.
- `entityType` values are `identity`, `connection`, `resource` and `credential`; the options
  list may not show `credential`.
- `toEntity.name` lists every name in an integration, such as people and passwords as well as
  roles. Search it, and check each value's kind with `toEntity.sourceType` on a preview sample.
- HR field values (`fromEntity.employee.*`) are listed for all employees, not only those with
  access in the integration, and `fromEntity.employee.email` isn't listed at all: match its
  domain with `_regex` instead.
- A filter with no condition would cover every access in the tenant; the tools refuse it.
  They also refuse a filter that matches nothing, since that campaign would fail.
- The filter is applied exactly as sent. The app's filter editor adds credential exclusions to the
  filters it builds, so its preview can be lower than an API-built campaign with the same filter.
