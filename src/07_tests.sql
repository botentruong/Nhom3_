\set ON_ERROR_STOP on
\pset pager off
SET search_path TO quan_ly_sinh_vien, public;

\echo '=== A. KIỂM THỬ FUNCTION: mỗi hàm có ca hợp lệ và ca vi phạm ==='

\echo '[F1-HOP-LE] fn_xep_loai(8.75), mong đợi A'
SELECT fn_xep_loai(8.75) AS ket_qua_thuc_te;

\echo '[F1-VI-PHAM] fn_xep_loai(11), mong đợi lỗi 22023'
DO $$
BEGIN
    BEGIN
        PERFORM fn_xep_loai(11);
        RAISE EXCEPTION 'TEST FAILED: hàm đã chấp nhận điểm 11.';
    EXCEPTION
        WHEN SQLSTATE '22023' THEN
            RAISE NOTICE 'PASS F1-VI-PHAM: %', SQLERRM;
    END;
END;
$$;

\echo '[F2-HOP-LE] GPA sinh viên 1 trong học kỳ 1'
SELECT fn_tinh_gpa_hoc_ky(1, 1) AS gpa_thuc_te;

\echo '[F2-VI-PHAM] sinh viên không tồn tại, mong đợi P0002'
DO $$
BEGIN
    BEGIN
        PERFORM fn_tinh_gpa_hoc_ky(99999, 1);
        RAISE EXCEPTION 'TEST FAILED: hàm đã chấp nhận sinh viên không tồn tại.';
    EXCEPTION
        WHEN SQLSTATE 'P0002' THEN
            RAISE NOTICE 'PASS F2-VI-PHAM: %', SQLERRM;
    END;
END;
$$;

\echo '[F3-HOP-LE] bảng điểm sinh viên 1, mong đợi 4 dòng'
SELECT * FROM fn_bang_diem_sinh_vien(1, 1);

\echo '[F3-VI-PHAM] bảng điểm sinh viên không tồn tại, mong đợi P0002'
DO $$
BEGIN
    BEGIN
        PERFORM * FROM fn_bang_diem_sinh_vien(99999, NULL);
        RAISE EXCEPTION 'TEST FAILED: hàm đã chấp nhận sinh viên không tồn tại.';
    EXCEPTION
        WHEN SQLSTATE 'P0002' THEN
            RAISE NOTICE 'PASS F3-VI-PHAM: %', SQLERRM;
    END;
END;
$$;

\echo '=== B. KIỂM THỬ TRIGGER INSERT/DELETE Ở HỌC KỲ ĐANG MỞ ==='

INSERT INTO dang_ky_hoc (sinh_vien_id, lop_hoc_phan_id, ngay_dang_ky, trang_thai)
VALUES (61, 21, CURRENT_DATE, 'HOAN_THANH')
RETURNING dang_ky_id AS dk_mo_id \gset

\echo '[T-AUDIT-HOP-LE] INSERT bảng điểm hợp lệ; mong đợi nhật ký INSERT'
INSERT INTO bang_diem_hoc_ky
    (dang_ky_id, diem_chuyen_can, diem_giua_ky, diem_cuoi_ky)
VALUES (:dk_mo_id, 8.0, 7.5, 9.0)
RETURNING bang_diem_id AS bd_mo_id, diem_tk AS diem_tk_insert \gset

SELECT nhat_ky_id, hanh_dong, bang_diem_id, ly_do
FROM nhat_ky_sua_diem
WHERE bang_diem_id = :bd_mo_id
ORDER BY nhat_ky_id;

\echo '[T-AUDIT-VI-PHAM] INSERT điểm 12; mong đợi CHECK lỗi và không có nhật ký'
DO $$
DECLARE
    v_dang_ky_id bigint;
BEGIN
    INSERT INTO dang_ky_hoc (sinh_vien_id, lop_hoc_phan_id, ngay_dang_ky, trang_thai)
    VALUES (62, 22, CURRENT_DATE, 'HOAN_THANH')
    RETURNING dang_ky_id INTO v_dang_ky_id;

    BEGIN
        INSERT INTO bang_diem_hoc_ky
            (dang_ky_id, diem_chuyen_can, diem_giua_ky, diem_cuoi_ky)
        VALUES (v_dang_ky_id, 12.0, 7.0, 8.0);
        RAISE EXCEPTION 'TEST FAILED: bảng đã chấp nhận điểm 12.';
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS T-AUDIT-VI-PHAM: %', SQLERRM;
    END;
END;
$$;

\echo '[T-DELETE-HOP-LE] xóa ở học kỳ mở, có lý do; mong đợi nhật ký DELETE'
BEGIN;
SELECT set_config('app.nguoi_thuc_hien', 'Nguyễn Hữu Trường', true);
SELECT set_config('app.ly_do_sua_diem', 'Hủy bản ghi nhập nhầm trước khóa sổ', true);
DELETE FROM bang_diem_hoc_ky WHERE bang_diem_id = :bd_mo_id;
COMMIT;

