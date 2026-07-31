#!/usr/bin/env bash
set -e

echo "============================================================"
echo " PHASE 1: Replacing Jinja Macros with BtrQL Extensions"
echo "============================================================"
echo "In Jinja, you use macros or loops to keep SQL DRY. In BtrQL,"
echo "you use Receiver-Oriented Extension Methods and Columns."

WORKSPACE_DIR="$(cd "$(dirname "$0")/../workspace" && pwd)"
mkdir -p "$WORKSPACE_DIR/input/src"
rm -rf "$WORKSPACE_DIR"/input/*
mkdir -p "$WORKSPACE_DIR/input/src"

cat > "$WORKSPACE_DIR/input/schemas.json" <<EOF
{
  "public": {
    "tables": {
      "events": [
        { "name": "event_id", "type": "INTEGER" },
        { "name": "event_date", "type": "VARCHAR" },
        { "name": "revenue", "type": "DECIMAL" },
        { "name": "cost", "type": "DECIMAL" }
      ]
    }
  }
}
EOF

cat > "$WORKSPACE_DIR/input/project.json" <<EOF
{
  "output-folder": "output",
  "target-dialect": "postgresql"
}
EOF

# File 1: Centralized BtrQL Logic (Replaces Jinja Macros)
cat > "$WORKSPACE_DIR/input/src/macros.btrql" <<EOF
using public

extension [revenue: DECIMAL, cost: DECIMAL] {
  column profit: DECIMAL =
    revenue - cost
}

extension [event_date: VARCHAR] {
  method filterRecent =
    self.where(event_date >= '2026-01-01')
}
EOF

# File 2: Applying the logic with Airflow Jinja pass-through
cat > "$WORKSPACE_DIR/input/src/airflowmodel.btrql" <<EOF
using public
import macros

view daily_profit_report =
  events
    .filterRecent()
    .addColumn(profit)
    .where(event_date == '{{ ds }}')
    .select(event_id, event_date, profit)
EOF

echo "Compiling BtrQL..."
docker compose -f "$(dirname "$0")/../docker/compose.yml" exec -w /workspace/input btrql btrql compile -i .

echo ""
echo "SUCCESS: BtrQL replaced Jinja macros with strictly typed extensions!"
echo "Notice how the Airflow '{{ ds }}' string is safely preserved for runtime."
echo "------------------------------------------------------------"
cat "$WORKSPACE_DIR/input/output/airflowmodel.sql"
echo ""
echo "------------------------------------------------------------"
