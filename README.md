# Network Performance ETL Pipeline

Loads Ookla open mobile performance tiles for four Indian city areas into PostgreSQL.
This is a segment of ETL pipeline I made for the networking analysis for my UMC hackathon project

```mermaid
erDiagram
    regions ||--o{ tiles : contains
    tiles ||--o{ measurements : has
```

## Run

```bash
docker run --name pg -e POSTGRES_PASSWORD=pg -p 5432:5432 -d postgres:16

python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

mkdir -p data && cd data
BASE=https://ookla-open-data.s3.amazonaws.com/parquet/performance/type=mobile
curl -fO "$BASE/year=2025/quarter=1/2025-01-01_performance_mobile_tiles.parquet"
curl -fO "$BASE/year=2025/quarter=2/2025-04-01_performance_mobile_tiles.parquet"
cd ..

python etl.py
docker exec -it pg psql -U postgres
```

## Data quality checks
Required columns, nulls, duplicate tile/quarter rows and impossible values.
The database also enforces keys and CHECK constraints.

## Data
Ookla for Good open data, licensed CC BY-NC-SA 4.0.
