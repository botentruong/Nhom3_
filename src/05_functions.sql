
CREATE OR REPLACE FUNCTION fn_quy_doi_diem_chu(p_diem numeric)
RETURNS text
LANGUAGE plpgsql IMMUTABLE AS $$
BEGIN
  IF p_diem IS NULL THEN RETURN NULL; END IF;
  IF p_diem < 0 OR p_diem > 10 THEN
    RAISE EXCEPTION 'Điểm % không hợp lệ (phải trong khoảng 0-10)', p_diem;
  END IF;
  RETURN CASE
    WHEN p_diem >= 8.5 THEN 'A'
    WHEN p_diem >= 8.0 THEN 'B+'
    WHEN p_diem >= 7.0 THEN 'B'
    WHEN p_diem >= 6.5 THEN 'C+'
    WHEN p_diem >= 5.5 THEN 'C'
    WHEN p_diem >= 5.0 THEN 'D+'
    WHEN p_diem >= 4.0 THEN 'D'
    ELSE 'F'
  END;
END;
$$;

-- Tác giả: Hảo
CREATE OR REPLACE FUNCTION fn_quy_doi_he4(p_diem numeric)
RETURNS numeric
LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE fn_quy_doi_diem_chu(p_diem)
    WHEN 'A' THEN 4.0 WHEN 'B+' THEN 3.5 WHEN 'B' THEN 3.0 WHEN 'C+' THEN 2.5
    WHEN 'C' THEN 2.0 WHEN 'D+' THEN 1.5 WHEN 'D' THEN 1.0 WHEN 'F' THEN 0.0
  END;
$$;


CREATE OR REPLACE FUNCTION fn_gpa_he4(p_ma_sv varchar)
RETURNS numeric
LANGUAGE sql STABLE AS $$
  SELECT round(sum(fn_quy_doi_he4(b.diem_tk) * m.so_tin_chi) / NULLIF(sum(m.so_tin_chi), 0), 2)
  FROM (SELECT DISTINCT ON (ma_mon) ma_mon, diem_tk
        FROM diem
        WHERE ma_sv = p_ma_sv AND diem_tk IS NOT NULL
        ORDER BY ma_mon, diem_tk DESC) b
  JOIN mon_hoc m ON m.ma_mon = b.ma_mon;
$$;


CREATE OR REPLACE FUNCTION fn_kiem_toan_diem(p_ma_hk int DEFAULT NULL)
RETURNS TABLE (ma_diem int, ma_sv varchar, ma_mon varchar, ma_hk int,
               loai_loi text, mo_ta text)
LANGUAGE sql STABLE AS $$

  SELECT d.ma_diem, d.ma_sv, d.ma_mon, d.ma_hk,
         'THIEU_DIEM'::text, 'Thiếu điểm QT/GK/CK nên diem_tk bị NULL'::text
  FROM diem d
  WHERE (p_ma_hk IS NULL OR d.ma_hk = p_ma_hk)
    AND (d.diem_qt IS NULL OR d.diem_gk IS NULL OR d.diem_ck IS NULL)
  UNION ALL
  
  SELECT d.ma_diem, d.ma_sv, d.ma_mon, d.ma_hk,
         'NGOAI_KHOANG'::text, 'Có điểm thành phần ngoài khoảng 0-10'::text
  FROM diem d
  WHERE (p_ma_hk IS NULL OR d.ma_hk = p_ma_hk)
    AND (d.diem_qt NOT BETWEEN 0 AND 10 OR d.diem_gk NOT BETWEEN 0 AND 10
         OR d.diem_ck NOT BETWEEN 0 AND 10)
  UNION ALL
  
  SELECT d.ma_diem, d.ma_sv, d.ma_mon, d.ma_hk,
         'HOC_LAI_BAT_THUONG'::text, 'Học lại nhưng lần trước không rớt (diem_tk >= 4)'::text
  FROM diem d
  WHERE (p_ma_hk IS NULL OR d.ma_hk = p_ma_hk)
    AND d.lan_hoc > 1
    AND NOT EXISTS (SELECT 1 FROM diem x
                    WHERE x.ma_sv = d.ma_sv AND x.ma_mon = d.ma_mon
                      AND x.lan_hoc < d.lan_hoc AND x.diem_tk < 4)
  UNION ALL
  
  SELECT d.ma_diem, d.ma_sv, d.ma_mon, d.ma_hk,
         'KHOA_SO_THIEU_TK'::text, 'Học kỳ đã khóa sổ nhưng diem_tk còn NULL'::text
  FROM diem d JOIN hoc_ky hk ON hk.ma_hk = d.ma_hk
  WHERE (p_ma_hk IS NULL OR d.ma_hk = p_ma_hk)
    AND hk.da_khoa_so AND d.diem_tk IS NULL
  ORDER BY 1;
$$;



-- ===== PHẦN CỦA NGUYÊN: hàm tra cứu lịch sử sửa điểm (dán bên dưới dòng này) =====
