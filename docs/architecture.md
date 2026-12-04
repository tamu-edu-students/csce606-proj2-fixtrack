# Architecture

FixTrack is a server-rendered Ruby on Rails application for managing equipment
and its maintenance workflow. It uses one Rails application for authentication,
authorization, business rules, HTML views, and database access; it does not have
a separate frontend application or public JSON API.

## System Context

```mermaid
flowchart LR
  People["Admins, managers, technicians, reporters"] --> Browser["Web browser"]
  Browser -->|"HTTPS / HTML forms"| Rails["FixTrack Rails application"]
  Rails --> DevDB["SQLite\n(development and tests)"]
  Rails --> ProdDB["PostgreSQL\n(production via DATABASE_URL)"]
  Browser -. "CSS and icons" .-> CDN["Bootstrap and Bootstrap Icons CDN"]
```

Within the Rails application:

```mermaid
flowchart TB
  Request["HTTP request"] --> Routes["Rails routes"]
  Routes --> Controllers["Controllers"]
  Controllers --> Auth["Devise authentication"]
  Controllers --> Policies["Pundit authorization policies"]
  Controllers --> Models["Active Record models and domain rules"]
  Models --> DB["Relational database"]
  Controllers --> Views["ERB views"]
  Views --> Response["HTML response"]
```

## Domain and Database Schema

The diagram reflects the relationships in `db/schema.rb`. Users have one role
and belong to a company. A maintenance ticket belongs to equipment and a
reporter; its technician assignment is optional. Repair records and review
events keep work and verification history attached to the ticket.

```mermaid
erDiagram
  COMPANY ||--o{ USER : has
  EQUIPMENT ||--o{ MAINTENANCE_TICKET : has
  USER ||--o{ MAINTENANCE_TICKET : reports
  USER o|--o{ MAINTENANCE_TICKET : "is assigned"
  MAINTENANCE_TICKET ||--o{ REPAIR_RECORD : has
  USER ||--o{ REPAIR_RECORD : records
  MAINTENANCE_TICKET ||--o{ TICKET_REVIEW_EVENT : records
  USER ||--o{ TICKET_REVIEW_EVENT : performs
  EQUIPMENT ||--o{ PREVENTIVE_MAINTENANCE_SCHEDULE : schedules

  COMPANY {
    string name
  }
  USER {
    string name
    string email
    string role
    integer company_id
  }
  EQUIPMENT {
    string name
    string asset_identifier
    string location
    string status
  }
  MAINTENANCE_TICKET {
    string title
    string priority
    string status
    integer equipment_id
    integer reporter_id
    integer assigned_technician_id
  }
  REPAIR_RECORD {
    string title
    text description
    integer maintenance_ticket_id
    integer technician_id
  }
  TICKET_REVIEW_EVENT {
    string event_type
    string previous_status
    string new_status
    text reason
    integer actor_id
  }
  PREVENTIVE_MAINTENANCE_SCHEDULE {
    string task
    date due_date
    integer equipment_id
  }
```

## Ticket Workflow

The workflow is role- and state-dependent. This is the common path; rejected
reports may be resubmitted, and managers can reassign work while assignment is
allowed.

```mermaid
stateDiagram-v2
  [*] --> Submitted
  Submitted --> Assigned: manager assigns technician
  Submitted --> Rejected: manager rejects
  Rejected --> Submitted: reporter resubmits
  Assigned --> InProgress: technician starts work or records repair
  Assigned --> Submitted: manager unassigns before repair
  InProgress --> ReadyForVerification: technician submits repair
  ReadyForVerification --> Closed: reporter verifies
  ReadyForVerification --> InProgress: reporter reopens with reason
  Closed --> InProgress: reporter reopens with reason
```

Ticket review actions are recorded in `ticket_review_events`. A manager in the
reporter's company may use the review override, which requires a reason.

## Frameworks and Design Patterns

- **Ruby 4.0.10 and Rails 8.1.4:** the framework and runtime versions are
  recorded in `.ruby-version`, `Gemfile`, and `Gemfile.lock`.
- **Model–View–Controller (MVC):** Rails routes dispatch requests to
  controllers, models hold associations and validations, and ERB templates
  render HTML.
- **Active Record:** relational records and associations represent companies,
  users, equipment, tickets, repair records, review events, and schedules.
- **Devise and Pundit:** Devise handles sign-in and sessions; Pundit policy
  objects enforce server-side authorization.
- **Server-rendered forms and pages:** standard Rails routes and HTML forms
  keep the client simple and support the core workflows without a JavaScript
  framework.
- **SQLite and PostgreSQL:** SQLite is configured for development and tests;
  production connects to PostgreSQL through `DATABASE_URL`.
- **Propshaft and Import Maps:** assets are served without a JavaScript
  bundling step. Bootstrap 5 and Bootstrap Icons are loaded from their CDNs.

## Major Design Choices

| Choice | Rationale | Trade-off |
| --- | --- | --- |
| One Rails application rather than a separate API and frontend | Keeps deployment and feature integration straightforward for this project; authorization and workflow logic stay close to the data. | UI and backend scale/deploy together; the browser depends on the Rails app for rendered pages. |
| Server-rendered HTML with small, optional JavaScript | Most tasks are forms, lists, and detail pages; native HTML controls reduce client-side state and complexity. | Rich client interactions are limited without additional JavaScript. |
| Relational data with explicit associations and foreign keys | Equipment, reports, assignments, repairs, and reviews must stay connected and queryable as history. | Schema changes require migrations and coordinated updates. |
| Separate role policies and model workflow rules | Server-side policy checks prevent UI visibility from being the only authorization boundary; model rules validate shared state. | New actions need coordinated policy, controller, and test updates. |
| SQLite locally and PostgreSQL in production | SQLite keeps local/test setup lightweight while production uses a managed relational database. | Database-specific behavior should be checked against PostgreSQL before release. |

## Deployment Shape

Production runs on Heroku with PostgreSQL provided through `DATABASE_URL`. The
Heroku app is connected to this GitHub repository and configured to deploy
`main` automatically. The Procfile release step runs migrations and seeds the
initial Admin.
