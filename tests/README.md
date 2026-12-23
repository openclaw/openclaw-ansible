# Docker CI Test Harness

This directory contains a Docker-based CI test harness for the Ansible playbook. It validates convergence, correctness, and idempotency by running the playbook inside an Ubuntu 24.04 container.

The Lint workflow runs this harness in its Installer Integration job on pushes and pull requests, alongside lint, syntax, and Docker-group security checks.

## Quick Start

```bash
# Run all tests
bash tests/run-tests.sh

# Or specify a distro (currently only ubuntu2404 available)
bash tests/run-tests.sh ubuntu2404
```

## Test Structure

The test harness runs three sequential tests:

Before provisioning, `run-playbook-output.sh` checks the public wrapper's onboarding
instructions and verifies that a failed playbook preserves its exit status without
printing a success message. It also rejects completion messages for dry runs,
help, version, syntax and listing commands. Its Ansible and sudo commands are stubbed.

The container runs the installer with `ANSIBLE_INJECT_FACT_VARS=false`.
Before applying the role it runs a real `--check` and verifies that no account,
home directory or Node.js executable was created. It checks the recovery
message for missing APT indexes and previews a restored home without an account.

1. **Convergence**: Runs `run-playbook.sh` as root with `ci_test=true` to verify the public entrypoint completes without errors
2. **Verification**: Runs `verify.yml` to assert the system is in the expected state
3. **Idempotency**: Runs the playbook a second time and verifies `changed=0`

Between verification and idempotency, `installer-user.sh` exercises root invocation
through the local-source, installed-collection, and bootstrap entrypoints. Collection
acquisition is stubbed and playbook selection is redirected to `installer-user.yml`,
which uses real Ansible and sudo to assert that system tasks run as root and
service tasks run as an unprivileged account. It also checks extra-variable argument
forwarding. Run this test only as root in a disposable Linux container or VM.

`development-upgrade.sh` then runs the production development tasks with real Git
and pnpm against a small local project. It starts with a root-owned checkout and
build output, verifies the build runs as `openclaw`, and checks that a private
local file and an external symlink target retain their contents and permissions.

`nodejs-security-upgrade.yml` restores affected Node 22.23.3 and native pnpm 12.14.0,
reapplies the production runtime tasks, and requires their security patches.
Run it only as root in a disposable Linux environment using NodeSource 22.x:
`ansible-playbook tests/nodejs-security-upgrade.yml`. It deliberately downgrades the test
runtimes before checking the upgrade and requires internet access.

## Files

- `Dockerfile.ubuntu2404` - Ubuntu 24.04 container with Ansible pre-installed
- `entrypoint.sh` - Test execution script (convergence → verification → idempotency)
- `verify.yml` - Post-convergence assertions (user exists, packages installed, directories created, etc.)
- `run-tests.sh` - Local test runner script
- `install-ansible-version.sh` - Drive `install.sh` with a mocked `ansible-playbook` and require ansible-core 2.14+

## CI Test Mode

The separate Firewall Default Route job runs `sudo env "PATH=$PATH" bash
tests/default-route-interface.sh` on a disposable Linux runner with Ansible,
iproute2, iptables, and curl. It uses an isolated network namespace to execute the production route
parser, interface validation, sysfs lookup, and UFW rule renderer against gateway,
gateway-less, underscore-prefixed, and multipath routes. Every case reapplies with
zero changes; a missing route must fail before writing isolation rules. A real
HTTP server in a separate namespace verifies that the generated DOCKER-USER rules
block new forwarded connections from an external client while host-local requests
still succeed. It leaves the host's routes and UFW files untouched.

The `ci_test` variable skips tasks that require:
- Docker-in-Docker (Docker CE installation)
- Kernel access (UFW/iptables firewall)
- systemd services (loginctl, daemon installation)

Everything else runs normally: package installation, user creation, Node.js/pnpm setup, OpenClaw installation from npm, directory structure, config file rendering, etc. The harness requires internet access.

## Hosted VPN Tests

The GitHub Actions workflow also runs two destructive integration playbooks on
fresh `ubuntu-24.04` hosted runners. Do not run these on a persistent host:

