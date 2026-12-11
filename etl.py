"""Extract Ookla mobile tiles, clean them, load into PostgreSQL."""
import glob
import logging
import os
import re

import pandas as pd
from sqlalchemy import create_engine, text

logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
log = logging.getLogger("etl")

DB_URL = os.getenv("DATABASE_URL", "postgresql+psycopg2://postgres:pg@localhost:5432/postgres")
METRICS = ["avg_d_kbps", "avg_u_kbps", "avg_lat_ms", "tests", "devices"]
COLUMNS = ["quadkey", "tile_x", "tile_y"] + METRICS

# name: (lon_min, lon_max, lat_min, lat_max); rough city bounding boxes
REGIONS = {
    "Delhi NCR": (76.8, 77.6, 28.3, 28.9),
    "Mumbai": (72.7, 73.1, 18.8, 19.4),
    "Bengaluru": (77.4, 77.8, 12.8, 13.2),
    "Chennai": (80.1, 80.35, 12.8, 13.25),
}


def extract(path):
    """Read one quarterly file and keep only rows inside our regions."""
    df = pd.read_parquet(path)
    missing = set(COLUMNS) - set(df.columns)
    if missing:
        raise ValueError(f"Schema mismatch in {path}: missing {missing}")

    parts = []
    for region_id, (x0, x1, y0, y1) in enumerate(REGIONS.values(), start=1):
        mask = df.tile_x.between(x0, x1) & df.tile_y.between(y0, y1)
        parts.append(df.loc[mask, COLUMNS].assign(region_id=region_id))
    out = pd.concat(parts, ignore_index=True)

    year, month, day = re.search(r"(\d{4})-(\d{2})-(\d{2})", os.path.basename(path)).groups()
    out["period"] = pd.Timestamp(f"{year}-{month}-{day}").date()
    log.info("%s: %d rows read, %d in regions", os.path.basename(path), len(df), len(out))
    return out


def clean(df):
    """Data quality checks: nulls, duplicates, impossible values."""
    start = len(df)
    df = df.dropna(subset=COLUMNS)
    log.info("Dropped %d rows with nulls", start - len(df))

    before = len(df)
    df = df.drop_duplicates(subset=["quadkey", "period"])
    log.info("Dropped %d duplicate rows", before - len(df))

    before = len(df)
    positive = (df[["avg_d_kbps", "avg_u_kbps", "tests", "devices"]] > 0).all(axis=1)
    df = df[positive & (df.avg_lat_ms >= 0)]
    log.info("Dropped %d rows with invalid values", before - len(df))
    return df


def load(df, engine):
    """Rebuild the schema and load parent tables before child tables."""
    regions = pd.DataFrame({"region_id": range(1, len(REGIONS) + 1), "name": list(REGIONS)})
    tiles = df.drop_duplicates("quadkey")[["quadkey", "region_id", "tile_x", "tile_y"]]
    tiles = tiles.rename(columns={"tile_x": "lon", "tile_y": "lat"})
    facts = df[["quadkey", "period"] + METRICS]

    with open("schema.sql") as f:
        schema = f.read()

    with engine.begin() as conn:  # one transaction: all or nothing
        conn.execute(text(schema))
        for name, table in [("regions", regions), ("tiles", tiles), ("measurements", facts)]:
            table.to_sql(name, conn, if_exists="append", index=False,
                         method="multi", chunksize=5000)
            log.info("Loaded %d rows into %s", len(table), name)


def main():
    files = sorted(glob.glob("data/*.parquet"))
    if not files:
        raise SystemExit("No parquet files in data/. See README.")
    df = clean(pd.concat([extract(f) for f in files], ignore_index=True))
    load(df, create_engine(DB_URL))


if __name__ == "__main__":
    main()
