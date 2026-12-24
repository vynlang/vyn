# Vyn 0.7 — Hợp đồng ngôn ngữ

- **Trạng thái**: Accepted (I1) — chốt ở mức tài liệu; `I3` (`unverified { }`) đã
  ship qua `O3` trong 0.7.0; bước còn lại của kế hoạch ngôn ngữ (nay 0.7.1) là
  `I3b` (tước B1/B2 khỏi `unsafe`) rồi `I4`–`I6`, xem [PLAN.md](../PLAN.md).
- **Ngày**: 2026-12-01
- **Phiên bản ngôn ngữ**: chưa đổi (`0.6` → `0.7` chỉ ở I6); 0.7.0 là Olympia,
  tài liệu này ghi phần *ngôn ngữ* mà 0.7.x thêm vào.
- **Danh sách drop**: [dropped.md](dropped.md) là nguồn duy nhất; tài liệu này
  không chép lại lý do/thay thế của từng cấu trúc bị loại.

---

## 1. Bảng quyết định

| Cấu trúc | Quyết định 0.7 | Ở đâu |
|---|---|---|
| `static_assert(cond[, "msg"]);` | **implement** | §2 |
| `p - q` hai con trỏ | **implement** (năng lực A) | §3 |
| `union` | drop | [dropped.md](dropped.md) §2.1 |
| `constinit` | drop | [dropped.md](dropped.md) §2.2 |
| `try` / `catch` / `throw` | drop | [dropped.md](dropped.md) §2.3 |
| `goto` / label | drop | [dropped.md](dropped.md) §2.4 |
| `final` | drop | [dropped.md](dropped.md) §2.5 |
| `using namespace` | drop | [dropped.md](dropped.md) §2.6 |
| `T a(x)` (direct-init) | đã chốt drop, **chưa thi hành** | [dropped.md](dropped.md) §3 |

`lambda`/closure và function pointer **không** nằm trong bảng: chúng chưa từng
được thiết kế, ghi ở [deferred.md](deferred.md), quyết định thuộc 7.x.

---

## 2. `static_assert`

```ebnf
static_assert_stmt = "static_assert" "(" expression [ "," string_literal ] ")" ";" ;
```

Ngữ nghĩa:

- `expression` phải gấp được thành **hằng tại HIR** (literal, `sizeof`/`alignof`,
  toán tử số học/so sánh/logic, ternary) — cùng bộ gấp hằng dùng cho `if constexpr`
  (`hir_builder.vyn` `eval_const_expr`).
- `false` → `error: static assertion failed` (kèm `: "msg"` nếu có chuỗi).
- Không phải hằng → `error: static_assert condition is not a constant expression`.
- Câu lệnh **không sinh code**: HIR hạ nó thành câu lệnh rỗng (kind 13), nên MIR
  và codegen không có nhánh nào cho `static_assert`.
- Vị trí: trong thân hàm (block scope). Namespace scope **chưa** hỗ trợ ở 0.7 —
  parser báo `expected a type`; đây là giới hạn đã biết, không phải drop.

Site: `parser.vyn` `parse_static_assert`, `hir_builder.vyn` `build_stmt` kind 17.

| Fixture | Kỳ vọng |
|---|---|
| `selfhost/corpus/hir/constexpr/63_static_assert_ok.vyn` | exit 0, không chẩn đoán |
| `selfhost/corpus/hir/constexpr/e_11_static_assert_false.vyn` | `static assertion failed: "..."` |
| `selfhost/corpus/hir/constexpr/e_12_static_assert_nonconst.vyn` | `... is not a constant expression` |

---

## 3. Trừ con trỏ

```ebnf
pointer_difference = pointer_expression "-" pointer_expression ;
```

Ngữ nghĩa:

- Chỉ trong `unsafe { }` — đây là **năng lực A**, không phải cú pháp mới.
- Hai toán hạng phải cùng kiểu con trỏ (`same_type`); khác kiểu →
  `error: '-' between incompatible types`.
- Kết quả `int64`, **đơn vị phần tử**: `(ptrtoint p - ptrtoint q) / sizeof(*p)`
  (emitter `lower_binary`, nhánh hai con trỏ).
