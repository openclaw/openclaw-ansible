# Installer guidelines

This collection provisions Debian and Ubuntu hosts. Bare-metal macOS is disabled.
Keep the one-command bootstrap, standalone playbooks and collection entrypoints working.

## Runtime and ownership

- Follow [the role task order](docs/architecture.md#ansible-task-order).
  Install Docker before configuring its daemon and firewall. Keep
  `docker-security.yml` inside `docker-linux.yml` to remove legacy Docker
  group access without disturbing other supplementary groups.
- Run system tasks as root. Use task-level `become_user` for checkout,
  package installation, builds and CLI checks. Preserve this separation
  when the installer itself runs as root.
- Onboarding owns the Gateway configuration and systemd user service.
  See [architecture](docs/architecture.md) for paths and ownership.
  Protect the service user's state and configuration directories with mode
  0700. Keep sudo permissions scoped and validate the generated policy.
- Keep fail2ban and unattended security upgrades enabled. Protect tasks
  handling authentication keys with `no_log: true`.

## Docker and firewall

- Keep Docker's iptables integration enabled. Docker-published ports can
  bypass UFW. The DOCKER-USER rules in `/etc/ufw/after.rules` must use the
  detected external interface. Preserve SSH access while changing rules.
- Bind published ports to loopback using `127.0.0.1:HOST_PORT:CONTAINER_PORT`.
  The Gateway runs on the host. Docker is available for sandbox workloads.
- Use non-root container users, application health checks and multi-stage
  builds where appropriate. Use Docker Compose V2 and omit the obsolete
  Compose file version field. If adding Compose tasks, use
  `community.docker.docker_compose_v2` and declare its collection.

## Changes and verification

Use fully qualified module names, loops for repeated tasks and variables
for configurable paths and ports. Keep templates simple and document
security decisions. Keep collection dependencies in sync in `requirements.yml`
and `galaxy.yml`.

Omit explanatory source comments. Use clear task and variable names, and test
important invariants such as rendered settings and idempotency. Put design
rationale in contributor documentation.

During comment cleanup, preserve legal notices, shebangs, required compiler,
build, lint, type and coverage directives, and wording required by a verified
external contract. Keep generated and vendored files, template output and
fixture data intact. Remove trailing spaces and redundant blank lines left by
deleted comments.

Run the [lint and syntax checks](tests/README.md#lint-and-syntax-checks).
On a disposable Linux test host, check the playbook in dry-run mode before
applying it. Run the Docker harness to verify installation, service-account
ownership, upgrades and idempotency.

```bash
ansible-playbook playbook.yml --syntax-check
ansible-playbook playbook.yml --check
bash tests/run-tests.sh
```

The Docker harness skips kernel and systemd operations. For a full
installation use a disposable VM and the [installation guide](docs/installation.md).
After onboarding, complete [security verification](docs/security.md#verification),
including the external checks. For firewall changes, run the separate
[route test](tests/README.md#ci-test-mode) and update the security guide.
Changes to `daemon.json.j2` notify the Docker restart handler. Verify container
networking and DOCKER-USER isolation again after restart.

Keep documentation concise. Update the changelog for user-facing changes,
preserve semantic versioning and follow [the release procedure](RELEASING.md)
for authorized releases. Keep **Allow edits from maintainers** enabled on PRs.

## Support

- [Installation, setup and usage](https://community.openclaw.ai/)
- [OpenClaw bugs](https://github.com/openclaw/openclaw/issues)
- [Installer bugs](https://github.com/openclaw/openclaw-ansible/issues)
