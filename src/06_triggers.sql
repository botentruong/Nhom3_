
CREATE TABLE IF NOT EXISTS nhat_ky_sua_diem (
    id              BIGSERIAL   PRIMARY KEY,
    id_diem         BIGINT      NOT NULL,
    mssv            VARCHAR(10) NOT NULL,
    ma_lhp          VARCHAR(15) NOT NULL,
    loai_thao_tac   VARCHAR(10) NOT NULL
                    CHECK (loai_thao_tac IN ('INSERT', 'UPDATE', 'DELETE')),
    diem_truoc      JSONB,          -- NULL khi INSERT (chua co "truoc")
    diem_sau        JSONB,          -- NULL khi DELETE (khong con "sau")
    qua_phuc_khao   BOOLEAN     NOT NULL DEFAULT FALSE,
    nguoi_thuc_hien NAME        NOT NULL DEFAULT session_user,
    thoi_diem       TIMESTAMP   NOT NULL DEFAULT clock_timestamp()
);

CREATE INDEX IF NOT EXISTS ix_nhat_ky_sua_diem_mssv
    ON nhat_ky_sua_diem (mssv, thoi_diem DESC);
CREATE INDEX IF NOT EXISTS ix_nhat_ky_sua_diem_lhp
    ON nhat_ky_sua_diem (ma_lhp, thoi_diem DESC);

COMMENT ON TABLE nhat_ky_sua_diem IS
  'Nhat ky bat buoc moi lan them/sua/xoa diem (OLD/NEW dang JSONB). Tac gia: Nguyen.';

CREATE OR REPLACE FUNCTION trg_fn_ghi_nhat_ky_sua_diem()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_qua_phuc_khao BOOLEAN;
BEGIN
    v_qua_phuc_khao :=
        COALESCE(current_setting('app.phuc_khao_dang_xu_ly', true), 'off') = 'on';

    INSERT INTO nhat_ky_sua_diem (
        id_diem, mssv, ma_lhp, loai_thao_tac,
        diem_truoc, diem_sau, qua_phuc_khao
    )
    VALUES (
        COALESCE(NEW.id_diem, OLD.id_diem),
        COALESCE(NEW.mssv, OLD.mssv),
        COALESCE(NEW.ma_lhp, OLD.ma_lhp),
        TG_OP,
        CASE WHEN TG_OP = 'INSERT' THEN NULL ELSE to_jsonb(OLD) END,
        CASE WHEN TG_OP = 'DELETE' THEN NULL ELSE to_jsonb(NEW) END,
        v_qua_phuc_khao
    );

    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION trg_fn_ghi_nhat_ky_sua_diem() IS
  'Than trigger AFTER ghi OLD/NEW vao nhat_ky_sua_diem cho moi thao tac tren diem. Tac gia: Nguyen.';

DROP TRIGGER IF EXISTS trg_ghi_nhat_ky_sua_diem ON diem;

CREATE TRIGGER trg_ghi_nhat_ky_sua_diem
    AFTER INSERT OR UPDATE OR DELETE ON diem
    FOR EACH ROW
    EXECUTE FUNCTION trg_fn_ghi_nhat_ky_sua_diem();

CREATE OR REPLACE FUNCTION trg_fn_chan_sua_xoa_diem_sau_khoa_so_THAMKHAO()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_trang_thai   VARCHAR(20);
    v_dang_phuc_khao BOOLEAN;
BEGIN
    SELECT h.trang_thai INTO v_trang_thai
    FROM lop_hoc_phan l JOIN hoc_ky h ON h.ma_hk = l.ma_hk
    WHERE l.ma_lhp = COALESCE(NEW.ma_lhp, OLD.ma_lhp);

    IF v_trang_thai = 'da_khoa' THEN
        v_dang_phuc_khao :=
            COALESCE(current_setting('app.phuc_khao_dang_xu_ly', true), 'off') = 'on';

        IF NOT v_dang_phuc_khao THEN
            RAISE EXCEPTION
              'Hoc ky da khoa so: khong the sua/xoa diem truc tiep. Phai thuc hien qua sp_phuc_khao_mo_khoa_diem().';
        END IF;

        IF TG_OP = 'UPDATE' AND (NEW.ly_do_sua IS NULL OR btrim(NEW.ly_do_sua) = '') THEN
    RAISE EXCEPTION
              'Phuc khao hop le bat buoc phai ghi ly do sua diem (ly_do_sua).';
        END IF;
    END IF;

    RETURN COALESCE(NEW, OLD);
END;
$$;

COMMENT ON FUNCTION trg_fn_chan_sua_xoa_diem_sau_khoa_so_THAMKHAO() IS
  'THAM KHAO - khong phai san pham chinh thuc cua Nguyen; Truong se thay bang ban cua minh, chi can giu dung hop dong GUC app.phuc_khao_dang_xu_ly.';

DROP TRIGGER IF EXISTS trg_chan_sua_xoa_diem_sau_khoa_so_THAMKHAO ON diem;

CREATE TRIGGER trg_chan_sua_xoa_diem_sau_khoa_so_THAMKHAO
    BEFORE UPDATE OR DELETE ON diem
    FOR EACH ROW
    EXECUTE FUNCTION trg_fn_chan_sua_xoa_diem_sau_khoa_so_THAMKHAO();
