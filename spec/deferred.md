# Tính năng chờ thiết kế

- **Trạng thái**: Draft — cần review
- **Ngày**: 2026-11-30

---

## 1. Tổng quan

Tài liệu này ghi những cấu trúc **chưa được thiết kế**. Nó khác `spec/dropped.md`:
ở đó là quyết định **loại bỏ** (có lý do, có thay thế, có one-way source compatibility);
ở đây là tính năng **chưa từng bị loại** — chỉ đơn giản là self-host không cần nên bị
bỏ qua khi làm 0.5–0.7, và chưa ai ngồi thiết kế.

Một mục nằm ở đây nghĩa là: parser chưa nhận, chưa có ngữ nghĩa, chưa có lịch. **Không**
được trích dẫn nó như thể Vyn hỗ trợ, và cũng **không** được trích dẫn như thể Vyn từ chối.

Vào danh sách khi: (1) self-host không cần; (2) không có quyết định loại bỏ; (3) muốn có
thì phải thiết kế trước khi viết code.

Ra khỏi danh sách bằng một trong hai đường: thiết kế xong → mở gói `I<n>` trong `PLAN.md`
§8; hoặc quyết định loại → chuyển sang `spec/dropped.md` kèm lý do và cách thay thế.

---

## 2. Danh sách

### 2.1. Lambda / closure

**Hiện trạng (đo 2026-11-30 bằng `selfhost/bootstrap/vyn-stage0.exe --hir`):**

```vyn
int32 main() {
    auto square = [](int32 n) -> int32 { return n * n; };
    return square(5);
}
```

```text
lambda.vyn:2:19: error: unexpected token in expression
lambda.vyn:2:20: error: expected ';' after declaration
```

Dạng không tên `fn (int32 n) -> int32 { ... }` cũng dừng ở đúng cột 19. Trong parser không
có nhánh lambda nào (`grep lambda|capture` trên `selfhost/parsing/parser.vyn`: 0 hit).
MIR thì **có** sẵn kind 18 `Lambda` với `func` / `closure` / capture list
(`selfhost/mir/mir.vyn:542-549`) — di sản từ oracle C++ — nhưng không có đường nào từ
parser/HIR sinh ra nó, nên nó là code chết cho tới khi có thiết kế.

**Vì sao chưa có:** self-host không cần. Toàn bộ compiler dùng hàm có tên và con trỏ dữ
liệu; không chỗ nào cần mang theo môi trường (environment) của một hàm.

**Câu hỏi phải trả lời trước khi implement:**

1. Capture theo giá trị hay theo tham chiếu, hay cả hai như C++ (`[=]` / `[&]` / `[x, &y]`)?
2. Capture có đi qua borrow checker không — một closure giữ `int32&` thì lifetime của nó
   được kiểm tra thế nào?
3. Closure object nằm ở đâu: stack, hay heap khi bị trả ra khỏi hàm?
4. Closure có phải `unsafe` không, và `unverified { }` áp lên thân closure hay lên chỗ gọi?
5. ABI khi truyền closure qua biên `extern "C"` — từ chối thẳng, hay hạ thành
   `(void* env, fn_ptr)`?

### 2.2. Function pointer

**Hiện trạng (cùng phép đo):**

```vyn
int32 add(int32 a, int32 b) { return a + b; }
int32 main() { int32 (*fp)(int32, int32) = add; return fp(1, 2); }
```

```text
fp.vyn:2:22: error: expected variable name
```

`parse_type` chỉ nhận `*` cho con trỏ dữ liệu; không có nhánh declarator con trỏ hàm. Trong
`selfhost/**/*.vyn` có **0** khai báo dạng `(*name)(...)`, tức là compiler tự host không dùng
tới nó.

**Vì sao chưa có:** cùng lý do 2.1 — self-host không cần. Dispatch trong compiler là
`if`/`switch` trên kind, không phải bảng con trỏ hàm.

**Câu hỏi phải trả lời trước khi implement:**

1. Calling convention ghi ở đâu (mặc định C ABI, hay cho phép chọn)?
2. Lifetime của hàm được trỏ tới — hàm top-level sống mãi, nhưng con trỏ hàm lấy từ
   method thì sao?
