-- Write each query yourself under its question.

-- 1. JOIN + GROUP BY: average download speed (Mbps) per region per quarter.
select r.name as region,
       m.period as period,
       round(avg(m.avg_d_kbps / 1000), 2) as avg_download_mbps
from measurements m
join tiles t on m.quadkey = t.quadkey
join regions r on t.region_id = r.region_id
group by r.name, m.period
order by r.name, m.period;

-- 2. HAVING: regions with more than 1000 tiles.
select r.name as region,
       count(*) as tile_count
from tiles t
join regions r on t.region_id = r.region_id
group by r.name
having count(*) > 1000
order by tile_count desc;

-- 3. Weighted average: download speed per region, weighted by tests.
select r.name as region,
       round(sum(m.avg_d_kbps * m.tests) / sum(m.tests) / 1000, 2) as weighted_avg_download_mbps
from measurements m
join tiles t on m.quadkey = t.quadkey
join regions r on t.region_id = r.region_id
group by r.name
order by weighted_avg_download_mbps desc;


-- 4. Subquery: tiles faster than their own region's average.
with x as (
    select t.quadkey, r.name as region, m.period, m.avg_d_kbps,
           avg(m.avg_d_kbps) over (partition by r.name, m.period) as region_avg
    from measurements m
    join tiles t on m.quadkey = t.quadkey
    join regions r on t.region_id = r.region_id
)
select * from x where avg_d_kbps > region_avg;

-- 5. ROW_NUMBER: 5 slowest tiles in each region (at least 10 tests).
with ranked_tiles as (
    select t.quadkey, r.name as region, m.period, round(m.avg_d_kbps / 1000.0, 2) as download_mbps,
           row_number() over (partition by r.name order by round(m.avg_d_kbps / 1000.0, 2)) as rn
    from measurements m
    join tiles t on m.quadkey = t.quadkey
    join regions r on t.region_id = r.region_id
    where m.tests >= 10
)
select * from ranked_tiles where rn <= 5;

-- 6. CTE + LAG: tiles whose speed dropped most between quarters.
with ranked_tiles as (
    select t.quadkey, r.name as region, m.period, round(m.avg_d_kbps / 1000.0, 2) as download_mbps,
           lag(round(m.avg_d_kbps / 1000.0, 2)) over (partition by t.quadkey order by m.period) as prev_download_mbps
    from measurements m
    join tiles t on m.quadkey = t.quadkey
    join regions r on t.region_id = r.region_id
    where m.tests >= 10
)
select quadkey, region, period, download_mbps, prev_download_mbps,
       round(download_mbps - prev_download_mbps, 2) as speed_drop
from ranked_tiles
where prev_download_mbps is not null
order by speed_drop asc
limit 10;

-- 7. CASE: count of good / fair / poor latency tiles per region.
select r.name as region,
       sum(case when m.avg_lat_ms < 50 then 1 else 0 end) as good_latency_count,
       sum(case when m.avg_lat_ms >= 50 and m.avg_lat_ms < 100 then 1 else 0 end) as fair_latency_count,
       sum(case when m.avg_lat_ms >= 100 then 1 else 0 end) as poor_latency_count
from measurements m
join tiles t on m.quadkey = t.quadkey
join regions r on t.region_id = r.region_id
group by r.name
order by region;
