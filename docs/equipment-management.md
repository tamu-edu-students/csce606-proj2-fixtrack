# Equipment Management

This feature is implemented. For end-user steps, see the
[FixTrack User Guide](user-guide.md#find-equipment-and-its-history); for the
data model, see [Architecture](architecture.md#domain-and-database-schema).

## Current Behavior

- Authenticated users can list, search, and view equipment.
- Managers can create, edit, and remove equipment.
- Search matches equipment name or asset identifier.
- Asset identifiers are required and unique; name, location, and status are
  also required.
- Equipment statuses are **Available**, **Under Maintenance**, and **Out of
  Service**.
- Details include optional description, manufacture date, and specifications.
- Equipment pages show open, closed, and rejected ticket history and associated
  repair records.
- Managers can create one-time preventive-maintenance schedules with a future
  due date. Schedules do not recur automatically.
- Equipment removal is restricted when related tickets or schedules exist;
  history is not cascaded away.

## Related Implementation

Authorization is enforced by `EquipmentPolicy` and
`PreventiveMaintenanceSchedulePolicy`. Equipment and schedule validations are
defined in their Active Record models. See the architecture and user guide for
the current behavior.
