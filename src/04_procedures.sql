\set ON_ERROR_STOP on
SET search_path TO quan_ly_sinh_vien, public;

-- Tác giả: Nguyễn Thanh Nguyên
CREATE OR REPLACE PROCEDURE sp_khoa_so_hoc_ky(
    IN p_hoc_ky_id integer,
    IN p_nguoi_khoa varchar,
    IN p_ghi_chu text DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_trang_thai hoc_ky.trang_thai%TYPE;
    v_thieu_diem record;
    v_so_bang_diem integer;
BEGIN
    SELECT trang_thai
      INTO v_trang_thai
      FROM hoc_ky
     WHERE hoc_ky_id = p_hoc_ky_id
     FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION USING
            ERRCODE = 'P0002',
            MESSAGE = format('Không tìm thấy học kỳ %s.', p_hoc_ky_id);
    END IF;

    IF v_trang_thai <> 'MO' THEN
        RAISE EXCEPTION 'Học kỳ % đã khóa sổ, không thể khóa lần nữa.', p_hoc_ky_id;
    END IF;

    IF p_nguoi_khoa IS NULL OR length(btrim(p_nguoi_khoa)) < 3 THEN
        RAISE EXCEPTION USING
            ERRCODE = '22023',
            MESSAGE = 'Người khóa sổ phải được ghi rõ.';
    END IF;

    -- LOOP đáp ứng yêu cầu kiểm tra từng đăng ký chưa có bảng điểm.
    FOR v_thieu_diem IN
        SELECT dk.dang_ky_id, sv.ma_sinh_vien, lhp.ma_lop_hoc_phan
          FROM dang_ky_hoc AS dk
          JOIN sinh_vien AS sv ON sv.sinh_vien_id = dk.sinh_vien_id
          JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
          LEFT JOIN bang_diem_hoc_ky AS bd ON bd.dang_ky_id = dk.dang_ky_id
         WHERE lhp.hoc_ky_id = p_hoc_ky_id
           AND dk.trang_thai <> 'HUY'
           AND bd.bang_diem_id IS NULL
         ORDER BY dk.dang_ky_id
    LOOP
        RAISE EXCEPTION
            'Không thể khóa sổ: đăng ký % của % tại % chưa có điểm.',
            v_thieu_diem.dang_ky_id,
            v_thieu_diem.ma_sinh_vien,
            v_thieu_diem.ma_lop_hoc_phan;
    END LOOP;

    SELECT count(*)
      INTO v_so_bang_diem
      FROM bang_diem_hoc_ky AS bd
      JOIN dang_ky_hoc AS dk ON dk.dang_ky_id = bd.dang_ky_id
      JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
     WHERE lhp.hoc_ky_id = p_hoc_ky_id;

    IF v_so_bang_diem = 0 THEN
        RAISE EXCEPTION 'Không thể khóa sổ học kỳ không có bảng điểm.';
    END IF;

    BEGIN
        UPDATE hoc_ky
           SET trang_thai = 'KHOA_SO',
               khoa_so_luc = clock_timestamp(),
               nguoi_khoa = btrim(p_nguoi_khoa),
               ghi_chu = p_ghi_chu
         WHERE hoc_ky_id = p_hoc_ky_id;
    EXCEPTION
        WHEN OTHERS THEN
            RAISE NOTICE 'sp_khoa_so_hoc_ky thất bại: %', SQLERRM;
            RAISE;
    END;
END;
$$;

-- Tác giả: Lê Anh Hảo
CREATE OR REPLACE PROCEDURE sp_mo_dot_phuc_khao(
    IN p_hoc_ky_id integer,
    IN p_tu_ngay date,
    IN p_den_ngay date,
    IN p_nguoi_duyet varchar,
    IN p_ly_do text,
    INOUT p_dot_phuc_khao_id bigint DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_trang_thai hoc_ky.trang_thai%TYPE;
    v_so_dot_trung integer;
BEGIN
    SELECT trang_thai
      INTO v_trang_thai
      FROM hoc_ky
     WHERE hoc_ky_id = p_hoc_ky_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'Học kỳ không tồn tại.';
    END IF;

    IF v_trang_thai <> 'KHOA_SO' THEN
        RAISE EXCEPTION 'Chỉ mở phúc khảo sau khi học kỳ đã khóa sổ.';
    END IF;

    IF p_tu_ngay IS NULL OR p_den_ngay IS NULL OR p_den_ngay < p_tu_ngay THEN
        RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'Khoảng ngày phúc khảo không hợp lệ.';
    END IF;

    IF p_nguoi_duyet IS NULL OR length(btrim(p_nguoi_duyet)) < 3
       OR p_ly_do IS NULL OR length(btrim(p_ly_do)) < 10 THEN
        RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'Thiếu người duyệt hoặc lý do mở đợt.';
    END IF;

    SELECT count(*)
      INTO v_so_dot_trung
      FROM dot_phuc_khao
     WHERE hoc_ky_id = p_hoc_ky_id
       AND trang_thai = 'MO'
       AND daterange(tu_ngay, den_ngay, '[]') && daterange(p_tu_ngay, p_den_ngay, '[]');

    IF v_so_dot_trung > 0 THEN
        RAISE EXCEPTION 'Đã có đợt phúc khảo mở trùng thời gian.';
    END IF;

    INSERT INTO dot_phuc_khao
        (hoc_ky_id, tu_ngay, den_ngay, nguoi_duyet_mo, ly_do_mo)
    VALUES
        (p_hoc_ky_id, p_tu_ngay, p_den_ngay, btrim(p_nguoi_duyet), btrim(p_ly_do))
    RETURNING dot_phuc_khao_id INTO p_dot_phuc_khao_id;
EXCEPTION
    WHEN check_violation THEN
        RAISE EXCEPTION 'Không thể mở đợt phúc khảo: %', SQLERRM;
END;
$$;

-- Tác giả: Hoàng Hải Anh
CREATE OR REPLACE PROCEDURE sp_cap_nhat_diem_phuc_khao(
    IN p_yeu_cau_id bigint,
    IN p_diem_chuyen_can numeric,
    IN p_diem_giua_ky numeric,
    IN p_diem_cuoi_ky numeric,
    IN p_nguoi_sua varchar,
    IN p_ly_do text DEFAULT NULL,
    INOUT p_diem_tk_moi numeric DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_bang_diem_id bigint;
    v_trang_thai yeu_cau_phuc_khao.trang_thai%TYPE;
    v_trong_thoi_han boolean;
BEGIN
    SELECT yc.bang_diem_id,
           yc.trang_thai,
           current_date BETWEEN dpk.tu_ngay AND dpk.den_ngay
      INTO v_bang_diem_id, v_trang_thai, v_trong_thoi_han
      FROM yeu_cau_phuc_khao AS yc
      JOIN dot_phuc_khao AS dpk ON dpk.dot_phuc_khao_id = yc.dot_phuc_khao_id
     WHERE yc.yeu_cau_id = p_yeu_cau_id
       AND dpk.trang_thai = 'MO'
     FOR UPDATE OF yc;

    IF NOT FOUND THEN
        RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'Không tìm thấy yêu cầu trong đợt đang mở.';
    END IF;

    IF v_trang_thai <> 'DA_DUYET' OR NOT v_trong_thoi_han THEN
        RAISE EXCEPTION 'Yêu cầu chưa được duyệt hoặc đã ngoài thời hạn.';
    END IF;

    IF p_nguoi_sua IS NULL OR length(btrim(p_nguoi_sua)) < 3
       OR p_ly_do IS NULL OR length(btrim(p_ly_do)) < 10 THEN
        RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'Sửa điểm phải có người thực hiện và lý do từ 10 ký tự.';
    END IF;

    -- GUC cục bộ là ngữ cảnh tin cậy để BEFORE/AFTER trigger dùng chung trong giao dịch.
    PERFORM set_config('app.nguoi_thuc_hien', btrim(p_nguoi_sua), true);
    PERFORM set_config('app.ly_do_sua_diem', btrim(p_ly_do), true);

    BEGIN
        UPDATE bang_diem_hoc_ky
           SET diem_chuyen_can = p_diem_chuyen_can,
               diem_giua_ky = p_diem_giua_ky,
               diem_cuoi_ky = p_diem_cuoi_ky,
               ngay_cap_nhat = clock_timestamp()
         WHERE bang_diem_id = v_bang_diem_id
        RETURNING diem_tk INTO p_diem_tk_moi;

        UPDATE yeu_cau_phuc_khao
           SET trang_thai = 'DA_XU_LY'
         WHERE yeu_cau_id = p_yeu_cau_id;
    EXCEPTION
        WHEN check_violation OR numeric_value_out_of_range THEN
            RAISE EXCEPTION 'Điểm mới không hợp lệ: %', SQLERRM;
        WHEN OTHERS THEN
            RAISE NOTICE 'Giao dịch sửa điểm được hoàn tác: %', SQLERRM;
            RAISE;
    END;
END;
$$;

