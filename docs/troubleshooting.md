---
title: Troubleshooting
description: Diagnose installer failures and check the native Gateway user service.
---

# Troubleshooting

## Ansible fails before installation

Run these from the installer checkout on the controller.

```bash
ansible-playbook --version
ansible-galaxy --version
ansible-galaxy collection install -r requirements.yml
ansible-playbook playbook.yml --syntax-check
```

Both commands must use the same Ansible environment and report core 2.14
or newer. See the [distribution-specific prerequisites](installation.md#prerequisites)
if the system Ansible package is too old.

If sudo needs a password, pass `--ask-become-pass` to `ansible-playbook`.
The role switches to the service account for package installation and builds.
For temporary-file permission errors, check that the target has the `acl`
package and a filesystem with POSIX ACL support. The role installs `acl`
with the base packages before switching users. Keep temporary files private.

## Gateway is missing or fails to start

The Gateway runs on the host as a systemd user service. Docker is for
sandboxes. Open a login shell as the configured service user and run these
checks there.

```bash
command -v openclaw
openclaw --version
openclaw gateway status
systemctl --user status openclaw-gateway.service
journalctl --user -u openclaw-gateway.service -n 50
```

If the unit is missing on a fresh install, finish
[onboarding](installation.md#post-installation). For a broken source link,
check the [development checkout](development-mode.md#check-the-selected-binary).
If systemd cannot connect to the user bus, check that the account has a
login session and lingering is enabled. See the [Gateway runbook](https://docs.openclaw.ai/gateway)
for service diagnostics.

## Port conflict or remote connection failure

Use the address and port from `openclaw gateway status`. On the server,
inspect listeners as an administrator with `sudo ss -tlnp`. The default
Gateway listens on loopback port 18789. Resolve a port conflict in the
Gateway configuration. The installer variable `openclaw_port` does not
change this listener.

To reach a loopback listener from another machine, use an
[SSH tunnel](installation.md#via-ssh-tunnel). A connected VPN alone does
not make the Gateway listen on its VPN address.

## Firewall or SSH access

Keep your current session open. If locked out, use the provider console.
Inspect `sudo ufw status verbose` and confirm that the actual SSH port is
allowed before enabling or reloading UFW. The role allows TCP port 22.
Verify a second login before closing the recovery session.

For sandbox connectivity, follow the [Docker isolation checks](security.md#docker-isolation)
and confirm that the drop rule names the expected external interface.
Run the container and localhost check on the disposable server. Check the
published test port from a separate authorized machine while the container
is running. Only the localhost request should succeed. Remove the test
container on the server even if verification fails.
Review [security verification](security.md#verification) before exposing
any service.
