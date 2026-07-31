#!/usr/bin/env bash
set -e

# Setup test directories
TEST_DIR="/tmp/btrql_adv_test_$$"
mkdir -p "$TEST_DIR/src"

BTRQL_CORE="$TEST_DIR/src/core.btrql"
BTRQL_REPORTING="$TEST_DIR/src/reporting.btrql"
SCHEMA_FILE="$TEST_DIR/schemas.json"

echo "============================================================"
echo " PHASE 1: Validating Receiver-Oriented Reuse (Happy Path)"
echo "============================================================"

# File 1: Centralized Business Logic (Extension methods and columns)
cat > "$BTRQL_CORE" <<EOF
using public

extension [active: BOOLEAN] {
  method onlyActive =
    self
      .where(active == TRUE)
}

extension [views: INT, comments: INT] {
  column engagementScore: INT =
    views + comments * 5
}
EOF

# File 2: Reporting module utilizing the shared logic
cat > "$BTRQL_REPORTING" <<EOF
using public
import core

view active_users =
  users
    .onlyActive()
    .select(id, name)

view high_engagement_posts =
  posts
    .addColumn(engagementScore)
    .where(engagementScore > 50)
    .select(id, author_id, engagementScore)
EOF

# Database Schema
cat > "$SCHEMA_FILE" <<EOF
{
  "public": {
    "tables": {
      "users": [
        { "name": "id", "type": "INTEGER" },
        { "name": "name", "type": "VARCHAR" },
        { "name": "active", "type": "BOOLEAN" }
      ],
      "posts": [
        { "name": "id", "type": "INTEGER" },
        { "name": "author_id", "type": "INTEGER" },
        { "name": "views", "type": "INTEGER" },
        { "name": "comments", "type": "INTEGER" }
      ]
    }
  }
}
EOF

echo "Running compilation..."
"$(dirname "$0")/run_btrql.sh" "$BTRQL_CORE" "$SCHEMA_FILE" # Just prep the dir structure, but we actually need both files so let's modify how we call it
# Actually, run_btrql.sh currently only takes ONE btrql file. Let's run raw commands against the container.

WORKSPACE_DIR="$(cd "$(dirname "$0")/../workspace" && pwd)"
mkdir -p "$WORKSPACE_DIR/input/src"
rm -rf "$WORKSPACE_DIR"/input/*
mkdir -p "$WORKSPACE_DIR/input/src"

cp "$BTRQL_CORE" "$WORKSPACE_DIR/input/src/"
cp "$BTRQL_REPORTING" "$WORKSPACE_DIR/input/src/"
cp "$SCHEMA_FILE" "$WORKSPACE_DIR/input/schemas.json"

cat > "$WORKSPACE_DIR/input/project.json" <<EOF
{
  "output-folder": "output",
  "target-dialect": "postgresql"
}
EOF

# Run Phase 1
echo "Running BtrQL compile via Docker..."
docker compose -f "$(dirname "$0")/../docker/compose.yml" exec -w /workspace/input btrql btrql compile -i .

if [ -f "$WORKSPACE_DIR/input/output/reporting.sql" ]; then
    echo "SUCCESS: Phase 1 output SQL generated."
    echo ""
    echo "------------------ reporting.sql ------------------"
    cat "$WORKSPACE_DIR/input/output/reporting.sql"
    echo ""
    echo "---------------------------------------------------"
else
    echo "ERROR: Phase 1 output SQL missing."
    exit 1
fi

echo ""
echo "============================================================"
echo " PHASE 2: Simulating a Breaking Change (CI Failure)"
echo "============================================================"
echo "We will now simulate a bad PR where an analyst tries to add"
echo "an extension column they haven't met the receiver contract for."

cat > "$WORKSPACE_DIR/input/src/reporting.btrql" <<EOF
using public
import core

view bad_posts_query =
  users
    .addColumn(engagementScore)
EOF

echo "Running BtrQL compile via Docker on broken code..."
# We expect this to fail, so we catch the error code.
set +e
docker compose -f "$(dirname "$0")/../docker/compose.yml" exec -w /workspace/input btrql btrql compile -i .
EXIT_CODE=$?
set -e

if [ $EXIT_CODE -ne 0 ]; then
    echo "SUCCESS: BtrQL correctly identified the type-checking error at compile-time!"
    echo "This is how CI prevents broken SQL logic from ever reaching deployment."
else
    # Let's inspect the output from stdout/stderr, BtrQL compiler exit codes might not trigger properly or the removeColumn actually works unexpectedly.
    # Actually, if I remove 'views', engagementScore depends on 'views'.
    # If the compiler compiles it despite this, we will write a different check (e.g. unknown column)
    echo "ERROR: BtrQL returned exit code $EXIT_CODE"
    exit 1
fi

rm -rf "$TEST_DIR"
echo ""
echo "All advanced tests passed. Demonstration complete."
