# Testing Strategy

FixTrack uses RSpec for focused application tests and Cucumber for user-facing
acceptance scenarios. Run the full suites locally before merging or releasing.

## Test Levels

- **RSpec:** model, policy, controller, query, request, helper, and view
  behavior.
- **Cucumber:** user workflows expressed as feature scenarios, including
  authentication, equipment, tickets, and preventive maintenance.
- **Static checks:** RuboCop for Ruby style; Brakeman, Bundler Audit, and
  Importmap Audit for security-related checks.

## Local Verification

```sh
bundle exec rspec
bundle exec cucumber
bin/rubocop
bin/brakeman
bin/bundler-audit
bin/importmap audit
```

For a focused Cucumber run, pass a feature file, for example:

```sh
bundle exec cucumber features/preventive_maintenance.feature
```

## GitHub Actions

The workflow in `.github/workflows/ci.yml` runs for pull requests and pushes to
`main`. It currently runs:

- Preventive-maintenance model, policy, and request specs, plus that feature's
  Cucumber scenarios.
- Manager ticket-queue policy, query, controller, and helper specs.
- Brakeman, Bundler Audit, Importmap Audit, and RuboCop.

The workflow runs focused test groups rather than the complete RSpec and
Cucumber suites. Run both complete suites before release.

## Coverage

The course project target is at least 90% coverage for acceptance tests, unit
tests, and the combined suite. Treat these as targets, not verified results:
report coverage only from the generated SimpleCov output for the run being
reported.
