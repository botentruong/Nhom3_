\set ON_ERROR_STOP on
SET search_path TO quan_ly_sinh_vien, public;

-- Tác giả: Nguyễn Thanh Nguyên
CREATE OR REPLACE FUNCTION trg_fn_guard_bang_diem()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_hoc_ky_id integer;
    v_trang_thai hoc_ky.trang_thai%TYPE;
    v_ly_do text := nullif(btrim(current_setting('app.ly_do_sua_diem', true)), '');
    v_co_yeu_cau_hop_le boolean;
    v_doi_diem boolean := false;
BEGIN
    SELECT lhp.hoc_ky_id, hk.trang_thai
      INTO v_hoc_ky_id, v_trang_thai
      FROM dang_ky_hoc AS dk
      JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
      JOIN hoc_ky AS hk ON hk.hoc_ky_id = lhp.hoc_ky_id
     WHERE dk.dang_ky_id = OLD.dang_ky_id;

    IF TG_OP = 'DELETE' THEN
        IF v_trang_thai = 'KHOA_SO' THEN
            RAISE EXCEPTION 'Không được xóa bảng điểm % sau khi học kỳ đã khóa sổ.', OLD.bang_diem_id;
        END IF;
        IF v_ly_do IS NULL THEN
            RAISE EXCEPTION 'Xóa điểm phải ghi lý do trong app.ly_do_sua_diem.';
        END IF;
        RETURN OLD;
    END IF;

    v_doi_diem := ROW(NEW.diem_chuyen_can, NEW.diem_giua_ky, NEW.diem_cuoi_ky)
                  IS DISTINCT FROM
                  ROW(OLD.diem_chuyen_can, OLD.diem_giua_ky, OLD.diem_cuoi_ky);

    IF NOT v_doi_diem THEN
        RETURN NEW;
    END IF;

    IF v_ly_do IS NULL OR length(v_ly_do) < 10 THEN
        RAISE EXCEPTION 'Sửa điểm phải có lý do từ 10 ký tự.';
    END IF;

    IF v_trang_thai = 'KHOA_SO' THEN
        SELECT EXISTS (
            SELECT 1
              FROM yeu_cau_phuc_khao AS yc
              JOIN dot_phuc_khao AS dpk
                ON dpk.dot_phuc_khao_id = yc.dot_phuc_khao_id
             WHERE yc.bang_diem_id = OLD.bang_diem_id
               AND yc.trang_thai = 'DA_DUYET'
               AND dpk.hoc_ky_id = v_hoc_ky_id
               AND dpk.trang_thai = 'MO'
               AND current_date BETWEEN dpk.tu_ngay AND dpk.den_ngay
        ) INTO v_co_yeu_cau_hop_le;

        IF NOT v_co_yeu_cau_hop_le THEN
            RAISE EXCEPTION
                'Bảng điểm % đã khóa; cần yêu cầu phúc khảo được duyệt trong đợt đang mở.',
                OLD.bang_diem_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

-- Tác giả: Nguyễn Thanh Nguyên
CREATE TRIGGER trg_guard_bang_diem
BEFORE UPDATE OR DELETE ON bang_diem_hoc_ky
FOR EACH ROW
EXECUTE FUNCTION trg_fn_guard_bang_diem();

