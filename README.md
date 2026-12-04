# DT22 - Khóa sổ điểm và nhật ký sửa điểm

**Môn:** Hệ quản trị CSDL (31241283)
**Nhóm:** 3 - **Đề tài:** 22
**Môi trường:** PostgreSQL 18

## 1. Thành viên

| Họ tên | Phụ trách |
|---|---|
| Trường | Lược đồ, thủ tục khóa sổ, trigger chặn sửa/xóa, báo cáo |
| Nguyên | Trigger nhật ký, thủ tục phúc khảo, hàm tra cứu lịch sử |
| Hảo | Dữ liệu mẫu, truy vấn, view, hàm quy đổi điểm |
| Anh | Thủ tục cập nhật theo lô JSONB, trigger chặn mở khóa, kiểm thử, sao lưu |

## 2. Mô tả ngắn

Hệ thống quản lý điểm sinh viên có cơ chế khóa sổ học kỳ: sau khi khóa,
không ai sửa hoặc xóa được điểm trừ khi phúc khảo mở khóa có kiểm soát.
Mọi lần sửa điểm hợp lệ đều bắt buộc có lý do và được ghi vào nhật ký.

## 3. Yêu cầu

- PostgreSQL 18
- Quyền tạo CSDL (ví dụ tài khoản `postgres`)
- Chạy các tệp theo đúng thứ tự dưới đây trên **CSDL trống**

## 4. Cấu trúc thư mục

```
Nhom3_DT22/
├── backup/
│   └── quan_ly_sinh_vien_dt22.dump      
├── docs/
│   ├── BaoCao_NhomXX_DT22.pdf          
│   ├── Slide_ThuyetTrinh_DT22.pptx     
│   └── NhatKy_LamViecNhom.pdf        
├── src/
│   ├── 01_schema.sql                    
│   ├── 02_data.sql                     
│   ├── 03_queries_views.sql             
│   ├── 04_procedures.sql                
│   ├── 05_functions.sql                
│   ├── 06_triggers.sql                  
│   └── 07_tests.sql                    
└── README.md
```

## 5. Hướng dẫn chạy

**Bước 1. Tạo CSDL trống**

```bash
createdb -U postgres db_dt22
```

**Bước 2. Chạy lần lượt các tệp**

```bash
psql -U postgres -d db_dt22 -f src/01_schema.sql
psql -U postgres -d db_dt22 -f src/02_data.sql
psql -U postgres -d db_dt22 -f src/03_queries_views.sql
psql -U postgres -d db_dt22 -f src/04_procedures.sql
psql -U postgres -d db_dt22 -f src/05_functions.sql
psql -U postgres -d db_dt22 -f src/06_triggers.sql
psql -U postgres -d db_dt22 -f src/07_tests.sql
```

Trong pgAdmin 4: mở Query Tool, nạp từng tệp và chạy theo cùng thứ tự.

**Bước 3. Xem kết quả kiểm thử**

`07_tests.sql` in kết quả từng ca bằng `RAISE NOTICE`
(ca hợp lệ: PASS, ca vi phạm: lỗi mong đợi được bắt).

## 6. Phục hồi từ bản sao lưu (cách thay thế)

```bash
createdb -U postgres db_dt22_restore
pg_restore -U postgres -d db_dt22_restore backup/dt22.backup
```

Kiểm tra nhanh:

```sql
SELECT count(*) FROM diem;      -- kỳ vọng: [số dòng]
SELECT count(*) FROM hoc_ky;    -- kỳ vọng: [số dòng]
```

## 7. Quy ước quan trọng của hệ thống

| Biến phiên | Ý nghĩa | Ai đặt | Ai đọc |
|---|---|---|---|
| `app.ly_do` | Lý do sửa điểm | Thủ tục cập nhật điểm | Trigger kiểm tra và ghi nhật ký |
| `app.cho_phep_mo_khoa` | `'on'` khi phúc khảo được phép mở khóa | Thủ tục phúc khảo | Trigger chặn mở khóa |

Mở khóa học kỳ **chỉ** hợp lệ qua thủ tục phúc khảo. `UPDATE hoc_ky`
trực tiếp sẽ bị trigger từ chối.

## 8. Danh sách đối tượng chính

| Loại | Tên | Tác giả |
|---|---|---|
| Procedure | `sp_khoa_so_hoc_ky` | Trường |
| Procedure | `sp_phuc_khao_mo_khoa` | Nguyên |
| Procedure | `sp_cap_nhat_diem_lo` | Anh |
| Function | [tên hàm] | [tác giả] |
| Trigger | [tên trigger chặn sửa/xóa] | Trường |
| Trigger | [tên trigger nhật ký] | Nguyên |
| Trigger | `trg_chan_mo_khoa_hk` | Anh |

## 9. Lưu ý

- `diem_tk` là cột sinh (GENERATED), không gán trực tiếp trong INSERT/UPDATE.
- [Ghi thêm lưu ý khác: tài khoản mẫu, dữ liệu mẫu dùng để demo...]
