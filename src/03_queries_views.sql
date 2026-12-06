\set ON_ERROR_STOP on
SET search_path TO quan_ly_sinh_vien, public;

CREATE OR REPLACE VIEW v_bang_diem_chi_tiet AS
SELECT bd.bang_diem_id,
       sv.ma_sinh_vien,
       sv.ho_ten,
       hp.ma_hoc_phan,
       hp.ten_hoc_phan,
       hk.ma_hoc_ky,
       bd.diem_chuyen_can,
       bd.diem_giua_ky,
       bd.diem_cuoi_ky,
       bd.diem_tk,
       CASE
           WHEN bd.diem_tk >= 8.5 THEN 'A'
           WHEN bd.diem_tk >= 7.0 THEN 'B'
           WHEN bd.diem_tk >= 5.5 THEN 'C'
           WHEN bd.diem_tk >= 4.0 THEN 'D'
           ELSE 'F'
       END AS xep_loai
FROM bang_diem_hoc_ky AS bd
JOIN dang_ky_hoc AS dk ON dk.dang_ky_id = bd.dang_ky_id
JOIN sinh_vien AS sv ON sv.sinh_vien_id = dk.sinh_vien_id
JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
JOIN hoc_phan AS hp ON hp.hoc_phan_id = lhp.hoc_phan_id
JOIN hoc_ky AS hk ON hk.hoc_ky_id = lhp.hoc_ky_id;

CREATE OR REPLACE VIEW v_tong_hop_hoc_phan AS
SELECT hk.ma_hoc_ky,
       hp.ma_hoc_phan,
       hp.ten_hoc_phan,
       count(*) AS so_bai,
       round(avg(bd.diem_tk), 2) AS diem_trung_binh,
       count(*) FILTER (WHERE bd.diem_tk < 4.0) AS so_khong_dat,
       round(100.0 * count(*) FILTER (WHERE bd.diem_tk >= 4.0) / count(*), 2) AS ty_le_dat
FROM bang_diem_hoc_ky AS bd
JOIN dang_ky_hoc AS dk ON dk.dang_ky_id = bd.dang_ky_id
JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
JOIN hoc_phan AS hp ON hp.hoc_phan_id = lhp.hoc_phan_id
JOIN hoc_ky AS hk ON hk.hoc_ky_id = lhp.hoc_ky_id
GROUP BY hk.ma_hoc_ky, hp.ma_hoc_phan, hp.ten_hoc_phan;

DROP MATERIALIZED VIEW IF EXISTS mv_thong_ke_hoc_ky;
CREATE MATERIALIZED VIEW mv_thong_ke_hoc_ky AS
SELECT hk.hoc_ky_id,
       hk.ma_hoc_ky,
       count(DISTINCT dk.sinh_vien_id) AS so_sinh_vien,
       count(bd.bang_diem_id) AS so_bang_diem,
       round(avg(bd.diem_tk), 2) AS diem_trung_binh,
       count(*) FILTER (WHERE bd.diem_tk < 4.0) AS so_khong_dat
FROM hoc_ky AS hk
LEFT JOIN lop_hoc_phan AS lhp ON lhp.hoc_ky_id = hk.hoc_ky_id
LEFT JOIN dang_ky_hoc AS dk ON dk.lop_hoc_phan_id = lhp.lop_hoc_phan_id
LEFT JOIN bang_diem_hoc_ky AS bd ON bd.dang_ky_id = dk.dang_ky_id
GROUP BY hk.hoc_ky_id, hk.ma_hoc_ky
WITH DATA;

CREATE UNIQUE INDEX uq_mv_thong_ke_hoc_ky ON mv_thong_ke_hoc_ky(hoc_ky_id);

-- Q1. JOIN: bảng điểm chi tiết phục vụ tra cứu nghiệp vụ.
SELECT ma_sinh_vien, ho_ten, ma_hoc_phan, diem_tk, xep_loai
FROM v_bang_diem_chi_tiet
ORDER BY ma_sinh_vien, ma_hoc_phan
LIMIT 12;

