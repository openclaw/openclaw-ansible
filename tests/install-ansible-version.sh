#!/usr/bin/env bash
# Run the bootstrap against real controller banner formats without installing anything.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT
export PATH="$WORKDIR:$PATH"
unset ANSIBLE_EXTRA_VARS

cat > "$WORKDIR/ansible-playbook" <<'SH'
#!/usr/bin/env bash
if [[ $1 == --version ]]; then
    printf '%s\n  config file = None\n' "$BANNER"
else
    printf 'playbook invoked: %s\n' "$*"
    exit "${PLAYBOOK_EXIT:-0}"
fi
SH
cat > "$WORKDIR/apt-get" <<'SH'
#!/usr/bin/env bash
echo "unexpected apt-get: $*" >&2
exit 42
SH
cat > "$WORKDIR/sudo" <<'SH'
#!/usr/bin/env bash
exec "$@"
SH
cat > "$WORKDIR/ansible-galaxy" <<'SH'
#!/usr/bin/env bash
echo "galaxy mocked: $*"
SH
chmod +x "$WORKDIR"/{ansible-playbook,apt-get,sudo,ansible-galaxy}

check_banner() {
    local banner=$1 expected=$2 out rc=0
    out=$(BANNER="$banner" bash "$ROOT/install.sh" 2>&1) || rc=$?
    if [[ $rc == "$expected" ]]; then
        if [[ $expected == 0 && $out == *'galaxy mocked:'* && $out == *'playbook invoked:'* ]]; then
            return
        fi
        if [[ $expected == 1 && $out == *'ansible-core 2.14'* &&
              $out != *'galaxy mocked:'* && $out != *'playbook invoked:'* ]]; then
            return
        fi
    fi
    printf 'Unexpected result for %s (exit %s)\n%s\n' "$banner" "$rc" "$out" >&2
    exit 1
}

check_banner 'ansible-playbook 2.10.8' 1
check_banner 'ansible-playbook [core 2.12.0]' 1
check_banner 'ansible-playbook (devel build)' 1
check_banner 'ansible-playbook [core 2.14.0rc1]' 1
check_banner 'ansible-playbook [core 2.14.0.dev0]' 1
check_banner 'ansible-playbook [core 2.14.0]' 0
check_banner 'ansible-playbook [core 2.14.0.post1]' 0
check_banner 'ansible-playbook [core 2.16.3]' 0
check_banner 'ansible-playbook 2.14' 0

# Preserve a failed playbook's exit code and remove its temporary requirements.
mkdir "$WORKDIR/tmp"
rc=0
TMPDIR="$WORKDIR/tmp" BANNER='ansible-playbook [core 2.14.0]' PLAYBOOK_EXIT=42 \
    bash "$ROOT/install.sh" > "$WORKDIR/output" 2>&1 || rc=$?
[[ $rc == 42 && -z $(ls -A "$WORKDIR/tmp") ]]
echo 'All ansible-playbook version checks passed'
