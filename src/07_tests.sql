INSERT INTO hoc_ky (ma_hk, ten_hk, ngay_bat_dau, ngay_ket_thuc, trang_thai, ngay_khoa_so) VALUES
  ('HK1-2025', 'Hoc ky 1 2025-2026', '2025-09-01', '2026-01-15', 'dang_mo', NULL),
  ('HK2-2024', 'Hoc ky 2 2024-2025', '2025-02-01', '2025-06-30', 'da_khoa', '2025-07-05 09:00:00')
ON CONFLICT (ma_hk) DO NOTHING;

INSERT INTO sinh_vien (mssv, ho_ten) VALUES
  ('SV001', 'Nguyen Van Nguyen'),
  ('SV002', 'Tran Thi Hao')
ON CONFLICT (mssv) DO NOTHING;

INSERT INTO mon_hoc (ma_mon, ten_mon, so_tin_chi) VALUES
  ('CSDL', 'He quan tri co so du lieu', 3)
ON CONFLICT (ma_mon) DO NOTHING;

INSERT INTO lop_hoc_phan (ma_lhp, ma_mon, ma_hk) VALUES
  ('CSDL-HK1-2025', 'CSDL', 'HK1-2025'),  
  ('CSDL-HK2-2024', 'CSDL', 'HK2-2024')   
ON CONFLICT (ma_lhp) DO NOTHING;

INSERT INTO diem (mssv, ma_lhp, diem_qt, diem_gk, diem_ck) VALUES
  ('SV001', 'CSDL-HK1-2025', 7.0, 6.5, 7.5),
  ('SV001', 'CSDL-HK2-2024', 8.0, 7.0, 6.0)
ON CONFLICT (mssv, ma_lhp) DO NOTHING;

DO $$
DECLARE
    v_so_dong_truoc INT;
    v_so_dong_sau   INT;
    v_log           nhat_ky_sua_diem%ROWTYPE;
BEGIN
    SELECT count(*) INTO v_so_dong_truoc FROM nhat_ky_sua_diem;

    UPDATE diem SET diem_qt = 9.0
    WHERE mssv = 'SV001' AND ma_lhp = 'CSDL-HK1-2025';

    SELECT count(*) INTO v_so_dong_sau FROM nhat_ky_sua_diem;

    IF v_so_dong_sau <> v_so_dong_truoc + 1 THEN
        RAISE EXCEPTION 'FAIL A1: ky vong them dung 1 dong nhat ky, thuc te them % dong', v_so_dong_sau - v_so_dong_truoc;
    END IF;

    SELECT * INTO v_log FROM nhat_ky_sua_diem ORDER BY id DESC LIMIT 1;
IF v_log.loai_thao_tac <> 'UPDATE' OR v_log.qua_phuc_khao <> FALSE
       OR (v_log.diem_truoc ->> 'diem_qt')::NUMERIC <> 7.0
       OR (v_log.diem_sau   ->> 'diem_qt')::NUMERIC <> 9.0 THEN
        RAISE EXCEPTION 'FAIL A1: noi dung dong nhat ky khong dung, thuc te: %', row_to_json(v_log);
    END IF;

    RAISE NOTICE 'PASS A1: trigger AFTER ghi dung 1 dong UPDATE, truoc qt=7.0, sau qt=9.0, qua_phuc_khao=false.';
END $$;

DO $$
DECLARE
    v_log nhat_ky_sua_diem%ROWTYPE;
BEGIN
    INSERT INTO diem (mssv, ma_lhp, diem_qt, diem_gk, diem_ck)
    VALUES ('SV002', 'CSDL-HK1-2025', 6.0, 6.0, 6.0);

    SELECT * INTO v_log FROM nhat_ky_sua_diem ORDER BY id DESC LIMIT 1;

    IF v_log.loai_thao_tac <> 'INSERT' OR v_log.diem_truoc IS NOT NULL OR v_log.diem_sau IS NULL THEN
        RAISE EXCEPTION 'FAIL A2: ky vong dong INSERT co diem_truoc NULL, diem_sau khong NULL. Thuc te: %', row_to_json(v_log);
    END IF;

    RAISE NOTICE 'PASS A2: trigger AFTER ghi dung dong INSERT (diem_truoc = NULL).';
END $$;

DO $$
BEGIN
    BEGIN
        UPDATE diem SET diem_qt = 10.0
        WHERE mssv = 'SV001' AND ma_lhp = 'CSDL-HK2-2024';

        RAISE EXCEPTION 'FAIL B1: UPDATE truc tiep sau khoa so le ra phai bi chan nhung lai thanh cong.';
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLERRM LIKE 'Hoc ky da khoa so%' THEN
                RAISE NOTICE 'PASS B1: UPDATE truc tiep sau khoa so bi tu choi dung nhu mong doi (%).', SQLERRM;
            ELSE
                RAISE EXCEPTION 'FAIL B1: bi chan nhung sai thong bao: %', SQLERRM;
            END IF;
    END;
