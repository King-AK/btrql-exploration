#!/usr/bin/env bash
set -e

# Setup test files
TEST_DIR="/tmp/btrql_test_$$"
mkdir -p "$TEST_DIR"

BTRQL_FILE="$TEST_DIR/users.btrql"
SCHEMA_FILE="$TEST_DIR/schemas.json"

cat > "$BTRQL_FILE" <<EOF
using public

extension [id: INT, active: BOOLEAN] {
  method onlyActive =
    self
      .where(active == TRUE)
}

view active_users =
  users
    .onlyActive()
    .select(id, name)
EOF

cat > "$SCHEMA_FILE" <<EOF
{
  "public": {
    "tables": {
      "users": [
        { "name": "id", "type": "INTEGER" },
        { "name": "name", "type": "VARCHAR" },
        { "name": "active", "type": "BOOLEAN" }
      ]
    }
  }
}
EOF

echo "Running tests..."
"$(dirname "$0")/run_btrql.sh" "$BTRQL_FILE" "$SCHEMA_FILE"

WORKSPACE_DIR="$(cd "$(dirname "$0")/../workspace" && pwd)"
OUTPUT_SQL="$WORKSPACE_DIR/input/output/users.sql"

if [ -f "$OUTPUT_SQL" ]; then
    echo "SUCCESS: Output SQL file generated at $OUTPUT_SQL"
    echo "------------------------------------------------------------"
    cat "$OUTPUT_SQL"
    echo ""
    echo "------------------------------------------------------------"
    
    if grep -q 'WHERE "active" = TRUE' "$OUTPUT_SQL"; then
        echo "SUCCESS: Generated SQL contains expected WHERE clause."
    else
        echo "ERROR: Generated SQL is missing expected WHERE clause."
        exit 1
    fi
else
    echo "ERROR: Output SQL file was not generated."
    exit 1
fi

rm -rf "$TEST_DIR"
echo "All tests passed!"
