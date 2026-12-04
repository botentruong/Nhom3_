
DROP SCHEMA IF EXISTS public CASCADE;
CREATE SCHEMA public;
SET search_path TO public;

CREATE TABLE khoa (
    ma_khoa         VARCHAR(15) PRIMARY KEY,
    ten_khoa        VARCHAR(120) NOT NULL UNIQUE,
    email_lien_he   VARCHAR(120) NOT NULL
                    CHECK (email_lien_he ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
);

CREATE TABLE sinh_vien (
    ma_sv           VARCHAR(15) PRIMARY KEY,
    ho_ten          VARCHAR(100) NOT NULL,
    ngay_sinh       DATE NOT NULL CHECK (ngay_sinh BETWEEN DATE '1995-01-01' AND DATE '2010-12-31'),
    gioi_tinh       VARCHAR(10) NOT NULL CHECK (gioi_tinh IN ('Nam', 'Nu', 'Khac')),
    ma_khoa         VARCHAR(15) NOT NULL REFERENCES khoa(ma_khoa) ON UPDATE CASCADE,
    trang_thai      VARCHAR(20) NOT NULL DEFAULT 'Dang hoc'
                    CHECK (trang_thai IN ('Dang hoc', 'Bao luu', 'Tot nghiep', 'Thoi hoc'))
);

CREATE TABLE mon_hoc (
    ma_mh           VARCHAR(15) PRIMARY KEY,
    ten_mh          VARCHAR(150) NOT NULL UNIQUE,
    so_tin_chi      INT NOT NULL CHECK (so_tin_chi BETWEEN 1 AND 10),
    he_so_qt        NUMERIC(3,2) NOT NULL DEFAULT 0.30 CHECK (he_so_qt BETWEEN 0 AND 1),
    he_so_gk        NUMERIC(3,2) NOT NULL DEFAULT 0.20 CHECK (he_so_gk BETWEEN 0 AND 1),
    he_so_ck        NUMERIC(3,2) NOT NULL DEFAULT 0.50 CHECK (he_so_ck BETWEEN 0 AND 1),
    CONSTRAINT chk_tong_he_so CHECK (he_so_qt + he_so_gk + he_so_ck = 1.00)
);

CREATE TABLE hoc_ky (
    ma_hk           VARCHAR(15) PRIMARY KEY,
    ten_hk          VARCHAR(100) NOT NULL,
    nam_hoc         VARCHAR(20) NOT NULL,
    ngay_bat_dau    DATE NOT NULL,
    ngay_ket_thuc   DATE NOT NULL CHECK (ngay_ket_thuc > ngay_bat_dau),
    han_phuc_khao   TIMESTAMP NOT NULL,
    da_khoa_so      BOOLEAN NOT NULL DEFAULT FALSE,
    ngay_khoa_so    TIMESTAMP NULL,
    nguoi_khoa_so   VARCHAR(100) NULL
);

CREATE TABLE lop_hoc_phan (
    ma_lhp          VARCHAR(20) PRIMARY KEY,
    ma_mh           VARCHAR(15) NOT NULL REFERENCES mon_hoc(ma_mh) ON UPDATE CASCADE,
    ma_hk           VARCHAR(15) NOT NULL REFERENCES hoc_ky(ma_hk) ON UPDATE CASCADE,
    giang_vien      VARCHAR(100) NOT NULL,
    si_so_toi_da    INT NOT NULL DEFAULT 60 CHECK (si_so_toi_da > 0)
);

CREATE TABLE diem (
    ma_diem         SERIAL PRIMARY KEY,
    ma_sv           VARCHAR(15) NOT NULL REFERENCES sinh_vien(ma_sv) ON UPDATE CASCADE,
    ma_lhp          VARCHAR(20) NOT NULL REFERENCES lop_hoc_phan(ma_lhp) ON UPDATE CASCADE,
    diem_qt         NUMERIC(4,2) NULL CHECK (diem_qt BETWEEN 0.00 AND 10.00),
    diem_gk         NUMERIC(4,2) NULL CHECK (diem_gk BETWEEN 0.00 AND 10.00),
    diem_ck         NUMERIC(4,2) NULL CHECK (diem_ck BETWEEN 0.00 AND 10.00),
    diem_tk         NUMERIC(4,2) GENERATED ALWAYS AS (
                        ROUND(diem_qt * 0.30 + diem_gk * 0.20 + diem_ck * 0.50, 2)
                    ) STORED,
    ly_do_sua       TEXT NULL,
    nguoi_cap_nhat  VARCHAR(100) NOT NULL DEFAULT CURRENT_USER,
    ngay_cap_nhat   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_sv_lhp UNIQUE (ma_sv, ma_lhp)
);

CREATE TABLE nhat_ky_sua_diem (
    ma_nk               BIGSERIAL PRIMARY KEY,
    ma_diem             INT NOT NULL,
    ma_sv               VARCHAR(15) NOT NULL,
    ma_lhp              VARCHAR(20) NOT NULL,
    thao_tac            VARCHAR(10) NOT NULL CHECK (thao_tac IN ('INSERT', 'UPDATE', 'DELETE')),
    diem_qt_cu          NUMERIC(4,2) NULL,
    diem_qt_moi         NUMERIC(4,2) NULL,
    diem_gk_cu          NUMERIC(4,2) NULL,
    diem_gk_moi         NUMERIC(4,2) NULL,
    diem_ck_cu          NUMERIC(4,2) NULL,
    diem_ck_moi         NUMERIC(4,2) NULL,
    diem_tk_cu          NUMERIC(4,2) NULL,
    diem_tk_moi         NUMERIC(4,2) NULL,
    ly_do_sua           TEXT NULL,
    trang_thai_hk_khoa  BOOLEAN NOT NULL,
    nguoi_thuc_hien     VARCHAR(100) NOT NULL DEFAULT CURRENT_USER,
    thoi_gian_sua       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE phieu_phuc_khao (
    ma_pk               SERIAL PRIMARY KEY,
    ma_diem             INT NOT NULL REFERENCES diem(ma_diem) ON UPDATE CASCADE,
    ngay_gui            TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    noi_dung_khieu_nai  TEXT NOT NULL CHECK (LENGTH(TRIM(noi_dung_khieu_nai)) >= 10),
    diem_qt_de_xuat     NUMERIC(4,2) NULL CHECK (diem_qt_de_xuat BETWEEN 0.00 AND 10.00),
    diem_gk_de_xuat     NUMERIC(4,2) NULL CHECK (diem_gk_de_xuat BETWEEN 0.00 AND 10.00),
    diem_ck_de_xuat     NUMERIC(4,2) NULL CHECK (diem_ck_de_xuat BETWEEN 0.00 AND 10.00),
    trang_thai          VARCHAR(20) NOT NULL DEFAULT 'CHO_DUYET'
                        CHECK (trang_thai IN ('CHO_DUYET', 'DA_DUYET', 'TU_CHOI')),
    nguoi_duyet         VARCHAR(100) NULL,
    ngay_duyet          TIMESTAMP NULL,
    ket_luan_hoi_dong   TEXT NULL
);

CREATE INDEX idx_diem_ma_lhp ON diem(ma_lhp);
CREATE INDEX idx_nhat_ky_ma_diem ON nhat_ky_sua_diem(ma_diem);
CREATE INDEX idx_nhat_ky_ma_sv ON nhat_ky_sua_diem(ma_sv);
