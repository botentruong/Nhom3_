

CREATE TABLE IF NOT EXISTS phuc_khao_mo_khoa (
    id              BIGSERIAL   PRIMARY KEY,
    id_diem         BIGINT      NOT NULL REFERENCES diem(id_diem),
    nguoi_yeu_cau   VARCHAR(100) NOT NULL,
    nguoi_duyet     VARCHAR(100) NOT NULL,
    ly_do           TEXT        NOT NULL,
    diem_truoc      JSONB       NOT NULL,
    diem_sau        JSONB       NOT NULL,
    thoi_gian_xu_ly TIMESTAMP   NOT NULL DEFAULT clock_timestamp()
);

COMMENT ON TABLE phuc_khao_mo_khoa IS
  'Ho so minh chung tung lan phuc khao duoc duyet va thuc hien. Tac gia: Nguyen.';

-- Tac gia: Nguyen
CREATE OR REPLACE PROCEDURE sp_phuc_khao_mo_khoa_diem(
    IN  p_mssv        VARCHAR,
    IN  p_ma_lhp      VARCHAR,
    IN  p_ly_do       TEXT,
    IN  p_nguoi_duyet VARCHAR,
    IN  p_diem_qt_moi NUMERIC DEFAULT NULL,
    IN  p_diem_gk_moi NUMERIC DEFAULT NULL,
    IN  p_diem_ck_moi NUMERIC DEFAULT NULL,
    OUT o_id_diem     BIGINT,
    OUT o_thong_bao   TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_id_diem    BIGINT;
    v_ma_hk      VARCHAR(10);
    v_trang_thai VARCHAR(20);
    v_truoc      diem%ROWTYPE;
    v_sau        diem%ROWTYPE;
BEGIN
    
    IF p_ly_do IS NULL OR btrim(p_ly_do) = '' THEN
        RAISE EXCEPTION 'Phuc khao khong hop le: phai cung cap ly do, khong duoc de trong.';
    END IF;

    IF p_nguoi_duyet IS NULL OR btrim(p_nguoi_duyet) = '' THEN
        RAISE EXCEPTION 'Phuc khao khong hop le: phai ghi ro nguoi duyet.';
    END IF;

    IF p_diem_qt_moi IS NULL AND p_diem_gk_moi IS NULL AND p_diem_ck_moi IS NULL THEN
        RAISE EXCEPTION 'Phuc khao khong hop le: phai cung cap it nhat mot thanh phan diem can sua (qt/gk/ck).';
    END IF;

    SELECT d.id_diem INTO v_id_diem
    FROM diem d
    WHERE d.mssv = p_mssv AND d.ma_lhp = p_ma_lhp
    FOR UPDATE OF d;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Khong tim thay diem cua sinh vien % trong lop hoc phan %.', p_mssv, p_ma_lhp;
    END IF;

 
    SELECT l.ma_hk INTO v_ma_hk FROM lop_hoc_phan l WHERE l.ma_lhp = p_ma_lhp;
    SELECT h.trang_thai INTO v_trang_thai FROM hoc_ky h WHERE h.ma_hk = v_ma_hk;

    IF v_trang_thai IS DISTINCT FROM 'da_khoa' THEN
        RAISE EXCEPTION
          'Hoc ky % chua khoa so: khong can phuc khao, dung quy trinh cap nhat diem thong thuong.', v_ma_hk;
    END IF;

    SELECT * INTO v_truoc FROM diem WHERE id_diem = v_id_diem;

   
    SET LOCAL app.phuc_khao_dang_xu_ly = 'on';

    UPDATE diem
       SET diem_qt      = COALESCE(p_diem_qt_moi, diem_qt),
           diem_gk      = COALESCE(p_diem_gk_moi, diem_gk),
           diem_ck      = COALESCE(p_diem_ck_moi, diem_ck),
          
           ly_do_sua    = p_ly_do,
           cap_nhat_luc = clock_timestamp(),
           cap_nhat_boi = current_user
     WHERE id_diem = v_id_diem;

    SELECT * INTO v_sau FROM diem WHERE id_diem = v_id_diem;

    
    INSERT INTO phuc_khao_mo_khoa (id_diem, nguoi_yeu_cau, nguoi_duyet, ly_do, diem_truoc, diem_sau)
    VALUES (v_id_diem, p_mssv, p_nguoi_duyet, p_ly_do, to_jsonb(v_truoc), to_jsonb(v_sau));

    o_id_diem   := v_id_diem;
    o_thong_bao := format(
        'Da cap nhat diem qua phuc khao cho SV %s, lop hoc phan %s (duyet boi %s). diem_tk: %s -> %s.',
        p_mssv, p_ma_lhp, p_nguoi_duyet, v_truoc.diem_tk, v_sau.diem_tk
    );
END;
$$;

COMMENT ON PROCEDURE sp_phuc_khao_mo_khoa_diem(VARCHAR, VARCHAR, TEXT, VARCHAR, NUMERIC, NUMERIC, NUMERIC) IS
  'Duong duy nhat de sua diem sau khi hoc ky da khoa so: mo khoa co kiem soat cho dung 1 dong diem, bat buoc ly do va nguoi duyet, tu ghi ho so phuc khao. Tac gia: Nguyen.';
