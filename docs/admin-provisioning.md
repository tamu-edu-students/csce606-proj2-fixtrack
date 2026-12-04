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

## Production Deployment

FixTrack is deployed at
[fixtrack-9806d998500d.herokuapp.com](https://fixtrack-9806d998500d.herokuapp.com/).
The Heroku app uses Heroku Postgres and automatically deploys changes from the
repository's `main` branch. The release process runs migrations and seeds the
initial Admin only when one does not already exist. Bootstrap values are
managed through Heroku Config Vars; keep the initial password private.

After signing in at `/users/sign_in`, open **Company Users** to create the
needed Manager account(s).
