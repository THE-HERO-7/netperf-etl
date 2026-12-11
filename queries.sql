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

-- 3. Weighted average: download speed per region, weighted by tests.

-- 4. LEFT JOIN: tiles that have data in only one quarter.

-- 5. Subquery: tiles faster than their own region's average.

-- 6. ROW_NUMBER: 5 slowest tiles in each region (at least 10 tests).

-- 7. CTE + LAG: tiles whose speed dropped most between quarters.

-- 8. CASE: count of good / fair / poor latency tiles per region.
