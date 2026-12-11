DROP TABLE IF EXISTS measurements, tiles, regions;

CREATE TABLE regions (
    region_id  INT PRIMARY KEY,
    name       TEXT NOT NULL UNIQUE
);

CREATE TABLE tiles (
    quadkey    TEXT PRIMARY KEY,
    region_id  INT NOT NULL REFERENCES regions,
    lon        DOUBLE PRECISION NOT NULL,
    lat        DOUBLE PRECISION NOT NULL
);

CREATE TABLE measurements (
    quadkey     TEXT NOT NULL REFERENCES tiles,
    period      DATE NOT NULL,
    avg_d_kbps  INT NOT NULL CHECK (avg_d_kbps > 0),
    avg_u_kbps  INT NOT NULL CHECK (avg_u_kbps > 0),
    avg_lat_ms  INT NOT NULL CHECK (avg_lat_ms >= 0),
    tests       INT NOT NULL CHECK (tests > 0),
    devices     INT NOT NULL CHECK (devices > 0),
    PRIMARY KEY (quadkey, period)
);
