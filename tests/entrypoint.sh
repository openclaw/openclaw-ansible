#!/usr/bin/env bash
set -euo pipefail

# Exercise the installer without deprecated top-level fact aliases.
export ANSIBLE_INJECT_FACT_VARS=false

# Keep task-level become_user active so pnpm runs as the service user, not root.
PLAYBOOK_ARGS=(-e ci_test=true --connection=local)

bash tests/run-playbook-output.sh

echo "===> Preview a fresh install before the account or runtime exists"
if ./run-playbook.sh --check "${PLAYBOOK_ARGS[@]}" > /tmp/empty-cache.log 2>&1 ||
    ! grep -Fq 'sudo apt-get update' /tmp/empty-cache.log; then
  cat /tmp/empty-cache.log >&2
  exit 1
fi
apt-get update -qq
./run-playbook.sh --check
if getent passwd openclaw || [[ -e /home/openclaw || -e /usr/bin/node ||
    -e /etc/apt/sources.list.d/docker.list || -e /etc/apt/sources.list.d/nodesource.list ]]; then
  echo "Dry run created an account, home, runtime or package source" >&2
  exit 1
fi

echo "===> Preview a restored home before its account exists"
restored=$(mktemp -d)
mkdir "$restored/.openclaw"
echo fixture > "$restored/.bashrc"
ansible-playbook tests/preview.yml -e "openclaw_home=$restored"
test ! -e /etc/apt/sources.list.d/tailscale.list
test "$(cat "$restored/.bashrc")" = fixture
test "$(stat -c %U "$restored")" = root
rm -rf "$restored"

echo "===> Upgrade from the previous Node.js default"
ansible-playbook tests/nodejs-upgrade.yml

echo "===> Step 1: Convergence test"
bash run-playbook.sh "${PLAYBOOK_ARGS[@]}"
echo "===> Convergence: PASSED"

echo "===> Step 2: Verification"
ansible-playbook tests/verify.yml "${PLAYBOOK_ARGS[@]}"
echo "===> Verification: PASSED"

echo "===> Installer entrypoint user switching"
bash tests/installer-user.sh

echo "===> Existing development checkout upgrade"
bash tests/development-upgrade.sh

echo "===> Step 3: Idempotency test"
# A later APT cache timestamp must not make an unchanged runtime report a change.
sleep 2
if ! IDEMPOTENCY_OUT=$(ANSIBLE_FORCE_COLOR=0 ansible-playbook playbook.yml "${PLAYBOOK_ARGS[@]}" 2>&1); then
  echo "$IDEMPOTENCY_OUT" >&2
  exit 1
fi
echo "$IDEMPOTENCY_OUT"

if ! grep -Eq '^localhost[[:space:]]+: .*changed=0[[:space:]]' <<< "$IDEMPOTENCY_OUT"; then
  echo "===> Idempotency: FAILED (expected changed=0)"
  exit 1
fi
echo "===> Idempotency: PASSED (0 changed)"

echo ""
echo "===> All tests passed"
