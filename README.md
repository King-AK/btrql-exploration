# BtrQL Sandbox

This repository provides an isolated, Docker environment for safely evaluating the [BtrQL](https://btrql.com) compiler without exposing it to the network or a live database.

## Architecture
- **Docker Container**: A minimal Debian-based container (`btrql-sandbox`) running the `btrql` CLI.
- **Air-Gap**: The `compose.yml` configures an `internal: true` Docker network, ensuring the container cannot make external requests.
- **Bind Mounts**: A local `workspace/` directory is mounted for feeding `.btrql` files into the compiler and extracting the resulting `.sql`.

## Prerequisites
- Docker & Docker Compose
- `make`

## Getting Started

1. **Build the Image**
   This will download the correct BtrQL binary for your architecture (arm64 or x64) and create the sandbox image.
   ```bash
   make build
   ```

2. **Start the Environment**
   This spins up the background container which will wait for commands.
   ```bash
   make up
   ```

3. **Run a Test / Ad-Hoc Compilation**
   We have included an automated test that feeds dummy data to the compiler.
   ```bash
   make test
   ```
   
   To see a more advanced demonstration involving Receiver-Oriented Reuse, Extension Columns, and a simulated CI/CD pipeline failure, run:
   ```bash
   make test-advanced
   ```

   To see a complex queries demonstration involving subsets of columns from wide tables, complex inner joins with aggregations, and overlapping schema references highlighting centralized schema management, run:
   ```bash
   make test-complex
   ```

   To see how BtrQL replaces Jinja macros using receiver-oriented Extension Columns/Methods, and safely preserves Airflow string templating (`{{ ds }}`), run:
   ```bash
   make test-replacements
   ```
   ```bash
   make run ARGS="path/to/my_query.btrql path/to/my_schemas.json"
   ```
   The output SQL will be written to `workspace/output/`.

4. **Tear Down**
   ```bash
   make down
   ```