-- Q2. Truy vấn lồng tương quan: điểm cao hơn trung bình cùng lớp học phần.
SELECT sv.ma_sinh_vien, hp.ma_hoc_phan, bd.diem_tk
FROM bang_diem_hoc_ky AS bd
JOIN dang_ky_hoc AS dk ON dk.dang_ky_id = bd.dang_ky_id
JOIN sinh_vien AS sv ON sv.sinh_vien_id = dk.sinh_vien_id
JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
JOIN hoc_phan AS hp ON hp.hoc_phan_id = lhp.hoc_phan_id
WHERE bd.diem_tk > (
    SELECT avg(bd2.diem_tk)
    FROM bang_diem_hoc_ky AS bd2
    JOIN dang_ky_hoc AS dk2 ON dk2.dang_ky_id = bd2.dang_ky_id
    WHERE dk2.lop_hoc_phan_id = dk.lop_hoc_phan_id
)
ORDER BY hp.ma_hoc_phan, bd.diem_tk DESC
LIMIT 12;

-- Q3. GROUP BY/HAVING: học phần có ít nhất 10 bài và trung bình dưới 7,0.
SELECT hp.ma_hoc_phan,
       count(*) AS so_bai,
       round(avg(bd.diem_tk), 2) AS diem_trung_binh
FROM bang_diem_hoc_ky AS bd
JOIN dang_ky_hoc AS dk ON dk.dang_ky_id = bd.dang_ky_id
JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
JOIN hoc_phan AS hp ON hp.hoc_phan_id = lhp.hoc_phan_id
GROUP BY hp.ma_hoc_phan
HAVING count(*) >= 10 AND avg(bd.diem_tk) < 7.0
ORDER BY diem_trung_binh;

-- Q4. Phép toán tập hợp: sinh viên có điểm F hoặc có yêu cầu phúc khảo.
SELECT DISTINCT sv.ma_sinh_vien, 'DIEM_F'::text AS nguon
FROM sinh_vien AS sv
JOIN dang_ky_hoc AS dk ON dk.sinh_vien_id = sv.sinh_vien_id
JOIN bang_diem_hoc_ky AS bd ON bd.dang_ky_id = dk.dang_ky_id
WHERE bd.diem_tk < 4.0
UNION
SELECT DISTINCT sv.ma_sinh_vien, 'PHUC_KHAO'::text AS nguon
FROM sinh_vien AS sv
JOIN dang_ky_hoc AS dk ON dk.sinh_vien_id = sv.sinh_vien_id
JOIN bang_diem_hoc_ky AS bd ON bd.dang_ky_id = dk.dang_ky_id
JOIN yeu_cau_phuc_khao AS yc ON yc.bang_diem_id = bd.bang_diem_id
ORDER BY ma_sinh_vien, nguon;

-- Q5. CTE và hàm cửa sổ: xếp hạng điểm trong từng học phần.
WITH diem_xep_hang AS (
    SELECT hp.ma_hoc_phan,
           sv.ma_sinh_vien,
           bd.diem_tk,
           dense_rank() OVER (
               PARTITION BY hp.hoc_phan_id
               ORDER BY bd.diem_tk DESC
           ) AS thu_hang
    FROM bang_diem_hoc_ky AS bd
    JOIN dang_ky_hoc AS dk ON dk.dang_ky_id = bd.dang_ky_id
    JOIN sinh_vien AS sv ON sv.sinh_vien_id = dk.sinh_vien_id
    JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
    JOIN hoc_phan AS hp ON hp.hoc_phan_id = lhp.hoc_phan_id
)
SELECT *
FROM diem_xep_hang
WHERE thu_hang <= 3
ORDER BY ma_hoc_phan, thu_hang, ma_sinh_vien
LIMIT 15;

-- Q6. Truy vấn phục vụ kiểm toán thay đổi điểm.
SELECT nk.bang_diem_id,
       nk.hanh_dong,
       nk.du_lieu_cu ->> 'diem_tk' AS diem_tk_cu,
       nk.du_lieu_moi ->> 'diem_tk' AS diem_tk_moi,
       nk.ly_do,
       nk.nguoi_thuc_hien,
       nk.thoi_diem
FROM nhat_ky_sua_diem AS nk
ORDER BY nk.thoi_diem DESC
LIMIT 20;

-- Q7. Khung nhìn tổng hợp.
SELECT * FROM v_tong_hop_hoc_phan
ORDER BY ma_hoc_ky, ma_hoc_phan
LIMIT 12;

-- Q8. Khung nhìn vật hóa; REFRESH sau khi có thay đổi lớn.
REFRESH MATERIALIZED VIEW mv_thong_ke_hoc_ky;
SELECT * FROM mv_thong_ke_hoc_ky ORDER BY hoc_ky_id;

