
CREATE OR REPLACE VIEW v_bang_diem_chi_tiet AS
SELECT d.ma_diem, sv.ma_sv, sv.ho_ten, l.ma_lop, k.ten_khoa,
       m.ma_mon, m.ten_mon, m.so_tin_chi,
       hk.ma_hk, hk.ten_hk, hk.nam_hoc, hk.da_khoa_so,
       d.diem_qt, d.diem_gk, d.diem_ck, d.diem_tk, d.lan_hoc
FROM diem d
JOIN sinh_vien sv ON sv.ma_sv = d.ma_sv
JOIN lop l        ON l.ma_lop = sv.ma_lop
JOIN khoa k       ON k.ma_khoa = l.ma_khoa
JOIN mon_hoc m    ON m.ma_mon = d.ma_mon
JOIN hoc_ky hk    ON hk.ma_hk = d.ma_hk;


CREATE MATERIALIZED VIEW mv_thong_ke_hoc_ky AS
SELECT hk.ma_hk, m.ma_mon, m.ten_mon,
       count(*)                                  AS so_sv,
       round(avg(d.diem_tk), 2)                  AS diem_tb,
       count(*) FILTER (WHERE d.diem_tk < 4)     AS so_rot
FROM diem d
JOIN hoc_ky hk ON hk.ma_hk = d.ma_hk
JOIN mon_hoc m ON m.ma_mon = d.ma_mon
GROUP BY hk.ma_hk, m.ma_mon, m.ten_mon
WITH DATA;


CREATE UNIQUE INDEX uq_mv_thong_ke_hoc_ky ON mv_thong_ke_hoc_ky(ma_hk, ma_mon);

SELECT ho_ten, ten_mon, diem_qt, diem_gk, diem_ck, diem_tk
FROM v_bang_diem_chi_tiet
WHERE ma_lop = 'CNTT01' AND ma_hk = 1
ORDER BY ho_ten, ten_mon;


SELECT sv.ma_sv, sv.ho_ten, round(avg(d.diem_tk), 2) AS diem_tb
FROM sinh_vien sv JOIN diem d ON d.ma_sv = sv.ma_sv
GROUP BY sv.ma_sv, sv.ho_ten
HAVING avg(d.diem_tk) > (SELECT avg(diem_tk) FROM diem)
ORDER BY diem_tb DESC;

-- Q3 (GROUP BY / HAVING): Môn có tỷ lệ rớt > 15% (tối thiểu 5 lượt học)
SELECT m.ma_mon, m.ten_mon, count(*) AS so_luot,
       round(100.0 * count(*) FILTER (WHERE d.diem_tk < 4) / count(*), 1) AS ty_le_rot
FROM diem d JOIN mon_hoc m ON m.ma_mon = d.ma_mon
GROUP BY m.ma_mon, m.ten_mon
HAVING count(*) >= 5
   AND 100.0 * count(*) FILTER (WHERE d.diem_tk < 4) / count(*) > 15
ORDER BY ty_le_rot DESC;

-- Q4 (phép toán tập hợp): Sinh viên vừa từng có môn rớt, vừa có môn đạt >= 8.5
SELECT ma_sv FROM diem WHERE diem_tk < 4
INTERSECT
SELECT ma_sv FROM diem WHERE diem_tk >= 8.5
ORDER BY ma_sv;

-- Q5 (CTE + window RANK): Top 3 điểm TB (trọng số tín chỉ) của từng lớp
WITH gpa AS (
  SELECT sv.ma_sv, sv.ho_ten, sv.ma_lop,
         round(sum(d.diem_tk * m.so_tin_chi) / sum(m.so_tin_chi), 2) AS gpa10
  FROM sinh_vien sv
  JOIN diem d ON d.ma_sv = sv.ma_sv
  JOIN mon_hoc m ON m.ma_mon = d.ma_mon
  GROUP BY sv.ma_sv, sv.ho_ten, sv.ma_lop
), xep_hang AS (
  SELECT *, RANK() OVER (PARTITION BY ma_lop ORDER BY gpa10 DESC) AS hang
  FROM gpa
)
SELECT ma_lop, hang, ma_sv, ho_ten, gpa10
FROM xep_hang WHERE hang <= 3
ORDER BY ma_lop, hang;

-- Q6 (JOIN nhiều bảng + GROUP BY): Điểm TB và số SV theo khoa và học kỳ
SELECT k.ten_khoa, hk.nam_hoc, hk.ten_hk,
       count(DISTINCT d.ma_sv) AS so_sv,
       round(avg(d.diem_tk), 2) AS diem_tb
FROM diem d
JOIN sinh_vien sv ON sv.ma_sv = d.ma_sv
JOIN lop l ON l.ma_lop = sv.ma_lop
JOIN khoa k ON k.ma_khoa = l.ma_khoa
JOIN hoc_ky hk ON hk.ma_hk = d.ma_hk
GROUP BY k.ten_khoa, hk.nam_hoc, hk.ten_hk, hk.ma_hk
ORDER BY k.ten_khoa, hk.ma_hk;
