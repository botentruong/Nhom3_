
SELECT setseed(0.42);

INSERT INTO khoa(ma_khoa, ten_khoa) VALUES
 ('CNTT','Công nghệ thông tin'),('KT','Kinh tế'),('NN','Ngoại ngữ'),
 ('DL','Du lịch'),('QTKD','Quản trị kinh doanh');

INSERT INTO lop(ma_lop, ten_lop, ma_khoa) VALUES
 ('CNTT01','K24-CNTT1','CNTT'),('CNTT02','K24-CNTT2','CNTT'),
 ('KT01','K24-KT1','KT'),('KT02','K24-KT2','QTKD'),
 ('NN01','K24-NN1','NN'),('DL01','K24-DL1','DL');

INSERT INTO giang_vien(ma_gv, ho_ten, ma_khoa) VALUES
 ('GV01','Nguyễn Văn Hùng','CNTT'),('GV02','Trần Thị Mai','CNTT'),
 ('GV03','Lê Quốc Bảo','KT'),('GV04','Phạm Ngọc Lan','NN'),
 ('GV05','Võ Minh Tuấn','DL'),('GV06','Đặng Thị Hoa','QTKD');
INSERT INTO mon_hoc(ma_mon, ten_mon, so_tin_chi) VALUES
 ('MH01','Nhập môn lập trình',3),('MH02','Cấu trúc dữ liệu',3),
 ('MH03','Cơ sở dữ liệu',3),('MH04','Hệ quản trị CSDL',3),
 ('MH05','Mạng máy tính',3),('MH06','Hệ điều hành',3),
 ('MH07','Toán rời rạc',3),('MH08','Giải tích',4),
 ('MH09','Đại số tuyến tính',3),('MH10','Xác suất thống kê',3),
 ('MH11','Kinh tế vi mô',3),('MH12','Kinh tế vĩ mô',3),
 ('MH13','Nguyên lý kế toán',3),('MH14','Marketing căn bản',2),
 ('MH15','Tiếng Anh 1',3),('MH16','Tiếng Anh 2',3),
 ('MH17','Pháp luật đại cương',2),('MH18','Triết học Mác-Lênin',3),
 ('MH19','Kỹ năng giao tiếp',2),('MH20','Lập trình web',3);

INSERT INTO hoc_ky(ma_hk, ten_hk, nam_hoc, da_khoa_so) VALUES
 (1,'Học kỳ 1','2024-2025',false),(2,'Học kỳ 2','2024-2025',false),
 (3,'Học kỳ 1','2025-2026',false),(4,'Học kỳ 2','2025-2026',false);

INSERT INTO sinh_vien(ma_sv, ho_ten, ngay_sinh, ma_lop)
SELECT 'SV' || lpad(i::text,3,'0'),
       (ARRAY['Nguyễn','Trần','Lê','Phạm','Huỳnh','Võ','Đặng','Bùi'])[1 + i % 8] || ' ' ||
       (ARRAY['Văn','Thị','Minh','Quốc','Ngọc'])[1 + i % 5] || ' ' ||
       (ARRAY['An','Bình','Châu','Dũng','Hà','Khoa','Linh','Nam'])[1 + (i*3) % 8],
       DATE '2005-01-01' + (i*37 % 700),
       (ARRAY['CNTT01','CNTT02','KT01','KT02','NN01','DL01'])[1 + i % 6]
FROM generate_series(1,40) AS i;


INSERT INTO diem(ma_sv, ma_mon, ma_hk, diem_qt, diem_gk, diem_ck, lan_hoc)
SELECT 'SV' || lpad(s::text,3,'0'),
       'MH' || lpad((((s*3 + k*7) % 20) + 1)::text, 2, '0'),
       ((k-1) / 2) + 1,
       round((1 + random()*9)::numeric, 1),
       round((1 + random()*9)::numeric, 1),
       round((1 + random()*9)::numeric, 1),
       1
FROM generate_series(1,40) AS s, generate_series(1,6) AS k;


INSERT INTO diem(ma_sv, ma_mon, ma_hk, diem_qt, diem_gk, diem_ck, lan_hoc)
SELECT ma_sv, ma_mon, 4,
       round((5 + random()*4)::numeric, 1),
       round((5 + random()*4)::numeric, 1),
       round((5 + random()*4)::numeric, 1),
       2
FROM diem
WHERE diem_tk < 4 AND lan_hoc = 1;


-- SELECT (SELECT count(*) FROM mon_hoc) mon, (SELECT count(*) FROM sinh_vien) sv, (SELECT count(*) FROM diem) diem;
