# CI/CD and Multi-Language Project Integration

BtrQL functions as an offline compiler, introducing structural type safety and modularity into SQL generation. Because it has no runtime dependency, its integration into CI/CD pipelines and multi-language repositories (e.g., Python/Scala + SQL) requires a specific mental model.

## How BtrQL Checks Projects

BtrQL strictly checks its own `.btrql` files and the cached `schemas.json` representing your database state. It is a text-to-text compiler that validates:
1.  **Unknown columns / tables:** Referencing `users.deleted_at` fails the build if it's not in the schema.
2.  **Contract Mismatches:** Calling `.addColumn(engagement_score)` on a table that doesn't have `views` and `comments` columns fails the build (as demonstrated in our advanced tests).
3.  **Module Paths:** Import cycles or missing dependencies.

**What it does NOT do:**
It does not parse, check, or integrate directly with `.py`, `.scala`, or `.java` files. 

## CI/CD Pipeline Workflow

In a production CI environment, BtrQL should be placed early in the data pipeline stages, before any deployment to staging or execution of Python/Scala data jobs.

```yaml
# Example CI/CD Flow
steps:
  - name: "Checkout Code"
    uses: actions/checkout@v4

  - name: "Fetch Latest Prod Schema"
    # Dumps your prod DB metadata into schemas.json
    run: make update-btrql-schema
    
  - name: "BtrQL Compile & Type Check"
    # This step uses the air-gapped container to compile the .btrql files.
    # It will instantly catch any SQL errors or logic drift!
    run: docker run --network none -v $(pwd):/workspace btrql-sandbox btrql compile -i src/

  - name: "Python/Scala Unit Tests"
    # Your Python/Scala code now tests against the newly generated .sql files 
    # (or tests logic assuming the views these files create).
    run: pytest tests/
    
  - name: "Deploy SQL to Staging (Flyway/Liquibase/dbt)"
    run: flyway migrate -url=jdbc:postgresql://staging...
```

## Bridging BtrQL with Python / Scala

Because BtrQL is decoupled from your orchestration languages, the generated `.sql` files are the universal contract.

### The "View" Approach (Recommended)
You write your logic in BtrQL using `view` declarations. BtrQL compiles these into `CREATE VIEW` scripts. 
*   **Deployment:** Your migration tool (Flyway, dbt) deploys these views to PostgreSQL.
*   **Python/Scala:** Your Python script (via `pandas.read_sql` or SQLAlchemy) simply runs:
    ```sql
    SELECT * FROM active_users WHERE ...
    ```
This creates a clean separation of concerns: Python handles application orchestration; BtrQL guarantees the safety and reusability of the database logic.

### Jinja2 Interoperability (Airflow / dbt)

Many modern data tools (like Airflow or dbt) rely heavily on Jinja2 templating. If you intend to use BtrQL alongside Jinja, here are the hard rules:

✅ **Supported: Jinja inside Strings**
Because BtrQL parses the AST, it treats string literals as plain strings. You can absolutely pass Jinja tags inside strings, and BtrQL will transpile them directly into the output `.sql` for your orchestrator to evaluate later.
```sql
// Input BtrQL
.where(event_date == '{{ ds }}')

// Output SQL
WHERE "event_date" = '{{ ds }}'
```

❌ **Unsupported: Jinja Control Structures**
You **cannot** use Jinja control structures (like `{% if ... %}` or `{% for ... %}`) directly in `.btrql` files. BtrQL is a structural compiler; injecting raw text manipulation syntax completely breaks its AST parser.
```sql
// This will immediately fail BtrQL compilation with "Unexpected BtrQL syntax"
{% if is_incremental() %}
  .where(event_date >= '2026-01-01')
{% endif %}
```

**The Solution?** BtrQL has its own features designed to replace Jinja control structures (like `val` bindings and "compile-time macros"). If you must use Jinja for logic, you will have to compile `.btrql` to `.sql` first, and then wrap that generated `.sql` file in your Jinja macros downstream.