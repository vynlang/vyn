# Changelog

Thay đổi hành vi của Vyn, ghi theo dạng *cũ → mới* kèm cách migrate. Mỗi mục
có fixture pin trong `selfhost/corpus/` và số đo ở `selfhost/I_NOTES.md`.

## 0.7.0 — chưa phát hành

Mục này đang được điền dần: bản đầy đủ (thêm `I1`, `I1b`, `I1c`, `I1d-2` và
`I3b`) chốt ở bước `I6` của `PLAN.md` §5. Trạng thái dưới đây là tại
`c94b0fe`: gate `13694` check / `1156` fixture / `314` link, `failures: 0`.

### Breaking

#### Field `private`/`protected` nay được kiểm (`I1d-7`)

- **Cũ**: label `private:`/`protected:` được parser chấp nhận nhưng `AField`
  không có trường nào mang nó, nên đọc/ghi field từ bất kỳ đâu vẫn compile
  và chạy.
- **Mới**: field `private`/`protected` chỉ truy cập được trong method của
  chính struct **truy cập qua** (`Box::peek` vẫn đọc `this.hidden` được). Ngoài
  struct: `error: 'Box::hidden' is private` / `'Box::guarded' is protected`
  (`hir/hir_builder.vyn:5806`), exit 1.
- **Phạm vi thật**: chỉ **field** được kiểm, và chỉ theo struct mang phép
  truy cập. Method (kể cả `private:` hay `class` mặc định private) vẫn gọi
  được từ ngoài, và câu báo lỗi in tên struct truy cập (`D::h`) chứ không
  phải struct khai báo (`B::h`).
- **Bốn lỗ hổng còn lại**, ghi ở `PLAN.md` → *Bổ sung sau I1d*: spec
  specialization bỏ `is_private`/`is_protected`, `.vym` không mang cờ access,
  `Box b = {1,2,3}` bỏ qua kiểm, và struct dẫn xuất vẫn đọc được field
  private của base (giới hạn có từ round 14, chưa sửa ở 0.7.0).
- **`class` mặc định private** giống C++ (`parsing/parser.vyn:4409-4412`):
  `class Point { int32 x; }` cho `x` private, `struct` vẫn mặc định public.
- **Cascade**: mỗi lần ghi bị từ chối sinh thêm
  `left-hand side of assignment is not assignable` — hai dòng cho một lỗi,
  giữ nguyên chứ chưa gộp.
- **Migrate**: đặt `public:` trước field cần dùng từ ngoài, hoặc thêm
  method/getter trong struct. `hir/type/57_class_field_types.vyn` phải thêm
  `public:` vì lý do này; comment trong file nói rõ.
- **Pin**: `hir/type/e_59_private_member.vyn` — 2 field, 4 dòng, exit 1.

#### `.` trên con trỏ thành lỗi nguồn (`I1d-7`)

- **Cũ**: `p.x` với `p` kiểu `T*` đi qua HIR rồi emitter/LLVM dừng với
  `invalid getelementptr indices` — không phải diagnostic nguồn.
- **Mới**: `error: member access on a pointer uses '->', not '.'`
  (`hir/hir_builder.vyn:5785-5789`), exit 1.
- **Migrate**: `p.x` → `p->x`.
- **Pin**: `hir/type/e_60_dot_on_pointer.vyn`.

### Added

- `static_cast` giữa con trỏ của hai lớp có quan hệ base/derived, **cả hai**
  chiều (`static_cast<D*>(pb)` và `static_cast<PB*>(pd)`), kể cả base khai
  báo bằng template-id (`TB<int32>` / `TD<int32>`); con trỏ không liên quan
  vẫn `static_cast: cannot convert from 'X' to 'Y'`
  (`hir/hir_builder.vyn:7636`, `:7685-7688`).
  Pin: `codegen/272_static_cast_base.vyn`.
  **Chưa đúng khi base không ở offset 0**: phép ép chỉ kiểm quan hệ tên rồi
  trả nguyên con trỏ (`codegen/emitter.vyn:3110-3112`), nên đa kế thừa và
  lớp dẫn xuất có vptr cho ra con trỏ trỏ nhầm subobject; `Base** → Derived**`
  cũng lọt qua vì `ptr_depth` không được so. Ghi ở `PLAN.md` → *Bổ sung sau I1d*.

### Giữ nguyên có chủ ý (không phải breaking)

- `sizeof` của mảng cục bộ `T name[N]` trả cỡ **một phần tử**, không phải
  `N * element`; `max_align_t` là 16/16 (LLVM x64; MSVC định nghĩa 8/8).
  Pin: `hir/type/sizeof_array.vyn`, `hir/type/sizeof_max_align.vyn` (`I1d-8`).
- Access-control đầy đủ (`protected` cross-class, `friend`) không có trong
  0.7.0, và ABI nguồn (`_ZTV<struct>`, không RTTI) là vi phạm có chủ ý của
  cả hai ABI — `spec/deferred.md` §2.3, `spec/vyn07.md` §3.
