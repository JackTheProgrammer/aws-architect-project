
#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TRACK="${1:-}"
TASK="${2:-}"

usage() {
    echo "Usage: $0 <track-1|track-2|track-3> <TASK_ID>"
    exit 2
}

[[ -n "$TRACK" && -n "$TASK" ]] || usage

case "$TRACK:$TASK" in
    track-1:I1|track-1:I2|track-1:I3|track-1:I5|track-1:I7|track-1:I8|\
    track-2:N1|track-2:N2|track-2:N3|track-2:N4|track-2:N5|track-2:N6|track-2:N8|\
    track-3:C1|track-3:C2|track-3:C3|track-3:C4|track-3:C5|track-3:C7|track-3:C8|track-3:C9)
        ;;
    *)
        echo "ERROR: Task is not in the implemented task list."
        usage
        ;;
esac

case "$TRACK" in
    track-1) TASK_DIR="$ROOT/tasks/track-1-iam/$TASK" ;;
    track-2) TASK_DIR="$ROOT/tasks/track-2-networking/$TASK" ;;
    track-3) TASK_DIR="$ROOT/tasks/track-3-compute/$TASK" ;;
esac

case "$TRACK:$TASK" in
    track-1:I1)
        echo "I1 has no automated teardown script."
        echo "Do not remove root security controls through this wrapper."
        exit 0
        ;;
    track-1:I2)
        echo "I2 contains workforce IAM resources in the identity environment."
        echo "No task-specific teardown script is present."
        echo "Review the IAM resources manually before considering removal."
        exit 1
        ;;
esac

SCRIPT="$TASK_DIR/teardown.sh"

if [[ ! -f "$SCRIPT" ]]; then
    echo "ERROR: No task-level teardown.sh exists for $TRACK / $TASK."
    exit 1
fi

case "$TRACK" in
    track-2)
        echo "WARNING: N tasks share environments/networking."
        echo "This teardown may destroy the entire Track 2 networking environment."
        ;;
    track-3)
        echo "WARNING: C tasks share environments/compute."
        echo "This teardown may destroy the entire Track 3 compute environment."
        ;;
    track-1)
        echo "This teardown targets the selected Track 1 task environment."
        ;;
esac

echo
echo "Task: $TRACK / $TASK"
echo "Script: $SCRIPT"
echo
echo "Read the teardown script before proceeding."
read -r -p "Type DESTROY-$TASK to execute it: " CONFIRM

[[ "$CONFIRM" == "DESTROY-$TASK" ]] || {
    echo "Cancelled."
    exit 1
}

bash "$SCRIPT"