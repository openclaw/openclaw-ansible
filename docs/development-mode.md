---
title: Development mode
description: Build and run OpenClaw from a Git checkout on Debian or Ubuntu.
---

# Development mode

Use development mode to run a specific branch or fork. The role clones the
repository, runs `pnpm install` and `pnpm build` as the service user, and
links `~/.local/bin/openclaw` to the CLI in the checkout. Only build code you
trust. The build has access to the service user's files.

## Install from source

Check the [controller prerequisites](installation.md#prerequisites) and the
[OpenClaw source build requirements](https://docs.openclaw.ai/install#system-requirements)
for the selected branch. Allow room on the target for the Node.js build heap
and other build processes within any VM or container memory limit. Use
[release mode](installation.md#manual-installation) on smaller hosts.

From a local checkout of this installer on the target, run as an administrator.

```bash
ansible-galaxy collection install -r requirements.yml
./run-playbook.sh -e openclaw_install_mode=development
```

For a fork, set `openclaw_repo_url` and `openclaw_repo_branch` in your
[variables file](configuration.md#development-mode-settings). The default is
the main branch of [OpenClaw](https://github.com/openclaw/openclaw) under
`~/code/openclaw`. Override `openclaw_code_dir` to change the parent directory
or `openclaw_repo_dir` to select the entire checkout path. The release-mode
`openclaw_version` setting has no effect here.

An existing checkout is reused. The role repairs ownership of an older
root-owned checkout before switching users. Commit or save local changes
before reapplying the role so they do not block a Git update.

## Edit and rebuild

Start a fresh interactive Bash login as the service user. The installer sets
`OPENCLAW_DEV_DIR` and adds three aliases to that account's `.bashrc`.

| Alias | Action |
| --- | --- |
| `openclaw-dev` | Change to the checkout directory. |
| `openclaw-rebuild` | Build the checkout with pnpm. |
| `openclaw-pull` | Pull changes, install dependencies and rebuild. |

After editing, run `openclaw-rebuild` and check `openclaw --version`.
If you switched installation modes, follow the
[service upgrade checks](../UPGRADE_NOTES.md#apply-and-verify) first.
Verify that the unit starts the checkout's CLI. Changing the shell's
symlink alone can leave the service pointing to the npm installation.
An installed Gateway keeps running its previous build until restarted.
When it is safe to interrupt service, run `openclaw gateway restart` and
check `openclaw gateway status` before testing the change.
Complete [onboarding](installation.md#post-installation) on a new host.

## Check the selected binary

```bash
command -v openclaw
readlink "$HOME/.local/bin/openclaw"
cd "$OPENCLAW_DEV_DIR"
git status --short --branch
node --version
pnpm --version
```

The link target depends on the checkout's `package.json` and build output.
Avoid hardcoding it. If the build failed, check the branch's runtime
requirements and rerun `pnpm install` and `pnpm build` as the service user
to see the first error. See [troubleshooting](troubleshooting.md) for
controller and Gateway checks.
