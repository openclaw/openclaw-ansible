# Upgrading an existing installation

Read the [changelog](CHANGELOG.md) for the releases you are crossing. Back up
the service user's state, inventory and local development changes first. Keep a
second administrator session or console available while changing firewall rules.

## Before reapplying the role

- Use a Debian or Ubuntu target. Bare-metal macOS is disabled. Check the
  [controller prerequisites](docs/installation.md#prerequisites) for older hosts.
- Reuse the original inventory and variables, especially the service account,
  home directory, installation mode and any custom paths. The role does not
  migrate data between accounts.
- The default NodeSource series is now Node.js 24 LTS. Review other applications
  using the system Node.js before upgrading. See [runtime selection](docs/configuration.md#nodejs_version)
  for older inventories and hosts already using a newer major.
- Release mode resolves `latest` on every run. Set `openclaw_version` to an
  exact tested release to hold the application version. Advance pins deliberately
  to receive fixes. Development mode updates the configured Git checkout and
  rebuilds as the service user.
- The role removes the service account from the root-equivalent Docker group
  and replaces its managed sudoers file. Review any local customizations and
  move intentional grants to separate administrator-managed policy. Schedule
  downtime for the account's existing sessions and services if it had Docker
  access. Removing a group does not change running processes.

## Apply and verify

Follow the [manual installation steps](docs/installation.md#clone-and-run)
from the installer revision you selected, or update the collection used by
your [remote deployment](README.md#installation-as-ansible-collection).
The local installation play also upgrades system packages. Review the play
before applying it.

After Docker group removal, an administrator should end stale sessions and
restart the account's systemd user manager during the maintenance window.
Coordinate all services under that account first. A planned reboot also
refreshes supplementary groups.

The following commands assume the default profile and paths. Before using
them, open a fresh login as the service user. If you run a named profile,
use `openclaw --profile NAME` in place of `openclaw` throughout, including
during onboarding, and inspect `openclaw-gateway-NAME.service`. Match any
custom `OPENCLAW_STATE_DIR` and `OPENCLAW_CONFIG_PATH` in the shell and
service environment. Check the user unit even if the account already existed.

```bash
command -v openclaw
openclaw --version
node --version
systemctl --user status openclaw-gateway.service
```

If a legacy system service or container still runs the Gateway, identify its
account, state and configuration first. During a maintenance window, stop
that instance and disable its automatic restart before starting a replacement.
For a different account or a container volume, follow the
[state migration guide](https://docs.openclaw.ai/install/migrating) before
onboarding. With the old Gateway stopped, transfer the entire state directory
(including credentials and sessions) and any external workspace into the
replacement account's corresponding paths. The default is `~/.openclaw` with
`workspace` inside it. Restore any external configuration file, its `$include`
files and other referenced local data with their private permissions before
starting the service. Check that the replacement account can resolve and
read these paths. Recreate required environment settings and secret references
through the replacement service's supported configuration. Account for
credentials supplied outside the old volume, including by Compose. Keep
values out of command lines and logs. Match profile, state and configuration paths in
the service environment. Update absolute workspace paths in the migrated
configuration, including per-agent overrides, to point to the new locations.
Check ownership and private permissions, and resolve conflicting files before
proceeding. Keep the original data and backups.

If the user unit is missing, complete [onboarding](docs/installation.md#post-installation)
as the intended account. Stop if the wizard cannot find the expected configuration.

For an existing user unit, compare the configured launch command with the
selected Node.js and OpenClaw installation, especially after changing modes.
Inspect the full unit and drop-ins locally with
`systemctl --user cat openclaw-gateway.service`. Keep any credentials private.
Before replacing the managed unit, back up customizations, preserve required
settings in an administrator-managed drop-in and correct any stale `ExecStart`
override. Follow the [Gateway service guide](https://docs.openclaw.ai/cli/gateway/service)
to refresh an outdated unit during the maintenance window. A reinstall can
restart the service immediately. If the unit already points to the intended
installation, restart it during the window so it picks up the new code.

```bash
openclaw gateway restart
openclaw gateway status
```

Confirm that the expected service is running and the Gateway probe succeeds.
On a host that previously granted Docker access, compare the numeric group
ID from `getent group docker` with the `Gid` and `Groups` lines of
`/proc/PID/status` for the running Gateway. The Docker group ID must be
absent from both. If present, stop the service and refresh the user manager
and sessions before verifying again.
Check for the original workspace, sessions and connected channels before
retiring the old installation.
Finish with the [security checks](docs/security.md#verification).