3. Gọi qua con trỏ hàm được kiểm tra gì? Nếu không kiểm tra được gì thì nó thuộc `unsafe`
   hay `unverified`?
4. Có `nullptr` cho con trỏ hàm không, và gọi nó có phải panic có kiểm soát?

---

### 2.3. ABI nguồn: vtable, RTTI, tên mangled

**Hiện trạng trước O6 (lịch sử — đã được O6a/O6b thay thế, xem dưới):** 0.7 ban
đầu **cố tình** không theo ABI nào. Codegen khi đó sinh tên symbol mang kiểu
Itanium nhưng không đúng chuẩn, và vtable không có RTTI:

- `_ZTV<struct>` (emitter `emit_vtable_symbol`, `emitter.vyn:5435`) chỉ là tên có hình
  dạng Itanium; bộ chữ ký hàm thì theo kiểu MSVC (`?f@PB@@YHAAV@Z`). Hai hệ
  trộn nhau trong cùng một object.
- Vtable Vyn không có cặp RTTI ở hai slot đầu (offset-to-top / typeinfo pointer)
  như Itanium, cũng không có Complete/Object locator như MSVC. `dynamic_cast`,
  `typeid`, `catch` theo kiểu C++ vì thế **không thể** chạy trên object Vyn.
- Hàm thành viên mang kiểu MSVC nhưng không có thunk điều chỉnh `this` cho đa
  kế thừa; tham số/thứ tự trả về khác cả hai ABI (con trỏ trả về, `sret`).
- Không có `noexcept`, exception table, hay `#pragma pack` ảnh hưởng layout. (O6a đã thêm `noexcept` vào AST/HIR/MIR/module interface và `#pragma pack` vào layout MSVC; exception table vẫn chưa có — xem `selfhost/O_NOTES.md` §O6a.)
- Hàm của một **specialization** không mangle được: tên kiểu trong chữ ký là tên
  mangle (`slice<int32_t>`), `emit_mangle_type` không có nhánh nào cho nó nên rơi vào
  `fail` `type mangling is out of scope for H6.2b`; cờ constructor so **literal** nên
  cũng không nhận ra `slice<int32_t>::slice`. Đo được ở `PLAN.md` §I1d-11.
  **Đã sửa ở O6a:** `emit_mangle_type` gọi `vt_emit_spec_value`
  (`selfhost/codegen/emitter.vyn:4455-4462`), `is_ctor_name` dừng ở `<`
  (`:4581-4582`).

**Quyết định của 0.7**: vi phạm cả Itanium C++ ABI lẫn MSVC ABI là **có chủ ý**,
không phải bỏ sót. 0.7 chỉ cần self-host: mọi object trong một bản build cùng
một compiler, không có object của C++ nào trộn vào, và không có `dynamic_cast`
trong subset. Khoá một ABI đúng chuẩn ngay bây giờ là tự tay cố định layout
(`vptr`, thừa kế ảo, đa kế thừa, thứ tự destructor, `vcall` thunk) trước khi có
số đo nào cho biết cái nào thực sự cần — cùng lý do 0.6 ghi `max_align_t` là
chỗ lệch đã biết thay vì sửa nó.

**Hệ quả phải nói rõ**: truyền class có hàm ảo, hoặc gọi ảo xuyên biên giới
Vyn ↔ C++ **hôm nay không hoạt động**. Không được ghi là tương thích ABI.

**Điều kiện mở lại**: có use case FFI thật cần gọi hàm ảo hoặc truyền object
đa hình vào thư viện C++/Win32. Gói 7.x sẽ phải chọn **một** ABI (Itanium là
ứng viên vì LLVM/clang dùng), khoá nó bằng fixture ABI (`sizeof`, offset
`vptr`, thứ tự vtable, tên symbol) và chỉ khi đó mới thêm `dynamic_cast`/RTTI.