- Đơn vị là `sizeof(*p)` thật của phần tử: con trỏ (`T**`) là 8, struct là
 **layout mà emitter in ra** (`%struct.Name`: field kế thừa đã flatten, mỗi
 field căn chỉnh theo alignment tự nhiên, tổng làm tròn lên alignment của
 struct) — `{int32,int32,int32}` = 12, `{int8,int32,int8}` = 12, đúng bước
 nhảy mà `p + n` dùng qua `getelementptr`. `sizeof_type`
 (`emitter.vyn:1313`) gọi `struct_size` (`:1424`); nhánh `p - q`
 (`emitter.vyn:2992`, `lower_binary`) và `new T` (`:4313`, `lower_new`) dùng
 cùng helper, nên cấp phát và phép trừ không lệch nhau. Kích thước **không**
 đi qua `MStruct.bnames`: base không phải subobject trong kiểu in ra, nên
 cộng thêm base sẽ mô tả một layout không hề được emit. Thứ tự field trong
 `MStruct.fields` do `MirBuilder::push_hfields` (`mir_builder.vyn:3844`) dựng
 **đệ quy** theo base: field của ông trước, rồi của cha, rồi của chính struct
 — trước đây chỉ copy base trực tiếp nên field của ông bị mất và phép truy
 cập rơi về index 0.
- `sizeof()` fold ở HIR theo `layout_struct` (`hir_builder.vyn:1672`), nay
 dựng **cùng** danh sách field phẳng trên: base depth-first qua
 `add_flat_fields`, rồi field riêng, cộng một `ptr` vptr khi struct đa hình.
 Vì vậy `sizeof(PolyD)` = `%struct.PolyD` = 16; trước I1b nó cộng dồn
 subobject từng tầng nên ra 32. Specialization dựng layout qua
 `layout_spec` (`hir_builder.vyn:9446`), nay cũng đi qua chính
 `add_flat_fields`: `sizeof(D<int32>)` với
 `template <typename T> struct D : PB` khớp `%struct` và bước nhảy con trỏ
 (16); trước I1c nó vẫn cộng nguyên base subobject nên ra 32.
- Struct đa hình: vptr là **slot đầu của kiểu in ra**, không nằm trong
 `MStruct.fields`. `lower_new` (`emitter.vyn:4313`) vì vậy ghi
 `zeroinitializer`, gọi `init_vptr` (`:4759`, cùng helper với nhánh `alloca`)
 rồi mới ghi tham số từ slot 1; tham số 0 từng đè lên vptr, và object trên
 heap không có vtable. Aggregate init của struct đa hình (`P p = {5}`) dùng
 cùng offset: `lower_init_list_into` (`emitter.vyn:4415`) gọi `init_vptr`
 sau `zeroinitializer` rồi GEP phần tử thứ `i` tại `i + 1`; trước I1c nó
 ghi phần tử 0 vào slot vptr và vtable ghi đè mất giá trị.
- Struct phải **đầy đủ**: field by-value không được là chính struct đó, kể cả
 qua base/field trung gian (`walk_by_value`, `hir_builder.vyn`); vi phạm →
 `error: struct 'S' contains itself by value`. Trước I1b khai báo này làm
 `sizeof_type`/`struct_size` đệ quy đến tràn stack (`0xC00000FD`). I1c
 đóng nốt hai lỗ: cạnh **base** trỏ lại struct đang trên đường đi cũng báo
 lỗi (trước đó `st != 0` nuốt im lặng), và cache `cvis_` được cấp theo
 **chỉ số toàn cục** (`nstructs + k` của specialization) nên không còn ghi
 quá khối khi field của spec này trỏ sang spec khác. Chuỗi base sâu quá 64
 báo `error: struct nesting is too deep at '…'` thay vì cắt im lặng.
- `max_align_t` là `i128`, 16 byte: `llvm_type`, `sizeof_type` và HIR
 `type_size` cùng một con số, nên `(&s + 1) - &s` chia đúng 16. Đây là ABI
 của LLVM x64; MSVC định nghĩa `max_align_t` là 8/8, nên truyền by-value
 giữa Vyn và C++ MSVC vẫn không tương thích — chưa đổi trong 0.7.
 Pin: `hir/type/sizeof_array.vyn` và `hir/type/sizeof_max_align.vyn`.
 `sizeof` của một mảng **cục bộ** trả cỡ **một phần tử**, không phải cỡ cả
 mảng: đó là hình dạng duy nhất của `array_size` mà grammar cho viết
 (`sizeof(<array type>)` và field mảng đều bị parser từ chối), và bước nhảy
 con trỏ dùng cùng con số nên hiện không lệch. Sửa thành `N * element` phải
 làm cùng lúc với array-field layout, không làm lẻ.
- **ABI nguồn — vi phạm có chủ ý**: vtable in ra là `_ZTV<struct>` (emitter
  `emit_vtable_symbol`, `emitter.vyn:5435`) — mượn *hình dạng* tên Itanium nhưng không
  có RTTI (offset-to-top/typeinfo, không có thunk điều chỉnh `this`), trong khi
  tên hàm thành viên theo kiểu MSVC (`?f@PB@@YHAAV@Z`). Object Vyn vì thế
  **không** tương thích Itanium C++ ABI lẫn MSVC ABI: `dynamic_cast`/`typeid`
  của C++ không thể chạy trên nó, và truyền class đa hình qua biên giới C++
  chưa hoạt động. Đây là quyết định của 0.7 (self-host không cần), không phải
  bỏ sót; gói 7.x sẽ chọn một chuẩn và khoá bằng fixture — xem
  `spec/deferred.md` §2.3.
