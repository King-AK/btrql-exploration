#!/usr/bin/env bash
set -e

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <source.btrql> <schemas.json>"
    exit 1
fi

BTRQL_FILE="$1"
SCHEMA_FILE="$2"

if [ ! -f "$BTRQL_FILE" ]; then
    echo "Error: BtrQL file '$BTRQL_FILE' not found."
    exit 1
fi

if [ ! -f "$SCHEMA_FILE" ]; then
    echo "Error: Schema file '$SCHEMA_FILE' not found."
    exit 1
fi

# Ensure workspace directories exist
WORKSPACE_DIR="$(cd "$(dirname "$0")/../workspace" && pwd)"
mkdir -p "$WORKSPACE_DIR/input/src"

# Clean input/output directories
rm -rf "$WORKSPACE_DIR"/input/*

# Re-create src after clean
mkdir -p "$WORKSPACE_DIR/input/src"

# Copy files to workspace input
cp "$BTRQL_FILE" "$WORKSPACE_DIR/input/src/$(basename "$BTRQL_FILE")"
cp "$SCHEMA_FILE" "$WORKSPACE_DIR/input/schemas.json"

# Create minimal project.json
cat > "$WORKSPACE_DIR/input/project.json" <<EOF
{
  "output-folder": "output",
  "target-dialect": "postgresql"
}
EOF

# Run compilation inside container
echo "Running BtrQL compilation in air-gapped container..."
docker compose -f "$(dirname "$0")/../docker/compose.yml" exec -w /workspace/input btrql btrql compile -i .

echo "Compilation finished. Check workspace/input/output for results."