**Olympia (0.6.1–0.7.0): O0–O5 không mở ABI.** Dòng trả nợ `O0`–`O5`
([OLYMPIA_PLAN.md](../OLYMPIA_PLAN.md)) **không** đụng §2.1/§2.2/§2.3: nó không
thêm `unverified fn`, không sửa layout, không đổi tên symbol, không thêm RTTI.
(Ghi chú: tài liệu đó đánh số riêng `O0`–`O5`, **không** trùng `I0`–`I10` của
`PLAN.md`.) O6a/O6b bên dưới mới là phần mở ABI của 0.7.0, và **chỉ** mở phần
ABI nêu ở hai mục dưới.

**Quyết định O6 (Demeter) — mở ABI có chủ ý, theo từng nền tảng.** Điều kiện
mở lại ở trên đã được thoả: cần gọi hàm ảo và truyền `std::vector`-tương đương
giữa Vyn và C++ biên dịch bằng MSVC trên Win64. Mỗi nền tảng là **một** chiến
dịch riêng, mỗi binary chỉ có **một** ABI, không trộn hai ABI:

- **O6a = MSVC / LLP64 (Win64)**, ✅ xong (0.7.0): `long` 4 byte (`int32`),
  `long long` 8 byte, con trỏ 8 byte, `max_align_t` 8/8; layout struct theo
  quy tắc MSVC (thứ tự field, padding, đa kế thừa có thêm `vptr` cho mỗi
  base đa hình kế tiếp); vtable MSVC (Complete/Object locator, kèm RTTI
  `??_R4`/`??_R0`/`??_R3`/`??_R2`/`??_R1` và `??_7type_info@@6B@`; `dynamic_cast`/
  `typeid` vẫn chưa hỗ trợ — keyword chỉ có ở lexer, chưa có ngữ nghĩa); giữ
  mangle hàm MSVC, bổ sung mangle specialization; thunk điều chỉnh `this`;
  `#pragma pack` ảnh hưởng layout.
  Layout `std/` (`vector`, `string`, `hash_map`, `hash_set`, `slice`, `unique_ptr`,
  `optional`, `expected`, cùng `rt.__vyn_file`) phải
  khớp `std::` tương ứng hoặc đổi tên. Khoá bằng fixture ABI
  `selfhost/abi/o6a_abi_layout.vyn` + reference C++ (`clang++ -target
  x86_64-pc-windows-msvc`) + golden `selfhost/abi/expected.txt`, cổng
  `selfhost/o6a_abi.ps1`; hình dạng C++ interop của O6a khoá bằng cổng
  `selfhost/o6a_interop.ps1` + `selfhost/abi/o6a_interop_vyn.vyn` /
  `o6a_interop_cpp.cpp` / `o6a_interop_expected.txt`. Kết quả: ABI gate
  PASS 87/87, interop gate PASS 13/13 (scope C ABI + layout `vector<int32>`
  32 B + vtable MSVC base/override). Binding trực tiếp tên member/free C++
  theo mangling C++ thật và layout `std::vector` 24 B **hoãn lại**: mangling
  Vyn giữ nguyên bản đóng băng (free thiếu `A`, member kiểu free có `this`
  tham số đầu, `?0Name...@AE`), và `std/` chờ Iris chốt ánh xạ; đổi sẽ cần
  quyết định mangling và re-bless golden có chủ ý từng fixture.
- **O6b = Itanium / LP64 (Linux x64)**, ✅ xong (M1–M4, 0.7.0): cờ
  `--platform <win64|linux-x64>` (mặc định `win64`, giữ nguyên `--target`), golden
  keyed `platform=win64|linux` (`selfhost/golden/linux/` **1 211 fixture / 14 327
  check / 0 lỗi**), chuẩn hoá đường dẫn `out.o`/`/`, harness Bash `build.sh` /
  `check_golden.sh`; `long` 8 byte (`int64`), `max_align_t` 16/16, layout LP64
  (base/vptr/EBO/tail padding), vtable Itanium có cặp offset-to-top/RTTI đầu,
  mangle Itanium, thunk `_ZThn`, RTTI `_ZTV`/`_ZTS`/`_ZTI`; interop C++ Linux
  20/20 dòng.

