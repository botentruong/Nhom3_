\set ON_ERROR_STOP on
SET search_path TO quan_ly_sinh_vien, public;

CREATE OR REPLACE FUNCTION fn_xep_loai(p_diem numeric)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
STRICT
AS $$
BEGIN
    IF p_diem < 0 OR p_diem > 10 THEN
        RAISE EXCEPTION USING ERRCODE = '22023', MESSAGE = 'Điểm phải thuộc khoảng 0..10.';
    END IF;

    RETURN CASE
        WHEN p_diem >= 8.5 THEN 'A'
        WHEN p_diem >= 7.0 THEN 'B'
        WHEN p_diem >= 5.5 THEN 'C'
        WHEN p_diem >= 4.0 THEN 'D'
        ELSE 'F'
    END;
END;
$$;

-- Tác giả: Nguyễn Thanh Nguyên
CREATE OR REPLACE FUNCTION fn_tinh_gpa_hoc_ky(
    p_sinh_vien_id integer,
    p_hoc_ky_id integer
)
RETURNS numeric(4,2)
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_gpa numeric(4,2);
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sinh_vien WHERE sinh_vien_id = p_sinh_vien_id) THEN
        RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'Sinh viên không tồn tại.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM hoc_ky WHERE hoc_ky_id = p_hoc_ky_id) THEN
        RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'Học kỳ không tồn tại.';
    END IF;

    SELECT round(
               sum(
                   CASE
                       WHEN bd.diem_tk >= 8.5 THEN 4.0
                       WHEN bd.diem_tk >= 7.0 THEN 3.0
                       WHEN bd.diem_tk >= 5.5 THEN 2.0
                       WHEN bd.diem_tk >= 4.0 THEN 1.0
                       ELSE 0.0
                   END * hp.so_tin_chi
               ) / NULLIF(sum(hp.so_tin_chi), 0),
               2
           )
      INTO v_gpa
      FROM bang_diem_hoc_ky AS bd
      JOIN dang_ky_hoc AS dk ON dk.dang_ky_id = bd.dang_ky_id
      JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
      JOIN hoc_phan AS hp ON hp.hoc_phan_id = lhp.hoc_phan_id
     WHERE dk.sinh_vien_id = p_sinh_vien_id
       AND lhp.hoc_ky_id = p_hoc_ky_id;

    RETURN v_gpa;
END;
$$;

-- Tác giả: Hoàng Hải Anh
CREATE OR REPLACE FUNCTION fn_bang_diem_sinh_vien(
    p_sinh_vien_id integer,
    p_hoc_ky_id integer DEFAULT NULL
)
RETURNS TABLE (
    ma_hoc_ky varchar,
    ma_hoc_phan varchar,
    ten_hoc_phan varchar,
    so_tin_chi smallint,
    diem_tk numeric,
    xep_loai text
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sinh_vien WHERE sinh_vien_id = p_sinh_vien_id) THEN
        RAISE EXCEPTION USING ERRCODE = 'P0002', MESSAGE = 'Sinh viên không tồn tại.';
    END IF;

    RETURN QUERY
    SELECT hk.ma_hoc_ky,
           hp.ma_hoc_phan,
           hp.ten_hoc_phan,
           hp.so_tin_chi,
           bd.diem_tk,
           fn_xep_loai(bd.diem_tk)
      FROM bang_diem_hoc_ky AS bd
      JOIN dang_ky_hoc AS dk ON dk.dang_ky_id = bd.dang_ky_id
      JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
      JOIN hoc_phan AS hp ON hp.hoc_phan_id = lhp.hoc_phan_id
      JOIN hoc_ky AS hk ON hk.hoc_ky_id = lhp.hoc_ky_id
     WHERE dk.sinh_vien_id = p_sinh_vien_id
       AND (p_hoc_ky_id IS NULL OR lhp.hoc_ky_id = p_hoc_ky_id)
     ORDER BY hk.ma_hoc_ky, hp.ma_hoc_phan;
END;
$$;

