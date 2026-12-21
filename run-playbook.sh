#!/bin/bash
set -e

OPENCLAW_USER="${OPENCLAW_USER:-openclaw}"

# Mirror the last openclaw_user override in the completion instructions.
extract_openclaw_user_from_args() {
    local extra
    while (( $# )); do
        case "$1" in
            -e|--extra-vars)
                (( $# > 1 )) || break
                shift
                extra="$1"
                ;;
            -e=*|--extra-vars=*) extra="${1#*=}" ;;
            *) shift; continue ;;
        esac
        if [[ "$extra" =~ (^|[[:space:]])openclaw_user=([^[:space:]]+) ]]; then
            OPENCLAW_USER="${BASH_REMATCH[2]}"
        fi
        shift
    done
}

extract_openclaw_user_from_args "$@"

if [ -f "playbooks/install.yml" ]; then
    echo "Running from local source..."
    PLAYBOOK="playbook.yml"
    export ANSIBLE_ROLES_PATH="${PWD}/roles:${ANSIBLE_ROLES_PATH}"
elif ansible-galaxy collection list 2>/dev/null | grep -q "openclaw.installer"; then
    echo "Running from installed collection..."
    PLAYBOOK="openclaw.installer.install"
else
    echo "Error: Collection not installed and not running from source"
    echo "Install with: ansible-galaxy collection install -r requirements.yml"
    exit 1
fi

# Even as root, keep task-level become_user active for service commands.
if [ "$EUID" -ne 0 ]; then
    if sudo -n true 2>/dev/null; then
        echo "Passwordless sudo detected. Running without become password prompt."
    else
        echo "Sudo password required. Prompting for become password."
        set -- --ask-become-pass "$@"
    fi
fi
ansible-playbook "$PLAYBOOK" "$@"

cat <<EOF_MESSAGE

═══════════════════════════════════════════════════════════
✅ INSTALLATION COMPLETE!
═══════════════════════════════════════════════════════════

🔄 SWITCH TO OPENCLAW USER with:

    sudo su - ${OPENCLAW_USER}

  OR (alternative):

    sudo -u ${OPENCLAW_USER} -i

This will switch you to the OpenClaw user with a proper
login shell (loads .bashrc, sets environment correctly).

Then run onboarding:

    openclaw onboard --install-daemon

This configures OpenClaw and your messaging provider,
then installs and starts the Gateway service.

═══════════════════════════════════════════════════════════

EOF_MESSAGE