END $$;

DO $$
DECLARE
    v_out_id    BIGINT;
    v_out_msg   TEXT;
    v_so_ho_so  INT;
    v_log       nhat_ky_sua_diem%ROWTYPE;
    v_diem_tk   NUMERIC;
BEGIN
    CALL sp_phuc_khao_mo_khoa_diem(
        'SV001', 'CSDL-HK2-2024',
        'Phuc khao: cham lai cau 4, cong 1 diem qua trinh',
        'TBM Nguyen Van X',
        9.0, NULL, NULL,
        v_out_id, v_out_msg
    );

    IF v_out_id IS NULL THEN
RAISE EXCEPTION 'FAIL B2: thu tuc chay nhung khong tra ve id_diem.';
    END IF;

    SELECT diem_tk INTO v_diem_tk FROM diem WHERE id_diem = v_out_id;
    IF v_diem_tk IS DISTINCT FROM ROUND(9.0*0.2 + 7.0*0.3 + 6.0*0.5, 2) THEN
        RAISE EXCEPTION 'FAIL B2: diem_tk khong duoc PostgreSQL tu tinh lai dung, thuc te = %', v_diem_tk;
    END IF;

    SELECT count(*) INTO v_so_ho_so FROM phuc_khao_mo_khoa WHERE id_diem = v_out_id;
    IF v_so_ho_so <> 1 THEN
        RAISE EXCEPTION 'FAIL B2: ky vong dung 1 ho so phuc_khao_mo_khoa, thuc te % ho so.', v_so_ho_so;
    END IF;

    SELECT * INTO v_log FROM nhat_ky_sua_diem
    WHERE id_diem = v_out_id ORDER BY id DESC LIMIT 1;
    IF v_log.qua_phuc_khao <> TRUE THEN
        RAISE EXCEPTION 'FAIL B2: dong nhat ky cua lan sua nay phai co qua_phuc_khao = true.';
    END IF;

    RAISE NOTICE 'PASS B2: %. diem_tk da tu tinh lai = %. Ho so phuc khao va nhat ky deu dung.', v_out_msg, v_diem_tk;
END $$;


DO $$
DECLARE
    v_out_id   BIGINT;
    v_out_msg  TEXT;
    v_so_ho_so_truoc INT;
    v_so_ho_so_sau   INT;
BEGIN
    SELECT count(*) INTO v_so_ho_so_truoc FROM phuc_khao_mo_khoa;

    BEGIN
        CALL sp_phuc_khao_mo_khoa_diem(
            'SV001', 'CSDL-HK2-2024',
            '   ',                    
            'TBM Nguyen Van X',
            10.0, NULL, NULL,
            v_out_id, v_out_msg
        );
        RAISE EXCEPTION 'FAIL B3: thu tuc le ra phai tu choi ly do rong nhung lai chay thanh cong.';
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLERRM LIKE 'Phuc khao khong hop le: phai cung cap ly do%' THEN
                RAISE NOTICE 'PASS B3: thu tuc tu choi dung khi ly do rong (%).', SQLERRM;
            ELSE
                RAISE EXCEPTION 'FAIL B3: bi chan nhung sai thong bao: %', SQLERRM;
            END IF;
    END;

    SELECT count(*) INTO v_so_ho_so_sau FROM phuc_khao_mo_khoa;
    IF v_so_ho_so_sau <> v_so_ho_so_truoc THEN
        RAISE EXCEPTION 'FAIL B3: khong duoc tao ho so phuc khao nao khi dau vao khong hop le.';
    END IF;
END $$;

DO $$
DECLARE
    v_so_dong INT;
BEGIN
    SELECT count(*) INTO v_so_dong FROM ham_lich_su_sua_diem(p_mssv => 'SV001');

    IF v_so_dong < 2 THEN
        RAISE EXCEPTION 'FAIL C1: ky vong it nhat 2 dong lich su cho SV001, thuc te % dong.', v_so_dong;
    END IF;
RAISE NOTICE 'PASS C1: ham_lich_su_sua_diem tra ve % dong lich su cho SV001.', v_so_dong;
END $$;

DO $$
DECLARE
    v_so_dong INT;
BEGIN
    SELECT count(*) INTO v_so_dong FROM ham_lich_su_sua_diem(p_mssv => 'SV_KHONG_TON_TAI');

    IF v_so_dong <> 0 THEN
        RAISE EXCEPTION 'FAIL C2: ky vong 0 dong voi mssv khong ton tai, thuc te % dong.', v_so_dong;
    END IF;

    RAISE NOTICE 'PASS C2: ham_lich_su_sua_diem tra ve tap rong voi mssv khong ton tai, khong loi.';
END $$;

SELECT * FROM ham_lich_su_sua_diem() ORDER BY thoi_diem;
