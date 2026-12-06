\set ON_ERROR_STOP on
SET search_path TO quan_ly_sinh_vien, public;

INSERT INTO khoa (ma_khoa, ten_khoa, email) VALUES
('K01', 'Khoa Toán - Tin', 'toantin@ued.udn.vn'),
('K02', 'Khoa Tin học', 'tinhoc@ued.udn.vn'),
('K03', 'Khoa Vật lý', 'vatly@ued.udn.vn'),
('K04', 'Khoa Hóa học', 'hoahoc@ued.udn.vn'),
('K05', 'Khoa Sinh - Môi trường', 'sinhmoitruong@ued.udn.vn'),
('K06', 'Khoa Ngữ văn', 'nguvan@ued.udn.vn'),
('K07', 'Khoa Lịch sử', 'lichsu@ued.udn.vn'),
('K08', 'Khoa Địa lý', 'dialy@ued.udn.vn'),
('K09', 'Khoa Giáo dục chính trị', 'gdct@ued.udn.vn'),
('K10', 'Khoa Tâm lý - Giáo dục', 'tamlygiaoduc@ued.udn.vn'),
('K11', 'Khoa Giáo dục tiểu học', 'tieuhoc@ued.udn.vn'),
('K12', 'Khoa Giáo dục mầm non', 'mamnon@ued.udn.vn'),
('K13', 'Khoa Giáo dục thể chất', 'thechat@ued.udn.vn'),
('K14', 'Khoa Ngoại ngữ', 'ngoaingu@ued.udn.vn'),
('K15', 'Khoa Nghệ thuật', 'nghethuat@ued.udn.vn'),
('K16', 'Khoa Quản lý giáo dục', 'qlgd@ued.udn.vn'),
('K17', 'Khoa Công nghệ giáo dục', 'cngd@ued.udn.vn'),
('K18', 'Khoa Khoa học dữ liệu', 'khocdulieu@ued.udn.vn'),
('K19', 'Khoa Giáo dục đặc biệt', 'gddb@ued.udn.vn'),
('K20', 'Khoa Giáo dục quốc phòng', 'gdqp@ued.udn.vn');

INSERT INTO lop (ma_lop, ten_lop, khoa_id, nien_khoa)
SELECT '24CNTT' || lpad(g::text, 2, '0'),
       'Công nghệ thông tin ' || g,
       ((g - 1) % 4) + 1,
       '2024-2028'
FROM generate_series(1, 24) AS g;

INSERT INTO sinh_vien (ma_sinh_vien, ho_ten, ngay_sinh, email, lop_id)
SELECT 'SV' || lpad(g::text, 3, '0'),
       'Sinh viên minh họa ' || lpad(g::text, 3, '0'),
       date '2005-01-01' + ((g * 17) % 700),
       'sv' || lpad(g::text, 3, '0') || '@sv.ued.udn.vn',
       ((g - 1) % 24) + 1
FROM generate_series(1, 80) AS g;

INSERT INTO giang_vien (ma_giang_vien, ho_ten, email, khoa_id)
SELECT 'GV' || lpad(g::text, 3, '0'),
       'Giảng viên minh họa ' || lpad(g::text, 3, '0'),
       'gv' || lpad(g::text, 3, '0') || '@ued.udn.vn',
       ((g - 1) % 20) + 1
FROM generate_series(1, 30) AS g;

INSERT INTO hoc_ky (ma_hoc_ky, ten_hoc_ky, ngay_bat_dau, ngay_ket_thuc) VALUES
('HK1-2026', 'Học kỳ 1 năm học 2025-2026', date '2026-01-05', date '2026-05-30'),
('HK2-2026', 'Học kỳ 2 năm học 2025-2026', date '2026-06-15', date '2026-10-30'),
('HK1-2027', 'Học kỳ 1 năm học 2026-2027', date '2027-01-04', date '2027-05-29'),
('HK2-2027', 'Học kỳ 2 năm học 2026-2027', date '2027-06-14', date '2027-10-29');

INSERT INTO hoc_phan (ma_hoc_phan, ten_hoc_phan, so_tin_chi, khoa_id)
SELECT 'HP' || lpad(g::text, 3, '0'),
       CASE g
           WHEN 1 THEN 'Hệ quản trị cơ sở dữ liệu'
           WHEN 2 THEN 'Cơ sở dữ liệu'
           WHEN 3 THEN 'Lập trình hướng đối tượng'
           WHEN 4 THEN 'Cấu trúc dữ liệu và giải thuật'
           WHEN 5 THEN 'Mạng máy tính'
           ELSE 'Học phần minh họa ' || lpad(g::text, 2, '0')
       END,
       ((g - 1) % 4) + 2,
       ((g - 1) % 20) + 1
FROM generate_series(1, 30) AS g;

INSERT INTO lop_hoc_phan
    (ma_lop_hoc_phan, hoc_phan_id, hoc_ky_id, giang_vien_id, si_so_toi_da)
SELECT 'LHP-HK1-' || lpad(g::text, 2, '0'),
       ((g - 1) % 20) + 1,
       1,
       ((g - 1) % 30) + 1,
       45
FROM generate_series(1, 20) AS g
UNION ALL
SELECT 'LHP-HK2-' || lpad(g::text, 2, '0'),
       ((g + 9) % 30) + 1,
       2,
       ((g + 9) % 30) + 1,
       40
FROM generate_series(1, 10) AS g;

-- 60 sinh viên x 4 lớp học phần = 240 đăng ký giao dịch.
INSERT INTO dang_ky_hoc (sinh_vien_id, lop_hoc_phan_id, ngay_dang_ky, trang_thai)
SELECT s,
       ((s + k * 5 - 1) % 20) + 1,
       date '2026-01-02' + ((s + k) % 3),
       'HOAN_THANH'
FROM generate_series(1, 60) AS s
CROSS JOIN generate_series(0, 3) AS k;

-- 240 bảng điểm; diem_tk được PostgreSQL sinh tự động từ ba cột thành phần.
INSERT INTO bang_diem_hoc_ky
    (dang_ky_id, diem_chuyen_can, diem_giua_ky, diem_cuoi_ky)
SELECT dk.dang_ky_id,
       round((5.0 + ((dk.dang_ky_id * 7) % 51) / 10.0)::numeric, 1),
       round((4.0 + ((dk.dang_ky_id * 11) % 61) / 10.0)::numeric, 1),
       round((3.5 + ((dk.dang_ky_id * 13) % 66) / 10.0)::numeric, 1)
FROM dang_ky_hoc AS dk
ORDER BY dk.dang_ky_id;

ANALYZE;

SELECT 'khoa' AS bang, count(*) AS so_dong FROM khoa
UNION ALL SELECT 'sinh_vien', count(*) FROM sinh_vien
UNION ALL SELECT 'dang_ky_hoc', count(*) FROM dang_ky_hoc
UNION ALL SELECT 'bang_diem_hoc_ky', count(*) FROM bang_diem_hoc_ky;