-- Tác giả: Nguyễn Hữu Trường
CREATE OR REPLACE FUNCTION trg_fn_audit_bang_diem()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_ly_do text := coalesce(
        nullif(btrim(current_setting('app.ly_do_sua_diem', true)), ''),
        CASE WHEN TG_OP = 'INSERT' THEN 'Nhập điểm lần đầu' ELSE 'Thay đổi trước khóa sổ' END
    );
    v_nguoi text := coalesce(
        nullif(btrim(current_setting('app.nguoi_thuc_hien', true)), ''),
        session_user
    );
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO nhat_ky_sua_diem
            (bang_diem_id, hanh_dong, du_lieu_cu, du_lieu_moi, ly_do, nguoi_thuc_hien)
        VALUES
            (NEW.bang_diem_id, TG_OP, NULL, to_jsonb(NEW), v_ly_do, v_nguoi);
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        IF to_jsonb(OLD) IS DISTINCT FROM to_jsonb(NEW) THEN
            INSERT INTO nhat_ky_sua_diem
                (bang_diem_id, hanh_dong, du_lieu_cu, du_lieu_moi, ly_do, nguoi_thuc_hien)
            VALUES
                (NEW.bang_diem_id, TG_OP, to_jsonb(OLD), to_jsonb(NEW), v_ly_do, v_nguoi);
        END IF;
        RETURN NEW;
    ELSE
        INSERT INTO nhat_ky_sua_diem
            (bang_diem_id, hanh_dong, du_lieu_cu, du_lieu_moi, ly_do, nguoi_thuc_hien)
        VALUES
            (OLD.bang_diem_id, TG_OP, to_jsonb(OLD), NULL, v_ly_do, v_nguoi);
        RETURN OLD;
    END IF;
END;
$$;

-- Tác giả: Nguyễn Hữu Trường
CREATE TRIGGER trg_audit_bang_diem
AFTER INSERT OR UPDATE OR DELETE ON bang_diem_hoc_ky
FOR EACH ROW
EXECUTE FUNCTION trg_fn_audit_bang_diem();

-- Tác giả: Lê Anh Hảo
CREATE OR REPLACE FUNCTION trg_fn_validate_yeu_cau_phuc_khao()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_hoc_ky_diem integer;
    v_hoc_ky_dot integer;
    v_tu_ngay date;
    v_den_ngay date;
    v_trang_thai_dot varchar;
    v_trang_thai_hoc_ky varchar;
BEGIN
    SELECT lhp.hoc_ky_id
      INTO v_hoc_ky_diem
      FROM bang_diem_hoc_ky AS bd
      JOIN dang_ky_hoc AS dk ON dk.dang_ky_id = bd.dang_ky_id
      JOIN lop_hoc_phan AS lhp ON lhp.lop_hoc_phan_id = dk.lop_hoc_phan_id
     WHERE bd.bang_diem_id = NEW.bang_diem_id;

    SELECT dpk.hoc_ky_id, dpk.tu_ngay, dpk.den_ngay, dpk.trang_thai, hk.trang_thai
      INTO v_hoc_ky_dot, v_tu_ngay, v_den_ngay, v_trang_thai_dot, v_trang_thai_hoc_ky
      FROM dot_phuc_khao AS dpk
      JOIN hoc_ky AS hk ON hk.hoc_ky_id = dpk.hoc_ky_id
     WHERE dpk.dot_phuc_khao_id = NEW.dot_phuc_khao_id;

    IF v_hoc_ky_diem IS NULL OR v_hoc_ky_dot IS NULL THEN
        RAISE EXCEPTION USING ERRCODE = '23503', MESSAGE = 'Bảng điểm hoặc đợt phúc khảo không tồn tại.';
    END IF;

    IF v_hoc_ky_diem <> v_hoc_ky_dot THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Bảng điểm không thuộc học kỳ của đợt phúc khảo.';
    END IF;

    IF v_trang_thai_hoc_ky <> 'KHOA_SO' OR v_trang_thai_dot <> 'MO' THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Học kỳ phải khóa sổ và đợt phúc khảo phải đang mở.';
    END IF;

    IF NEW.ngay_gui NOT BETWEEN v_tu_ngay AND v_den_ngay THEN
        RAISE EXCEPTION USING ERRCODE = '23514', MESSAGE = 'Ngày gửi nằm ngoài thời hạn phúc khảo.';
    END IF;

    RETURN NEW;
END;
$$;

-- Tác giả: Lê Anh Hảo
CREATE TRIGGER trg_validate_yeu_cau_phuc_khao
BEFORE INSERT OR UPDATE ON yeu_cau_phuc_khao
FOR EACH ROW
EXECUTE FUNCTION trg_fn_validate_yeu_cau_phuc_khao();