SELECT nhat_ky_id, hanh_dong, bang_diem_id, ly_do
FROM nhat_ky_sua_diem
WHERE bang_diem_id = :bd_mo_id
ORDER BY nhat_ky_id;

\echo '=== C. KIỂM THỬ PROCEDURE KHÓA SỔ ==='

\echo '[P1-HOP-LE] khóa học kỳ 1; mong đợi KHOA_SO'
CALL sp_khoa_so_hoc_ky(1, 'Nguyễn Thanh Nguyên', 'Đã đối soát đủ 240 bảng điểm');
SELECT hoc_ky_id, trang_thai, nguoi_khoa, khoa_so_luc IS NOT NULL AS da_ghi_thoi_diem
FROM hoc_ky WHERE hoc_ky_id = 1;

\echo '[P1-VI-PHAM] khóa lần hai; mong đợi lỗi'
DO $$
BEGIN
    BEGIN
        CALL sp_khoa_so_hoc_ky(1, 'Nguyễn Thanh Nguyên', 'Khóa lại');
        RAISE EXCEPTION 'TEST FAILED: thủ tục cho phép khóa lần hai.';
    EXCEPTION
        WHEN raise_exception THEN
            RAISE NOTICE 'PASS P1-VI-PHAM: %', SQLERRM;
    END;
END;
$$;

\echo '=== D. KIỂM THỬ PROCEDURE MỞ ĐỢT VÀ TRIGGER YÊU CẦU PHÚC KHẢO ==='

\echo '[P2-VI-PHAM] ngày kết thúc trước ngày bắt đầu; mong đợi 22023'
DO $$
DECLARE
    v_dot_id bigint;
BEGIN
    BEGIN
        CALL sp_mo_dot_phuc_khao(
            1, CURRENT_DATE + 2, CURRENT_DATE - 2,
            'Lê Anh Hảo', 'Kiểm thử khoảng ngày sai', v_dot_id
        );
        RAISE EXCEPTION 'TEST FAILED: thủ tục chấp nhận khoảng ngày sai.';
    EXCEPTION
        WHEN SQLSTATE '22023' THEN
            RAISE NOTICE 'PASS P2-VI-PHAM: %', SQLERRM;
    END;
END;
$$;

\echo '[P2-HOP-LE] mở đợt bao quanh ngày hiện tại; mong đợi trả về mã đợt'
CALL sp_mo_dot_phuc_khao(
    1, CURRENT_DATE - 1, CURRENT_DATE + 7,
    'Lê Anh Hảo', 'Mở đợt phúc khảo có kiểm soát theo DT22', NULL
);
SELECT max(dot_phuc_khao_id) AS dot_id FROM dot_phuc_khao WHERE hoc_ky_id = 1 \gset
SELECT * FROM dot_phuc_khao WHERE dot_phuc_khao_id = :dot_id;

\echo '[T-YEU-CAU-VI-PHAM] ngày gửi ngoài thời hạn; mong đợi CHECK lỗi từ BEFORE trigger'
DO $$
BEGIN
    BEGIN
        INSERT INTO yeu_cau_phuc_khao
            (dot_phuc_khao_id, bang_diem_id, ly_do_sinh_vien, ngay_gui)
        VALUES (
            (SELECT max(dot_phuc_khao_id) FROM dot_phuc_khao WHERE hoc_ky_id = 1),
            1,
            'Đề nghị kiểm tra lại điểm cuối kỳ vì có sai lệch',
            CURRENT_DATE + 30
        );
        RAISE EXCEPTION 'TEST FAILED: trigger chấp nhận ngày gửi ngoài hạn.';
    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS T-YEU-CAU-VI-PHAM: %', SQLERRM;
    END;
END;
$$;

\echo '[T-YEU-CAU-HOP-LE] yêu cầu đúng học kỳ và đúng hạn'
INSERT INTO yeu_cau_phuc_khao
    (dot_phuc_khao_id, bang_diem_id, ly_do_sinh_vien)
VALUES
    (:dot_id, 1, 'Đề nghị đối chiếu lại bài thi cuối kỳ và cập nhật điểm')
RETURNING yeu_cau_id AS yc_hop_le_id \gset

UPDATE yeu_cau_phuc_khao
   SET trang_thai = 'DA_DUYET',
       nguoi_duyet = 'Lê Anh Hảo',
       duyet_luc = clock_timestamp()
 WHERE yeu_cau_id = :yc_hop_le_id;

SELECT yeu_cau_id, bang_diem_id, trang_thai, ngay_gui
FROM yeu_cau_phuc_khao WHERE yeu_cau_id = :yc_hop_le_id;

