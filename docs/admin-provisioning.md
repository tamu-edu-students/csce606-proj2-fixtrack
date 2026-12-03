# Admin bootstrap and user provisioning

Self-registration is disabled. User accounts are created by an Admin or, for
Technician and Reporter roles, by a Manager in their own company.

## Bootstrap the first Admin

Before the first `bin/rails db:seed`, provide a unique Admin email and a strong
password through environment variables. Do not commit credentials:

```sh
FIXTRACK_ADMIN_EMAIL=admin@example.com \
FIXTRACK_ADMIN_PASSWORD='use-a-unique-secret' \
FIXTRACK_ADMIN_COMPANY='FixTrack' \
FIXTRACK_ADMIN_NAME='FixTrack Administrator' \
bin/rails db:seed
```

`FIXTRACK_ADMIN_COMPANY` and `FIXTRACK_ADMIN_NAME` are optional. Seeding is
idempotent: if an Admin already exists, it will not reset that account's
password. If the configured email already belongs to a non-Admin account, the
seed stops with an error; choose an unused email instead.

## Provision users

Sign in as an Admin or Manager and open **Company Users**. Admins can create
Admin, Manager, Technician, and Reporter accounts and change a user's role.
Managers can create only Technicians and Reporters. Role authorization is
enforced on the server, not just by the form.

The final Admin cannot be demoted or deleted. User deletion is not currently
exposed in the application.

## Heroku first deployment

Use Heroku Postgres for production; the local SQLite database is not suitable
for a Heroku dyno's ephemeral filesystem. Vite asset compilation also requires
the Heroku Node.js buildpack to run before the Ruby buildpack. The `app.json`
buildpack list configures this order for newly created apps. For an existing
Heroku app, add Node.js at index 1 and verify Ruby remains after it:

```sh
heroku buildpacks:add heroku/nodejs --index 1 --app YOUR_APP_NAME
heroku buildpacks --app YOUR_APP_NAME
```

The `package.json` Node.js engine pins builds to the Node 26 release line.
Before the first deploy:

1. Attach Heroku Postgres to the app so `DATABASE_URL` is configured.
2. In the app's **Settings → Config Vars**, set `FIXTRACK_ADMIN_EMAIL` and
   `FIXTRACK_ADMIN_PASSWORD` to the initial Admin's email and a strong,
   unique password. Do not put the password in source control.
3. Deploy the application. The Procfile release process runs migrations and
   seeds the database. On a new database, seeding creates one Admin and its
   company from those config vars. Existing Admins are not recreated and their
   passwords are not changed.
4. Sign in at `/users/sign_in`, open **Company Users**, and create the needed
   Manager account(s).

`FIXTRACK_ADMIN_COMPANY` and `FIXTRACK_ADMIN_NAME` remain optional and default
to `FixTrack` and `FixTrack Administrator`. Keep the initial password private
and use a strong, unique password.
