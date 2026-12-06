# Nhóm 03 - DT22: Khóa sổ điểm và nhật ký sửa điểm

## Thành viên và tác giả chính

- Nguyễn Thanh Nguyên (3120224103): thiết kế khóa sổ, `sp_khoa_so_hoc_ky`, trigger bảo vệ bảng điểm.
- Lê Anh Hảo (3120224051): luồng mở đợt và kiểm soát yêu cầu phúc khảo.
- Hoàng Hải Anh (3120224004): thủ tục sửa điểm phúc khảo và hàm trả bảng điểm.
- Nguyễn Hữu Trường (3120224166): xếp loại, GPA và trigger nhật ký.

Tỷ lệ đóng góp thống nhất: 25% mỗi thành viên.

## Môi trường

- PostgreSQL 18.
- Chạy bằng `psql` hoặc pgAdmin 4.
- Mã nguồn không yêu cầu extension ngoài PostgreSQL chuẩn.
- Schema: `quan_ly_sinh_vien`.


## Thứ tự chạy bắt buộc trên CSDL trống

```bash
createdb nhom03_dt22
psql -v ON_ERROR_STOP=1 -d nhom03_dt22 -f 01_schema.sql
psql -v ON_ERROR_STOP=1 -d nhom03_dt22 -f 02_data.sql
psql -v ON_ERROR_STOP=1 -d nhom03_dt22 -f 03_queries_views.sql
psql -v ON_ERROR_STOP=1 -d nhom03_dt22 -f 04_procedures.sql
psql -v ON_ERROR_STOP=1 -d nhom03_dt22 -f 05_functions.sql
psql -v ON_ERROR_STOP=1 -d nhom03_dt22 -f 06_triggers.sql
psql -v ON_ERROR_STOP=1 -d nhom03_dt22 -f 07_tests.sql
```

Không chạy đảo thứ tự vì view, procedure, function và trigger phụ thuộc schema/dữ liệu đã tạo trước đó.

## Logic trọng tâm DT22

1. `sp_khoa_so_hoc_ky` chỉ khóa khi mọi đăng ký hợp lệ đã có điểm.
2. `trg_guard_bang_diem` là trigger `BEFORE UPDATE OR DELETE`:
   - mọi sửa điểm phải có lý do;
   - sau khóa sổ chỉ cho `UPDATE` khi có yêu cầu phúc khảo đã duyệt trong đợt đang mở;
   - không cho `DELETE` sau khóa sổ.
3. `sp_cap_nhat_diem_phuc_khao` đặt ngữ cảnh người sửa/lý do bằng GUC cục bộ rồi cập nhật trong một giao dịch.
4. `trg_audit_bang_diem` chạy `AFTER INSERT OR UPDATE OR DELETE`, lưu ảnh JSONB trước/sau, người thực hiện, lý do, thời điểm và mã giao dịch.
5. `diem_tk` là cột `GENERATED ALWAYS AS ... STORED`. Procedure chỉ sửa ba điểm thành phần; PostgreSQL tính lại `diem_tk`; AFTER trigger ghi được cả giá trị tổng kết cũ và mới.

## Dữ liệu và đối tượng tối thiểu đã đáp ứng

- 12 bảng, có PK, FK, NOT NULL, UNIQUE và CHECK.
- 20 dòng bảng danh mục `khoa`.
- 240 dòng `dang_ky_hoc` và 240 dòng `bang_diem_hoc_ky` trước kiểm thử.
- 8 truy vấn nghiệp vụ, gồm JOIN, truy vấn lồng, GROUP BY/HAVING, phép tập hợp, CTE và hàm cửa sổ.
- 2 view và 1 materialized view.
- 3 procedure, 3 function người dùng, 3 trigger.
- `07_tests.sql` có ca hợp lệ và ca vi phạm cho từng procedure, function và trigger; script in trực tiếp lệnh, kết quả mong đợi và kết quả thực tế.

## Sao lưu và phục hồi

Tạo backup custom format:

```bash
pg_dump -Fc -d nhom03_dt22 -f Nhom03_DT22.backup
```

Phục hồi vào CSDL trống:

```bash
createdb nhom03_dt22_restore
pg_restore --no-owner --no-privileges -d nhom03_dt22_restore Nhom03_DT22.backup
psql -d nhom03_dt22_restore -c "SELECT count(*) FROM quan_ly_sinh_vien.bang_diem_hoc_ky;"
```

## Kịch bản demo 5 phút

1. Nguyễn Thanh Nguyên: kiểm tra học kỳ đang mở và gọi khóa sổ.
2. Lê Anh Hảo: mở đợt, tạo và duyệt yêu cầu phúc khảo.
3. Hoàng Hải Anh: gọi procedure sửa điểm; chỉ ra `diem_tk` được tính lại.
4. Nguyễn Hữu Trường: truy vấn nhật ký trước/sau; thử UPDATE và DELETE trái phép để nhận lỗi.