- `vpn-provider-transition.yml` installs both real VPN clients, exercises both
  provider-switch directions, verifies service and UFW convergence, preserves
  unconfigured existing providers, renders self-hosted manual guidance, rejects
  ready and stopped-client management endpoint drift (including self-hosted to
  Cloud), exercises fresh-install and credential paths in check mode, and
  repeats reconciliation for idempotency. The next step runs
  `vpn-ssh-sudo-env.yml` with `SSH_CONNECTION` set on the playbook process.
  That play requires sudo to clear the variable, then checks that
  reconciliation still keeps Tailscale when the session address is on
  `tailscale0`.
- `tailscale-operator-boundary.yml` uses a real Tailscale daemon and the
  production sudoers template to prove grant, revocation, preservation of a
  different operator, stopped-daemon reconciliation, explicit migration from
  legacy wildcard sudo access, rejection of a sudo-based authority restore,
  and revocation before a replacement provider fails validation.

Neither test enrolls the runner in a private network or requires credentials.

## What Gets Tested

| Component | Tested? | Notes |
|-----------|---------|-------|
| System packages (35+) | ✅ Yes | Full apt install |
| User creation + config | ✅ Yes | User, .bashrc, sudoers, SSH dir |
| Journal sudo scope | ✅ Yes | `tests/sudoers-scope.yml` verifies real Linux sudo authorization for allowed log commands and denies additional units/files |
| Node.js + pnpm | ✅ Yes | Full install + version check |
| Directory structure | ✅ Yes | All .openclaw/* dirs with perms |
| Git global config | ✅ Yes | Aliases, default branch |
| Vim config | ✅ Yes | Template rendering |
| Docker CE install | ❌ No | Needs Docker-in-Docker |
| UFW / iptables | ⚠️ Partial | Hosted VPN tests verify the Tailscale rule; Docker-chain tests still need kernel access |
| fail2ban / systemd | ❌ No | Needs running systemd |
| Tailscale | ✅ Hosted | Real package, daemon, provider transitions, fresh/auth-key check mode, and operator boundary |
| NetBird | ✅ Hosted | Real package, daemon, provider transitions, check mode, endpoint-drift refusal, keyring repair, and rejection of a valid unapproved signing key |
| OpenClaw app install | ✅ Yes | Latest npm release and version check |
| Idempotency | ✅ Yes | Second run must have 0 changes |

## Exit Codes

- `0` - All tests passed
- `1` - Test failure (convergence failed, verification failed, or idempotency check failed)

## Development

### Lint and Syntax Checks

The pinned lint tools in `requirements-lint.txt` require Python 3.12 or newer; CI uses Python 3.14. These development tools do not change the installer's minimum Ansible version.

```bash
python -m pip install -r requirements-lint.txt
ansible-galaxy collection install -r requirements.yml
yamllint .
ansible-lint playbook.yml playbooks/*.yml tests/docker-group-security.yml tests/sudoers-scope.yml tests/nodejs-upgrade.yml tests/nodejs-security-upgrade.yml tests/openclaw-version.yml tests/vpn-provider-transition.yml tests/vpn-ssh-sudo-env.yml tests/tailscale-operator-boundary.yml
ansible-playbook playbook.yml --syntax-check
ansible-playbook playbooks/install.yml --syntax-check
ansible-playbook playbooks/deploy.yml --syntax-check
ansible-playbook tests/docker-group-security.yml --syntax-check
ansible-playbook tests/sudoers-scope.yml --syntax-check
ansible-playbook tests/nodejs-upgrade.yml --syntax-check
ansible-playbook tests/nodejs-security-upgrade.yml --syntax-check
ansible-playbook tests/vpn-provider-transition.yml --syntax-check
ansible-playbook tests/vpn-ssh-sudo-env.yml --syntax-check
ansible-playbook tests/tailscale-operator-boundary.yml --syntax-check
# On a disposable Linux host; creates and removes a test service account:
ansible-playbook tests/sudoers-scope.yml
```

### Additional Distributions

To add tests for additional distributions:
1. Create `Dockerfile.<distro>` (e.g., `Dockerfile.debian12`)
2. Run: `bash tests/run-tests.sh <distro>`

The test harness automatically builds the image and runs the test suite.

The Docker harness also verifies Node 22-to-24 upgrades, preservation of newer Node majors, non-mutating runtime dry runs, and SQLite embedded-NUL handling. `tests/nodejs-security-upgrade.yml` separately restores affected Node 22 and pnpm packages and verifies that rerunning the production tasks applies their security patches.