\echo '=== E. KIỂM THỬ SỬA ĐIỂM SAU KHÓA SỔ VÀ NHẬT KÝ ==='

\echo '[P3-HOP-LE / T-GUARD-HOP-LE] sửa qua thủ tục, có yêu cầu duyệt và lý do'
CALL sp_cap_nhat_diem_phuc_khao(
    :yc_hop_le_id, 8.0, 7.5, 9.0,
    'Hoàng Hải Anh', 'Điều chỉnh theo biên bản chấm phúc khảo số PK-01', NULL
);

SELECT bang_diem_id, diem_chuyen_can, diem_giua_ky, diem_cuoi_ky, diem_tk
FROM bang_diem_hoc_ky WHERE bang_diem_id = 1;

SELECT nhat_ky_id,
       hanh_dong,
       du_lieu_cu ->> 'diem_tk' AS diem_tk_cu,
       du_lieu_moi ->> 'diem_tk' AS diem_tk_moi,
       ly_do,
       nguoi_thuc_hien
FROM nhat_ky_sua_diem
WHERE bang_diem_id = 1
ORDER BY nhat_ky_id;

\echo '[P3-VI-PHAM] yêu cầu chưa duyệt; mong đợi lỗi'
INSERT INTO yeu_cau_phuc_khao
    (dot_phuc_khao_id, bang_diem_id, ly_do_sinh_vien)
VALUES
    (:dot_id, 2, 'Đề nghị kiểm tra điểm giữa kỳ do chưa khớp biên bản')
RETURNING yeu_cau_id AS yc_cho_duyet_id \gset

DO $$
DECLARE
    v_diem numeric;
    v_yc bigint;
BEGIN
    SELECT max(yeu_cau_id)
      INTO v_yc
      FROM yeu_cau_phuc_khao
     WHERE bang_diem_id = 2
       AND trang_thai = 'CHO_DUYET';

    BEGIN
        CALL sp_cap_nhat_diem_phuc_khao(
            v_yc, 8.0, 8.0, 8.0,
            'Hoàng Hải Anh', 'Thử sửa khi yêu cầu chưa được duyệt', v_diem
        );
        RAISE EXCEPTION 'TEST FAILED: thủ tục chấp nhận yêu cầu chưa duyệt.';
    EXCEPTION
        WHEN raise_exception THEN
            RAISE NOTICE 'PASS P3-VI-PHAM: %', SQLERRM;
    END;
END;
$$;

\echo '[T-GUARD-VI-PHAM-UPDATE] UPDATE trực tiếp sau khóa sổ, thiếu lý do; mong đợi lỗi'
DO $$
BEGIN
    BEGIN
        UPDATE bang_diem_hoc_ky SET diem_cuoi_ky = 5.0 WHERE bang_diem_id = 3;
        RAISE EXCEPTION 'TEST FAILED: trigger cho sửa trực tiếp sau khóa sổ.';
    EXCEPTION
        WHEN raise_exception THEN
            RAISE NOTICE 'PASS T-GUARD-VI-PHAM-UPDATE: %', SQLERRM;
    END;
END;
$$;

\echo '[T-GUARD-VI-PHAM-DELETE] DELETE sau khóa sổ; mong đợi lỗi'
DO $$
BEGIN
    BEGIN
        DELETE FROM bang_diem_hoc_ky WHERE bang_diem_id = 3;
        RAISE EXCEPTION 'TEST FAILED: trigger cho xóa sau khóa sổ.';
    EXCEPTION
        WHEN raise_exception THEN
            RAISE NOTICE 'PASS T-GUARD-VI-PHAM-DELETE: %', SQLERRM;
    END;
END;
$$;

\echo '=== F. ĐỐI SOÁT SAU KIỂM THỬ ==='
REFRESH MATERIALIZED VIEW mv_thong_ke_hoc_ky;

SELECT 'khoa >= 20' AS tieu_chi, count(*) AS thuc_te, count(*) >= 20 AS dat FROM khoa
UNION ALL
SELECT 'bang_diem >= 200', count(*), count(*) >= 200 FROM bang_diem_hoc_ky
UNION ALL
SELECT 'procedure >= 3', count(*), count(*) >= 3
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'quan_ly_sinh_vien' AND p.prokind = 'p'
UNION ALL
SELECT 'function nguoi dung >= 3', count(*), count(*) >= 3
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'quan_ly_sinh_vien' AND p.prokind = 'f' AND p.proname LIKE 'fn_%'
UNION ALL
SELECT 'trigger >= 3', count(*), count(*) >= 3
FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'quan_ly_sinh_vien' AND NOT t.tgisinternal;

SELECT 'Hoàn thành 07_tests.sql' AS ket_luan,
       clock_timestamp() AS thoi_diem,
       current_setting('server_version') AS postgresql_version;


