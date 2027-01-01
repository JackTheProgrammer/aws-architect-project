#!/usr/bin/env bash

set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TRACK="${1:-}"
TASK="${2:-}"

usage() {
    echo "Usage: $0 <track-1|track-2|track-3> <TASK_ID>"
    echo "Examples:"
    echo "  $0 track-1 I3"
    echo "  $0 track-2 N1"
    echo "  $0 track-3 C2"
    exit 2
}

[[ -n "$TRACK" && -n "$TASK" ]] || usage

case "$TRACK:$TASK" in
    track-1:I1|track-1:I2|track-1:I3|track-1:I5|track-1:I7|track-1:I8|\
    track-2:N1|track-2:N2|track-2:N3|track-2:N4|track-2:N5|track-2:N6|track-2:N8|\
    track-3:C1|track-3:C2|track-3:C3|track-3:C4|track-3:C5|track-3:C7|track-3:C8|track-3:C9)
        ;;
    *)
        echo "ERROR: $TRACK / $TASK is not in the implemented task list."
        usage
        ;;
esac

case "$TRACK" in
    track-1) TASK_DIR="$ROOT/tasks/track-1-iam/$TASK" ;;
    track-2) TASK_DIR="$ROOT/tasks/track-2-networking/$TASK" ;;
    track-3) TASK_DIR="$ROOT/tasks/track-3-compute/$TASK" ;;
esac

echo "Selected task: $TRACK / $TASK"
echo "Task directory: $TASK_DIR"

if [[ "$TRACK:$TASK" == "track-1:I1" ]]; then
    echo "I1 is a console/evidence task. No automated build script is present."
    echo "Use the documented I1 console procedure; this wrapper will not change root or IAM settings."
    exit 0
fi

if [[ "$TRACK:$TASK" == "track-1:I2" ]]; then
    SCRIPT="$TASK_DIR/complete-i2.sh"
    [[ -f "$SCRIPT" ]] || {
        echo "ERROR: I2 complete-i2.sh was not found."
        exit 1
    }

    echo "WARNING: complete-i2.sh may make IAM changes in your AWS account."
    read -r -p "Type RUN-I2 to execute it: " CONFIRM
    [[ "$CONFIRM" == "RUN-I2" ]] || {
        echo "Cancelled."
        exit 1
    }

    bash "$SCRIPT"
    exit $?
fi

SCRIPT="$TASK_DIR/build.sh"

if [[ ! -f "$SCRIPT" ]]; then
    echo "ERROR: No task-level build.sh exists for $TRACK / $TASK."
    exit 1
fi

echo "WARNING: the task-level build script may run Terraform apply."
echo "Review the task script before allowing it to execute:"
echo "  $SCRIPT"
read -r -p "Type APPLY-$TASK to execute the task build script: " CONFIRM

[[ "$CONFIRM" == "APPLY-$TASK" ]] || {
    echo "Cancelled."
    exit 1
}

bash "$SCRIPT"