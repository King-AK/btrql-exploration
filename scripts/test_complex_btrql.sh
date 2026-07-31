#!/usr/bin/env bash
set -e

echo "============================================================"
echo " PHASE 1: Complex Queries, Subsets, and Schema Overlap"
echo "============================================================"

WORKSPACE_DIR="$(cd "$(dirname "$0")/../workspace" && pwd)"
mkdir -p "$WORKSPACE_DIR/input/src"
rm -rf "$WORKSPACE_DIR"/input/*
mkdir -p "$WORKSPACE_DIR/input/src"

# 1. Centralized Schema Definition
# We define a 'wide_events' table (representing a 100-column table)
# and 'users' + 'transactions' for join/overlap testing.
cat > "$WORKSPACE_DIR/input/schemas.json" <<EOF
{
  "public": {
    "tables": {
      "wide_events": [
        { "name": "id", "type": "VARCHAR" },
        { "name": "timestamp", "type": "TIMESTAMP" },
        { "name": "event_type", "type": "VARCHAR" },
        { "name": "user_id", "type": "INTEGER" },
        { "name": "ip_address", "type": "VARCHAR" },
        { "name": "user_agent", "type": "VARCHAR" },
        { "name": "payload_json", "type": "VARCHAR" },
        { "name": "utm_source", "type": "VARCHAR" },
        { "name": "utm_medium", "type": "VARCHAR" },
        { "name": "utm_campaign", "type": "VARCHAR" }
      ],
      "users": [
        { "name": "id", "type": "INTEGER" },
        { "name": "name", "type": "VARCHAR" },
        { "name": "region", "type": "VARCHAR" }
      ],
      "transactions": [
        { "name": "tx_id", "type": "VARCHAR" },
        { "name": "buyer_id", "type": "INTEGER" },
        { "name": "amount", "type": "DECIMAL" },
        { "name": "status", "type": "VARCHAR" }
      ]
    }
  }
}
EOF

# 2. Wide Table Projection (Selecting a subset of columns)
cat > "$WORKSPACE_DIR/input/src/widereport.btrql" <<EOF
using public

view concise_event_report =
  wide_events
    .where(event_type == 'purchase' and utm_source == 'google')
    .select(id, timestamp, event_type, user_id)
EOF

# 3. Aggregations and Joins (File A overlapping transactions schema)
cat > "$WORKSPACE_DIR/input/src/salesreport.btrql" <<EOF
using public

view regional_sales =
  users
    .innerJoin(transactions on id == buyer_id)
    .where(transactions.status == 'completed')
    .group {
      by(region)
      aggregate(
        sum(transactions.amount) -> total_sales,
        count(transactions.tx_id) -> tx_count
      )
    }
EOF

# 4. Another query overlapping the same schema (File B overlapping transactions schema)
cat > "$WORKSPACE_DIR/input/src/auditreport.btrql" <<EOF
using public

view large_transactions_audit =
  transactions
    .where(amount > 10000.00)
    .orderBy(amount.desc)
    .limit(100)
EOF

# Project Config
cat > "$WORKSPACE_DIR/input/project.json" <<EOF
{
  "output-folder": "output",
  "target-dialect": "postgresql"
}
EOF

echo "Running compilation on complex queries..."
docker compose -f "$(dirname "$0")/../docker/compose.yml" exec -w /workspace/input btrql btrql compile -i .

echo ""
echo "SUCCESS: Output SQL files generated."
echo ""
echo "--- concise_event_report (widereport.sql) ------------------"
cat "$WORKSPACE_DIR/input/output/widereport.sql"
echo ""
echo ""
echo "--- regional_sales (salesreport.sql) -----------------------"
cat "$WORKSPACE_DIR/input/output/salesreport.sql"
echo ""
echo ""
echo "--- large_transactions_audit (auditreport.sql) -------------"
cat "$WORKSPACE_DIR/input/output/auditreport.sql"
echo ""
echo "------------------------------------------------------------"

echo ""
echo "============================================================"
echo " PHASE 2: Centralized Schema Drift / CI Safety Net"
echo "============================================================"
echo "Scenario: A DBA renames 'amount' to 'transaction_amount' in the database."
echo "We update our centralized schemas.json to reflect this."
echo "Since both sales_report.btrql and audit_report.btrql rely on 'amount',"
echo "BtrQL should instantly flag BOTH files as broken at compile time."

# Simulate schema drift by modifying the JSON
sed -i.bak 's/"name": "amount"/"name": "transaction_amount"/g' "$WORKSPACE_DIR/input/schemas.json"

set +e
docker compose -f "$(dirname "$0")/../docker/compose.yml" exec -w /workspace/input btrql btrql compile -i . > "$WORKSPACE_DIR/input/drift_error.log" 2>&1
EXIT_CODE=$?
set -e

if [ $EXIT_CODE -ne 0 ]; then
    echo "SUCCESS: BtrQL correctly caught the schema drift across multiple files!"
    echo "Compiler Errors:"
    cat "$WORKSPACE_DIR/input/drift_error.log"
else
    echo "ERROR: BtrQL compiled despite the schema drift! This should not happen."
    exit 1
fi

echo ""
echo "All complex tests passed. Demonstration complete."
