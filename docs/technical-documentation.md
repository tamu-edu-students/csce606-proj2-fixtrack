# Technical Documentation

This guide covers a fresh clone, local development, tests, and the current
production deployment. Do not commit credentials or production secrets.

## Requirements

- Git
- Ruby **4.0.10** (see [.ruby-version](../.ruby-version))
- Bundler **4.0.21** (see `Gemfile.lock`)
- SQLite for local development and tests
The application uses Rails Import Maps and has no tracked `package.json`; there
is no JavaScript bundling step.

## From a Fresh Clone to a Local Application

Clone the repository (or your fork), then install gems and prepare the local
database:

```sh
git clone https://github.com/tamu-edu-students/csce606-proj2-fixtrack.git
cd csce606-proj2-fixtrack
bundle install
bin/rails db:prepare
```

Start the development server:

```sh
bin/dev
```

Open the local URL printed by the server. `bin/dev` starts the Rails server
through Foreman.

Self-registration is disabled. To create the initial local Admin, set a unique
email and password for the seed command:

```sh
FIXTRACK_ADMIN_EMAIL=admin@example.com \
FIXTRACK_ADMIN_PASSWORD='replace-with-a-unique-secret' \
bin/rails db:seed
```

`FIXTRACK_ADMIN_COMPANY` and `FIXTRACK_ADMIN_NAME` are optional. Seeding is
idempotent: if an Admin already exists, it will not reset that account's
password. See [Admin provisioning](admin-provisioning.md) for role and account
rules.

## Tests and Quality Checks

Run the relevant checks before merging or deploying:

```sh
bundle exec rspec
bundle exec cucumber
bin/rubocop
bin/brakeman
bin/bundler-audit
bin/importmap audit
```

The user-migration compatibility check uses temporary databases:

```sh
bundle exec ruby script/check_user_migrations.rb
```

## Database and Migration Notes

Local development and test databases use SQLite. Production uses PostgreSQL
through `DATABASE_URL`; the Heroku Postgres add-on supplies this setting.

The `Procfile` release command runs `bin/rails db:migrate` and
`bin/rails db:seed`. Seeds require `FIXTRACK_ADMIN_EMAIL` and
`FIXTRACK_ADMIN_PASSWORD` only when there is not already an Admin.

### User-field migration compatibility

The company and role fields belong to `AddCompanyToUsers` and `AddRoleToUsers`,
respectively. The initial Devise migration must not also create them. The later
migrations accept those fields when already present in a database created with
the older Devise migration, preserving existing accounts, password hashes,
company assignments, and role values.

`AddRoleToUsers` removes the old database default and permits null values to
match the committed schema; the User model still validates roles and assigns
Reporter to new users without an explicit role. Company membership remains
optional after `AllowUsersWithoutCompany`.

If setup previously stopped at a duplicate `company_id` or `role` field, update
to the repaired migration files and rerun `bundle exec rails db:migrate` for the
affected environment. Do not delete the database or manually mark migrations
complete. Already-completed migrations are not rerun by this repair.

## Production Deployment

FixTrack is deployed at [fixtrack-9806d998500d.herokuapp.com](https://fixtrack-9806d998500d.herokuapp.com/).
The Heroku app uses PostgreSQL and is connected to this repository with
automatic deployments from `main`. The latest observed release was v12 from
commit `83d562f9` on December 4, 2026. At verification, both `/` and `/up`
returned HTTP 200.

The Heroku web process runs Puma. Its release process runs database migrations
and seeds the initial Admin when no Admin exists.

## Architecture and User Documentation

- [Architecture and diagrams](architecture.md)
- [End-user guide](user-guide.md)
- [Testing strategy](testing-strategy.md)
