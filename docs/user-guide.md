# FixTrack User Guide

FixTrack keeps equipment details, problem reports, technician work, and repair
history together. This guide describes the implemented workflows.

## Accounts and Roles

There is no public sign-up page. Ask an Admin or Manager in your company to
create your account, then sign in at `/users/sign_in`.

| Role | Main capabilities |
| --- | --- |
| Admin | Create company users and assign roles; manage ticket assignments and priorities. |
| Manager | Manage equipment and preventive-maintenance schedules; review tickets, set priority, assign technicians, and perform review overrides for the company. |
| Technician | View assigned active work, update repair progress, and create or maintain repair records for assigned tickets. |
| Reporter | Report equipment problems, follow submitted tickets, and verify or reopen completed repairs. |

The navigation bar provides links to **Maintenance Tickets**, **Equipment**,
and **Report a problem**. Additional links appear for roles that can use those
features.

## Find Equipment and Its History

1. Select **Equipment**.
2. Search by equipment name or asset identifier, or browse the equipment list.
3. Select an equipment name to view its location, status, description,
   manufacture date, specifications, open tickets, and repair history.
4. Use **Preventive maintenance** to see scheduled tasks and due dates.

Managers can select **Add equipment** to create a record or **Edit equipment**
to change one. Required fields are name, asset identifier, location, and status;
asset identifiers must be unique. Available equipment statuses are **Available**,
**Under Maintenance**, and **Out of Service**.

Managers can schedule a preventive-maintenance task from the equipment page.
Each schedule is a task with one future due date; schedules do not automatically
repeat. Equipment with linked tickets or schedules cannot be removed.

## Report an Equipment Problem

1. Select **Report a problem** or use **Report a problem for this equipment**
   from an equipment page.
2. Choose the equipment, enter a problem title and description, and select a
   priority (**Low**, **Medium**, or **High**).
3. Select **Submit Problem Report**.

The report is created in **Submitted** status and associated with your account.
On the equipment page, check the open-ticket list before reporting a possible
duplicate; urgent reports can still be submitted.

## Manage and Complete a Ticket

### Manager or Admin

1. Open **Ticket queue** or **Maintenance Tickets** and choose a ticket.
2. Review the report and equipment details. Update its priority if needed.
3. Assign an eligible Technician. Assigning a submitted ticket moves it to
   **Assigned**.
4. Monitor the ticket and its repair records until it is ready for verification.

Managers can assign and set priorities; Admins can also manage assignments and
priorities. Only Managers manage equipment and preventive-maintenance schedules.

### Technician

1. Open **Maintenance Tickets** and select an assigned ticket.
2. Update the status as work progresses.
3. Add a repair title and notes to document work. Adding a repair record moves
   the ticket into **In Progress**.
4. When the repair is ready for the Reporter to check, set the status to
   **Ready for Verification**.

Technicians can edit or delete their repair records only while the ticket is
**Assigned** or **In Progress**.

### Reporter

1. Open your ticket from **Maintenance Tickets** to follow its status and repair
   details.
2. When it is **Ready for Verification**, choose **Verify and Close Ticket** if
   the problem is fixed.
3. If more work is needed, choose **Reopen Ticket** and provide a reason. The
   ticket returns to **In Progress**.

You can also resubmit a rejected report. Closing an unrepaired ticket requires
an explicit confirmation and cannot be undone through the normal workflow.
Where applicable, a Manager in your company can review or reopen a ticket with
a required reason.

## Troubleshooting

| Issue | What to do |
| --- | --- |
| You cannot sign in | Confirm the account was created for you and use the registered email address. Ask your Admin or Manager to check the account. |
| You do not see a ticket | The list is role-specific: Reporters see their reports, and Technicians see assigned active tickets. Ask a Manager to check the assignment. |
| An action is unavailable or forbidden | Confirm that your account has the role required for the action. |
| Equipment removal is rejected | Check that the equipment has no linked tickets or preventive-maintenance schedules. |
| A form shows validation errors | Correct the fields identified in the message and submit again. |
