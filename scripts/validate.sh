#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TRACK="${1:-}"
TASK="${2:-}"

usage() {
    echo "Usage: $0 <track-1|track-2|track-3> <TASK_ID>"
    echo "Examples:"
    echo "  $0 track-1 I3"
    echo "  $0 track-2 N4"
    echo "  $0 track-3 C8"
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

echo "========================================"
echo "Validating $TRACK / $TASK"
echo "========================================"


# Check the task's actual documentation and evidence artifacts.
[[ -d "$TASK_DIR" ]] || {
    echo "ERROR: Task directory not found: $TASK_DIR"
    exit 1
}

case "$TRACK:$TASK" in
    track-1:I2)
        [[ -f "$TASK_DIR/design-questions.md" ]] || {
            echo "ERROR: I2 design-questions.md is missing."
            exit 1
        }
        [[ -f "$TASK_DIR/evidence-matrix.txt" ]] || {
            echo "ERROR: I2 evidence-matrix.txt is missing."
            exit 1
        }
        ;;
    track-1:I3)
        [[ -f "$TASK_DIR/design.md" &&
           -x "$TASK_DIR/collect-evidence.sh" ]] || {
            echo "ERROR: I3 design/evidence-collection files are missing."
            exit 1
        }
        ;;
    track-1:I1)
        [[ -f "$TASK_DIR/design.md" &&
           -f "$TASK_DIR/evidence.md" ]] || {
            echo "ERROR: I1 design/evidence files are missing."
            exit 1
        }
        ;;
    track-1:I5)
        [[ -f "$TASK_DIR/design.md" &&
           -f "$TASK_DIR/evidence-abac-matrix.txt" ]] || exit 1
        ;;
    track-1:I7)
        [[ -f "$TASK_DIR/design.md" &&
           -f "$TASK_DIR/evidence-offboarding.txt" ]] || exit 1
        ;;
    track-1:I8)
        [[ -f "$TASK_DIR/design.md" &&
           -f "$TASK_DIR/evidence-incidents.txt" ]] || exit 1
        ;;
    track-2)
        [[ -f "$TASK_DIR/design.md" &&
           -f "$TASK_DIR/evidence-${TASK,,}.txt" ]] || exit 1
        ;;
    track-3)
        [[ -f "$TASK_DIR/design.md" &&
           -f "$TASK_DIR/evidence-${TASK,,}.txt" ]] || exit 1
        ;;
esac

echo "[PASS] Required task documentation/evidence artifacts exist."

if [[ "$TRACK:$TASK" == "track-1:I1" ]]; then
    echo "I1 is console/evidence-based; no Terraform environment validation applies."
    exit 0
fi

# Map each implemented task to its Terraform environment.
case "$TRACK:$TASK" in
    track-1:I2) ENV_DIR="$ROOT/environments/identity" ;;
    track-1:I3) ENV_DIR="$ROOT/environments/workload-identity" ;;
    track-1:I5) ENV_DIR="$ROOT/environments/squad-abac" ;;
    track-1:I7) ENV_DIR="$ROOT/environments/access-review" ;;
    track-1:I8) ENV_DIR="$ROOT/environments/iam-incidents" ;;
    track-2:*)  ENV_DIR="$ROOT/environments/networking" ;;
    track-3:*)  ENV_DIR="$ROOT/environments/compute" ;;
esac

[[ -d "$ENV_DIR" ]] || {
    echo "ERROR: Terraform environment not found: $ENV_DIR"
    exit 1
}

echo
echo "[1/3] Terraform formatting check..."
terraform -chdir="$ROOT" fmt -check -recursive

echo
echo "[2/3] Terraform initialization and validation..."
terraform -chdir="$ENV_DIR" init -backend=false -input=false
terraform -chdir="$ENV_DIR" validate

echo
echo "[3/3] Terraform plan (no apply)..."
terraform -chdir="$ENV_DIR" plan -input=false -no-color

# Run existing task-specific policy tests where available.
case "$TRACK:$TASK" in
    track-1:I2)
        TEST_SCRIPT="$TASK_DIR/test-matrix.sh"
        ;;
    track-1:I3)
        TEST_SCRIPT="$TASK_DIR/validate-policies.sh"
        ;;
    track-1:I5)
        TEST_SCRIPT="$TASK_DIR/test-abac-matrix.sh"
        ;;
    *)
        TEST_SCRIPT=""
        ;;
esac

if [[ -n "$TEST_SCRIPT" && -f "$TEST_SCRIPT" ]]; then
    echo
    echo "Running existing task-specific test: $TEST_SCRIPT"
    bash "$TEST_SCRIPT"
fi

echo
echo "[PASS] Validation commands completed for $TRACK / $TASK."
echo "Remember: a successful plan/test does not prove live application behaviour."