- **I11 = ABI nguồn + binding C++ trực tiếp (0.7.2)**, ✅ xong: mangling chuẩn
  MSVC (calling convention `A`, member `QEAA`/`QEBA`, ctor/dtor `??0`/`??1`,
  pointer `PEAU`/`PEAV`, free function không module-qualify) và Itanium
  (`_Z...`, `C1`/`D1` alias, RTTI/thunk); parser nhận `extern "C++"` cho
  free function/member/ctor/dtor/struct; declaration-only (`;`) phát LLVM
  `declare`; aggregate by-value MSVC x64 (1/2/4/8 byte qua thanh ghi, lớn hơn
  hoặc non-trivial qua hidden pointer) và SysV; `.vym`/module import giữ cờ
  `virtual`/`override`/`pure` và `sym_name` free function. Fixture hai chiều
  chính thức `selfhost/abi/i11_binding_*` (struct by-value, free/member/ctor/
  dtor, vtable/RTTI, `extern "C++"`, không thunk tay) xanh 4 toolchain qua
  `selfhost/i11_binding.ps1` (Win64 clang++, Win64 MSVC `cl`/`link`, Linux
  clang++, Linux g++). `import cpp` **tự parse header** và layout
  `std::vector` 24 B / layout `std/` vẫn chưa làm (chờ Iris chốt; `S11`);
  `union`, overload `const`, virtual base vẫn để sau.

Nghiệm thu O6a (hình dạng đã chốt, 2026-12-22): `.cpp` biên dịch bằng MSVC
gọi trực tiếp export `extern "C"` của Vyn không cần wrapper/shim C trên Win64,
mirror khai layout `vector<int32>` của Vyn (32 B) và đọc field Vyn ghi, và gọi
hàm ảo qua vtable MSVC do Vyn phát (base + override) — cổng
`selfhost/o6a_interop.ps1` PASS; fixture ABI xanh so với `cl`/`clang -target
*-msvc`; không fixture cũ nào đỏ nếu không có lý do ghi lại (không re-bless
hàng loạt); `check_repro.ps1` xanh. Gọi tên member/free C++ trực tiếp không
shim (`std::vector` source-level tương thích) và layout `std::vector` 24 B nằm
ngoài nghiệm thu O6a, hoãn tới khi Iris chốt `std/` và có quyết định đổi
mangling/re-bless golden. Không đổi cú pháp Vyn (ABI là ngữ nghĩa máy).

Ràng buộc ABI dành cho dự án **Iris** (ánh xạ ABI Vyn ↔ C++): **`std/arena.vyn`
không lộ quyền sở hữu bộ nhớ ra biên FFI** — arena sở hữu và tự free toàn bộ,
không trả con trỏ, không API release công khai. `__vyn_alloc`/`__vyn_free` giữ
nguyên trong runtime cho FFI, chỉ ngừng dùng nội bộ. Nếu arena trả ownership ra
ngoài thì đó **đã là** một quyết định ABI và thuộc về 7.x, không phải Olympia.

---

## 3. Quan hệ với 0.7 và dòng 7.x

0.7.0 (Olympia) đã mở §2.3 theo hai chiến dịch O6a/O6b; 0.7.2 (`I11`, xem trên) làm
nốt mangling chuẩn hai nền và binding trực tiếp member/free/ctor/dtor bằng
`extern "C++"`. Phần còn lại của §2.3 — tự parse header (`import cpp`), layout
`std::vector` 24 B và 8 layout `std/`, `union`, overload `const`, virtual base —
**chưa** làm và **chờ Iris** chốt (`S11`; `PLAN.md` §8). Còn §2.1/§2.2 (lambda/closure, function pointer) vẫn **chờ thiết kế**;
hai mục đầu không nằm trong bảng 8 cấu trúc của `PLAN.md` `I1`
vì parser từ chối chúng bằng lỗi chung, không có thông điệp `not supported in the Vyn subset`
để pin. Hàng tương ứng ở `PLAN.md` §8 đánh dấu **chờ thiết kế**; mỗi mục khi được thiết kế
xong sẽ thành một gói `I<n>` riêng, không gộp vào bản đang chạy.
