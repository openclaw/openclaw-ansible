#!/usr/bin/env bash
set -euo pipefail

# Keep task-level become_user active so pnpm runs as the service user, not root.
PLAYBOOK_ARGS=(-e ci_test=true --connection=local)

bash tests/run-playbook-output.sh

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