- `new` trên template-id (`new Box<int32>(7)`) resolve về specialization
 trước khi lưu kiểu HIR (`build_new`, `hir_builder.vyn:7569`): trước I1c
 kiểu giữ tên chưa resolve nên `find_struct` trượt, không có
 vptr/zeroinit và tham số bị ghi như kiểu scalar.
- `p + q` (cộng hai con trỏ) vẫn bị từ chối: `adding two pointers is not
  supported in the Vyn subset` — C++ cũng cấm, không có gì để thay thế.
- `p ± n` (con trỏ ± số nguyên) giữ nguyên hành vi cũ (GEP).

Site: `hir_builder.vyn` `build_binary` (nhánh `+`/`-`), `emitter.vyn` `lower_binary`.

| Fixture | Kỳ vọng |
|---|---|
| `selfhost/corpus/codegen/250_ptr_sub.vyn` | link + chạy: exit 0 (`d == 3`, `e == 2`, `z == 0`) |
| `selfhost/corpus/codegen/251_ptr_sub_ptrptr.vyn` | link + chạy: exit 0 (`int32**`: `d == 1`, `void**`: `e == 2`) |
| `selfhost/corpus/codegen/252_ptr_sub_struct.vyn` | link + chạy: exit 0 (struct 16 byte: `d == 1`; `new Pair()` cấp 16) |
| `selfhost/corpus/codegen/253_struct_layout.vyn` | link + chạy: exit 0 (`{int32×3}` 12 B và `{int8,int16}` 4 B: `d == 1`; `new Q()` cấp 12) |
| `selfhost/corpus/codegen/254_struct_inherit.vyn` | link + chạy: exit 0 (base rỗng, đa base, 3 tầng, base đa hình: `(&x+1)-&x == 1`; `new` + ghi field) |
| `selfhost/corpus/codegen/255_struct_deep_inherit.vyn` | link + chạy: exit 0 (`G → M → L` 3 tầng: ghi/đọc `g`, `m`, `l` qua cả stack và `new`, `{int32,int16,int8}` = 8 B; `R : Q : P` đa hình 3 tầng) |
| `selfhost/corpus/codegen/256_new_poly_args.vyn` | link + chạy: exit 0 (`new` trên struct đa hình: `x`/`y` đúng, dispatch đúng, `new` không tham số) |
| `selfhost/corpus/codegen/257_sizeof_layout.vyn` | link + chạy: exit 0 (`sizeof` = layout in ra = bước nhảy: 4/8/16/16) |
| `selfhost/corpus/codegen/258_max_align_t.vyn` | link + chạy: exit 0 (`i128` 16 B; `{max_align_t,int8}` = 32 B) |
| `selfhost/corpus/hir/type/e_55_ptr_add.vyn` | `adding two pointers ...` |
| `selfhost/corpus/hir/type/e_56_struct_contains_itself.vyn` | `struct 'S' contains itself by value` |
| `selfhost/corpus/codegen/259_new_template_args.vyn` | link + chạy: exit 0 (`new Box<int32>(42)`, `new Box<int64>(9e9)`; `sizeof` 4/8) |
| `selfhost/corpus/codegen/260_sizeof_spec_layout.vyn` | link + chạy: exit 0 (`sizeof(D<int32>)` = `sizeof(PB)` = 16, bước nhảy 16) |
| `selfhost/corpus/codegen/261_init_list_poly.vyn` | link + chạy: exit 0 (`P p = {5}`: `p.x == 5`, dispatch `id() == 7`) |
| `selfhost/corpus/hir/type/e_57_cycle_via_spec.vyn` | `struct 'S' contains itself by value` (chu trình qua `Box<S>`) |

---

## 4. Ngoài phạm vi 0.7

- `T a(x)`: đã chốt drop nhưng **chưa** thi hành — parser vẫn nhận dạng này như
  call constructor cho struct; xem [dropped.md](dropped.md) §3. Đây là thay đổi
  breaking, không nằm trong bảng 8 cấu trúc của I1.
- `unverified { }`: I3 — đã ship qua `O3` trong 0.7.0. `unsafe` mất B1/B2: I3b —
  còn lại. Cả hai đổi ngữ nghĩa, không đổi cú pháp đã có.

---

## 5. Kiểm chứng

Golden ghi bằng `selfhost/update_golden.ps1 -Reason I1`/`-Reason I1b` (provenance
`expected:I1`), sau đó `selfhost/build.ps1 -SelfLink -Golden` phải xanh. Số đo
cụ thể ở [../selfhost/I_NOTES.md](../selfhost/I_NOTES.md) mục I1.
