# Changelog

Thay đổi hành vi của Vyn, ghi theo dạng *cũ → mới* kèm cách migrate. Mỗi mục
có fixture pin trong `selfhost/corpus/` và số đo ở `selfhost/I_NOTES.md`.

## 0.6.0 — 2026-12-07

Chỉ đóng dấu: dòng H10 (bug-compat, 57 mục loại A `fixed`/`accepted`) xong
2026-11-28, nhưng khi đó version trong code vẫn `0.5.0` nên chưa có mốc phát
hành. Bước `I0` bump `buildinfo.vyn:19` và default `-Version` (`build.ps1:52`)
sang `0.6.0`, không đổi hành vi ngôn ngữ nào — gate giữ nguyên số.

- **Cũ**: `vyn --version` → `vyn 0.5.0 (<hash>)`.
- **Mới**: `vyn --version` → `vyn 0.6.0 (<hash>)`. Ai parse output `--version`
  thì phải sửa; không có thay đổi cú pháp, ngữ nghĩa hay ABI nào khác.
- **Fixture / golden**: không thêm, không đổi byte nào.
- **Gate**: golden `13815` check / `0` failures (1167 fixture, 314 link),
  stage1 == stage2 == self-link
  `316679430D0439D6C213CDD759ED43D555AE2A4465B54958699352D700DCC8C2`
  (27 271 168 B); `check_repro.ps1` → **REPRO PASS** (83 artifact,
  stage 1 SHA-256 `6C4F188C…F054`). SHA khác bản `0.5.0` chỉ vì chuỗi
  `--version` được nhúng trong binary, không có thay đổi nào khác.

## 0.7.0 — 2026-12-23

**Olympia** — bản trả nợ sau 0.6.0, phát hành 2026-12-23. `vyn --version` →
`vyn 0.7.0 (<hash>)` (bump `selfhost/app/buildinfo.vyn:19`, default
`-Version` `selfhost/build.ps1:52`, `selfhost/build.sh:71`).

- **O0–O5**: baseline đo (`o0_audit.ps1`), arena (`std/arena.vyn`), borrow
  counter (`mutable_depth`), tách `unsafe` khỏi `unverified`, `expected` +
  `discard`, accessor `std/` trả `T&`/`const T&` + NLL-lite/reborrow (chi tiết
  breaking ở dưới).
- **O5.5 Hecate**: golden keyed theo nền tảng (`selfhost/golden/win64/`),
  chuẩn hoá đường dẫn, harness Bash Linux (`build.sh`, `check_golden.sh`).
- **O6a Demeter (Win64 MSVC/LLP64)**: layout/vtable/RTTI/thunk, `#pragma pack`,
  `noexcept`, member-template call; `o6a_abi.ps1` **PASS 87/87**,
  `o6a_interop.ps1` **PASS 13/13**.
- **O6b Persephone (Linux Itanium/LP64)**: M1–M4 xong — `--platform
  <win64|linux-x64>`, layout LP64/IR, runtime/driver/link Linux + seed ELF,
  Itanium mangling/vtable/RTTI/thunk + interop C++ Linux 20/20; port Bash
  `freeze_golden.sh`/`update_golden.sh` và `selfhost/golden/linux/`
  **1 211 fixture / 14 327 check / 0 lỗi** (`platform=linux`, oracle
  `232CA4EF…`, runtime `89D366E4…`).
- **Gate Win64 không đổi**: `golden/win64` **1 195 fixture / 14 143 check / 0
  lỗi**; `o0_audit.ps1 -Check` **OK** (coverage **57.56 %**, `logical=47824`,
  `unsafe_lines=20295`, `unverified_lines=1063`, std 45.16 %, selfhost 58.00 %,
  corpus âm 12/6/6/0); `check_repro.ps1` **REPRO PASS** (91 artifact,
  stage1/stage2/self-link byte-identical, 27 451 392 B — SHA phụ thuộc git hash
  của commit build); Windows `rt.obj` `DAFD7D23…` (11 743 B, không đổi);
  `build.sh --golden` WSL **BOOTSTRAP PASS** + golden parity PASS.
- **Tạm dừng và bàn giao**: dự án tạm dừng phát triển tính năng sau 0.7.0.
  **Loki** tiếp tục **nghiên cứu an toàn**; **Iris** tiếp tục **làm ABI**
  (bản đồ Vyn ↔ C++). Cả hai được dùng phiên bản này (**0.7.0**). Kế hoạch
  hoàn thiện ngôn ngữ trong `PLAN.md` (nguyên 0.7.0) dịch sang **0.7.1**,
  0.7.1 → **0.7.2**, … và vẫn dừng ở `I1d`.
- **Ngôn ngữ trong cây 0.7.0**: ngoài Olympia, bản này cũng mang các thay đổi
  `I1d`/breaking đã ghi dưới đây (chúng đã có trong compiler 0.7.0; phần kế
  hoạch tương lai của dòng ngôn ngữ nằm ở `PLAN.md` 0.7.1+).

### Breaking

#### Field `private`/`protected` nay được kiểm (`I1d-7`)

- **Cũ**: label `private:`/`protected:` được parser chấp nhận nhưng `AField`
  không có trường nào mang nó, nên đọc/ghi field từ bất kỳ đâu vẫn compile
  và chạy.
- **Mới**: field `private`/`protected` chỉ truy cập được trong method của
  chính struct **khai báo** field (`Box::peek` vẫn đọc `this.hidden` được). Ngoài
  struct: `error: 'Box::hidden' is private` / `'Box::guarded' is protected`
  (`hir/hir_builder.vyn:5868`), exit 1.
- **Phạm vi**: cả **field** lẫn **method**. Method `private`/`protected` (kể cả
  `class` mặc định private) chỉ gọi được trong member của struct khai báo:
  `class C{int32 secret(){...}}; C c; c.secret()` → `'C::secret' is private`
  (`check_method_access`, `hir/hir_builder.vyn:4364-4396`, gọi ở `:6311`).
  Câu báo lỗi in tên struct **khai báo** field (`'B::h'`, không phải
  `'D::h'`) và phép kiểm cũng tính theo struct đó; xem mục kế tiếp.
- **Năm đường khác nay cùng luật** (`I1d-9`): specialization giữ cờ access
  (`TB<int32> b; b.hidden = 1` → `'TB<int32_t>::hidden' is private`),
  `.vym` mang cờ theo field **và** theo method (`#p`/`#r`, file cũ vẫn đọc
  được), và
  `Box b = {1,2,3}` chạy cùng phép kiểm với `b.x`. Trước đó năm đường đều
  đọc được field private: thêm `D() : h(5)` khởi tạo field của base
  (`'B::h' is private`, `build_ctor_member_assign`,
  `hir/hir_builder.vyn:2947-2952`) và `auto [x] = b;`
  (`'Box::hidden' is private`, `build_structbind`, `:4570-4573`).
  Aggregate còn báo đúng struct khai báo khi derived che tên field của base
  (`struct D:B{int32 h;}; D d = {1,2}` → `'B::h'`, không còn `'D::h'`):
  `flat_fields` ghi struct khai báo vào `ffown_` (`:1730`), phép kiểm đọc
  từ đó (`:5001-5007`). Designator cũng chọn field của chính struct đích chứ
  không lấy entry đầu tiên khớp tên: `struct B{int32 h;}; struct
  D:B{private:int32 h;}; D d={.h=1}` báo `'D::h' is private` (trước đó ghi
  `B::h` và compile 0), còn khi `B::h` private và `D::h` public thì `{.h = 1}`
  hợp lệ (`:4931-4944`).
- **`class` mặc định private** giống C++ (`parsing/parser.vyn:4408-4412`):
  `class Point { int32 x; }` cho `x` private, `struct` vẫn mặc định public.
- **Nhãn method đi qua `.vym`** (`I1d-10`): trước đó method `private` import
  từ module khác vẫn gọi được vì `ModMethod` không có cờ access. Nay mỗi
  record private/protected mang thêm token ` #p`/` #r` sau dấu phân cách hai
  byte (`module_io.vyn:332-345`), reader đọc lại (`:1561-1602`) và
  `pipeline.vyn:379-381` chép sang `AFunction` đã merge, nên
  `check_method_access` áp cùng luật cho method import. Record public giữ
  nguyên byte. Chặn đầu-cuối qua ranh giới module *chưa* có fixture: xem
  *Giới hạn còn lại*.
- **Cascade**: mỗi lần ghi bị từ chối sinh thêm
  `left-hand side of assignment is not assignable` — hai dòng cho một lỗi,
  giữ nguyên chứ chưa gộp.
- **Migrate**: đặt `public:` trước field cần dùng từ ngoài, hoặc thêm
  method/getter trong struct. `hir/type/57_class_field_types.vyn` phải thêm
  `public:` vì lý do này; comment trong file nói rõ.
- **Pin**: `hir/type/e_59_private_member.vyn` — 2 field, 4 dòng, exit 1;
  `e_69_private_method_call.vyn` (method private gọi từ ngoài, exit 1),
  `e_70_private_method_member.vyn` (gọi trong member, exit 0),
  `e_71_protected_method_call.vyn` (method `protected`, exit 1).

#### Method của struct dẫn xuất không còn đọc field private của base (`I1d-9`)

- **Cũ**: phép kiểm access tính theo struct truy cập, nên `struct D : B`
  đọc được field `private` của `B` (`int32 peek() { return this.h; }`
  compile và chạy).
- **Mới**: phép kiểm tính theo struct **khai báo** field, giống C++:
  `error: 'B::h' is private` ở cả chỗ gọi ngoài lẫn trong method của `D`.
  `protected` của base đọc từ lớp dẫn xuất cũng bị từ chối (C++ cho phép;
  access control ở đây chưa mô hình kế thừa — `PLAN.md` §I1d-8).
- **Migrate**: chuyển field sang `protected`/`public` nếu lớp dẫn xuất cần,
  hoặc thêm getter trong base.
- **Pin**: `hir/type/e_63_private_inherited.vyn`, `e_61_private_spec.vyn`,
  `e_62_private_aggregate.vyn` (vòng review 1); `e_64_private_ctor_init.vyn`,
  `e_65_private_structbind.vyn`, `e_66_private_shadow_aggregate.vyn` (vòng
  review 2) cho ba đường ở mục *Năm đường khác nay cùng luật*.

#### `.` trên con trỏ thành lỗi nguồn (`I1d-7`)

- **Cũ**: `p.x` với `p` kiểu `T*` đi qua HIR rồi emitter/LLVM dừng với
  `invalid getelementptr indices` — không phải diagnostic nguồn.
- **Mới**: `error: member access on a pointer uses '->', not '.'`
  (`hir/hir_builder.vyn:5845`), exit 1.
- **Migrate**: `p.x` → `p->x`.
- **Pin**: `hir/type/e_60_dot_on_pointer.vyn`.

#### `unsafe` không còn tắt borrow/lifetime; thêm `unverified { }` (Olympia/O3)

- **Cũ**: `unsafe` tắt cả năm nhóm — A, B1 (4 diagnostic borrow/lifetime),
  B2 (state borrow), C1 (move guard ở MIR) và C2 (bounds check mảng tĩnh) —
  bằng early-return ở `check_borrow` / `check_assign_borrow` / `check_return` /
  `check_ref_binding` / `register_borrower`; code dựa vào đó biên dịch được
  dù borrow sai.
- **Mới**: `unsafe` = **A + C2** — chỉ cấp quyền thao tác thô và vẫn bỏ
  bounds check mảng tĩnh (`emitter.vyn:958`, `:960`); B1/B2 **luôn chạy**
  như safe code, nên borrow sai trong `unsafe` bị từ chối (exit 1).
  Muốn tắt **thông điệp** B1 (không tắt state B2, không tắt C1/C2, không cấp
  A) thì viết `unverified { ... }` — keyword mới, chỉ dạng block;
  `unverified fn` báo lỗi sạch trỏ 0.7.1 / `I7`
  (`parsing/parser.vyn:3481`, `:5434`).
- **Migrate**: block chỉ dựa vào B1 → `unverified { }`; block cần cả A lẫn
  tắt B1 → lồng `unverified { unsafe { ... } }` (một keyword một việc).
  Code dựa vào B2 bị bỏ qua thì không có keyword thay thế — sửa code.
  `--audit-unsafe` không còn ghi B1/B2 cho `unsafe`; nhãn B1 chỉ phát bên
  trong `unverified`.
- **Pin**: 12 fixture mới `mir/lifetime/o3_*.vyn` +
  `parser/err/o3_unverified_fn.vyn`; corpus âm `n7`/`n10` nay bị từ chối
  (`R-false-accept` 6/12 = 50.0 %).

#### Giá trị `expected<T, E>` không còn được bỏ qua ngầm; thêm `discard e;` (Olympia/O4)

- **Cũ**: một câu lệnh biểu thức kiểu `expected<T, E>` (ví dụ `result;`) bị
  bỏ ngầm, không báo lỗi.
- **Mới**: lint phía HIR báo
  `error: unused expected value; use 'discard' to ignore it` (exit 1) khi một
  expression statement kiểu `expected<T, E>` không được dùng.
  `discard e;` là keyword mới (không phải attribute): đánh giá `e` rồi bỏ giá
  trị có chủ ý, đồng thời được miễn lint must-use. `discard` ghi một dòng vào
  provenance side-table (whitelist ident→ident của `spec/ownership.md` §7.6);
  cờ `--audit-provenance` in dòng
  `provenance: <file>:<line>:<col> | discard | <fn> | <name> <- <source>` ra
  stderr. Cờ chỉ điều khiển hiển thị, không đổi ngữ nghĩa/borrow/diagnostics.
- **Migrate**: thay `result;` thành `discard result;` (hoặc dùng giá trị).
  `discard` cần biểu thức và `;` (`expected expression after 'discard'`,
  `expected ';' after 'discard'`).
- **Pin**: `codegen/o4_expected_discard.vyn`, `codegen/o4_expected_api.vyn`,
  `hir/type/o4_expected_drop_rejected.vyn`, `parser/err/o4_discard_syntax.vyn`;
  cổng `selfhost/o4_provenance.ps1`.

#### Accessor `std/` trả `T&`/`const T&`, overload method theo `const`; NLL-lite + reborrow (Olympia/O5)

- **Cũ**: `unique_ptr::get()`/`operator*`, `vector::operator[]`,
  `slice::operator[]`, `hash_map::get()`/`operator[]` trả `T*`/`V*` (hoặc
  `optional<V>` trong tài liệu cũ), người gọi phải vào `unsafe` để deref.
- **Mới**:
  - `unique_ptr<T>`: `T& get()` + `const T& get() const`,
    `T& operator*()` + `const T& operator*() const`, `bool has_value() const`.
    Giữ `T* release()`, `void reset(T*)` và constructor `unique_ptr(T*)` làm
    ranh giới ownership thô.
  - `vector<T>`: `T& operator[](uint64)` + `const T& operator[](uint64) const`.
  - `slice<T>`: `T& operator[](uint64)` + `const T& operator[](uint64) const`.
  - `hash_map<K, V>`: `V& get(K)` + `const V& get(K) const`,
    `V& operator[](K)` + `const V& operator[](K) const`; `hashKey`/`find_slot`/
    `contains` const; lookup nội bộ qua `long find_slot(K) const` (chỉ số slot,
    không trả raw pointer).
  - Method overload theo trailing `const` (O5-D3): `this` mang cờ const
    (`const S&`), receiver const chỉ gọi được method const, receiver mutable
    ưu tiên bản non-const. Ghi field qua `this` trong method const bị từ chối
    (`cannot assign to const variable`). Method trả `const T&` có thể
    `return this.get();` (lifetime lấy từ receiver). Mangle `const T& this`
    thành `ABV` (`AAV` cho mutable).
- **Ngữ nghĩa borrow**: NLL-lite release biến `T&`/`const T&` đã khai báo ngay
  sau lần dùng cuối trong cùng statement-list; reborrow ngầm qua tham số `T&`
  và call trả `T&`/`const T&` (method accessor). Ref không dùng lại vẫn giữ
  reject tới hết scope. Chi tiết: `spec/ownership.md` §3.3.1–3.3.2,
  `docs/Ownership/Borrowing_and_Lifetimes.md` §4–5.
- **Migrate**: code cũ dùng `p.get()` như con trỏ (deref tay) sửa thành dùng
  trực tiếp giá trị/`T&`; đổi `hasValue` → `has_value()`; accessor read-only
  cũ `cget`/`cref`/`at` dùng overload cùng tên `get`/`operator*`/`operator[]`
  trên receiver const. Tên có thể trùng field (`raw_`/`data_`) vẫn giữ.
- **Pin**: `codegen/248_std_unique_ptr.vyn`, `codegen/249_std_vector.vyn`,
  `mir/lifetime/o5_nll_release.vyn`, `o5_reborrow_ref.vyn`,
  `o5_const_shared.vyn`, `o5d3_const_overload.vyn`; cổng
  `selfhost/o5_borrow.ps1`.

### Added

- Accessor `std/` trả `T&`/`const T&` với overload cùng tên (`get`,
  `operator*`, `operator[]`, `has_value`, `find_slot` nội bộ) + overload method
  theo trailing `const` + NLL-lite + reborrow ngầm (Olympia/O5, xem mục Breaking
  ở trên).
- `discard e;` + lint must-use cho `expected<T, E>` + provenance dump
  `--audit-provenance` (Olympia/O4, xem mục Breaking ở trên).
- API tối thiểu cho `expected<T, E>` (Olympia/O4): method `has()`,
  `value_or(T d)` và hàm template tự do
  `export template <typename T, typename E, typename F> expected<T, E> map(expected<T, E> r, F f)`
  trong `std/expected.vyn` (`map` gọi với đối số template tường minh; body
  template function được compiler splice từ source khi import qua `.vym`).
- `unverified { }` block (Olympia/O3): suppress **thông điệp** B1 (4 diagnostic
  borrow/lifetime), giữ state B2 và move guard C1, không cấp quyền A và không
  tắt bounds check C2. `--audit-unsafe` ghi site B1 bên trong `unverified`.
  Pin: `mir/lifetime/o3_unverified_{borrow,return,ref_temp,nest,accounting}.vyn`,
  `o3_{borrow,return,ref_binding,move_c1,move_hir,no_a}_rejected.vyn`.
- `static_cast` giữa con trỏ của hai lớp có quan hệ base/derived, **cả hai**
  chiều (`static_cast<D*>(pb)` và `static_cast<PB*>(pd)`), kể cả base khai
  báo bằng template-id (`TB<int32>` / `TD<int32>`); con trỏ không liên quan
  vẫn `static_cast: cannot convert from 'X' to 'Y'`
  (`hir/hir_builder.vyn:7697`, `:7744-7750`).
  Pin: `codegen/272_static_cast_base.vyn`.
  **Chưa đúng khi base không ở offset 0**: phép ép chỉ kiểm quan hệ tên rồi
  trả nguyên con trỏ (`codegen/emitter.vyn:3110-3112`), nên đa kế thừa và
  lớp dẫn xuất có vptr cho ra con trỏ trỏ nhầm subobject; `Base** → Derived**`
  cũng lọt qua vì `ptr_depth` không được so, và `static_cast<D*>(42)` cũng lọt
  (nhánh `int` → con trỏ, `hir/hir_builder.vyn:7754-7755`; C++ từ chối).
  Ghi ở `PLAN.md` → *Bổ sung sau I1d*.

### Giữ nguyên có chủ ý (không phải breaking)

- `sizeof` của mảng cục bộ `T name[N]` trả cỡ **một phần tử**, không phải
  `N * element`; `max_align_t` là 16/16 (LLVM x64; MSVC định nghĩa 8/8).
  Pin: `hir/type/sizeof_array.vyn`, `hir/type/sizeof_max_align.vyn` (`I1d-8`).
- Access-control đầy đủ (`protected` cross-class, `friend`) không có trong
  0.7.0, và ABI nguồn (`_ZTV<struct>`, không RTTI) là vi phạm có chủ ý của
  cả hai ABI — `spec/deferred.md` §2.3, `spec/vyn07.md` §3.
- Hàm của một **specialization** (`slice<int32_t>::slice`) không mangle được:
  `emit_mangle_type` (`codegen/emitter.vyn:2019-2085`) rơi vào `fail`
  `type mangling is out of scope for H6.2b` (`:2084`); cờ constructor còn so
  **literal** nên không nhận ra method của spec (`is_ctor_name`, `:2166-2193`),
  và khi interface đi qua `.vym` thì ra hàm không tên. Là câu hỏi ABI nên gộp
  vào **I11**, không vá lẻ — `PLAN.md` §I1d-11, `spec/deferred.md` §2.3.

### Giới hạn còn lại (đã ghi, không sửa trong 0.7.0)

- Compiler (`selfhost/`) chưa chuyển accessor `T*` sang `T&`/`const T&` trong
  O5; các getter trả base của pool (`lexer.tokens()`, `parser.*_at`,
  `hir_builder.alloc_types`) phục vụ indexing nội bộ. `std/` (nơi viết mẫu)
  đã đạt L11: chỉ còn 4 hàm trả `T*` (`unique_ptr.release`, `string.cstr`,
  `arena_alloc`, `arena_alloc_array`).
- Method của template specialization vẫn chưa mangle được (`slice<int32>`),
  nên `std/vector`/`std/slice`/`std/hash_map` chỉ pin qua MIR → LLVM → C → o
  (không link/run template specialization); xem mục trên.
- Access specifier của **base** bị parser bỏ qua
  (`parsing/parser.vyn:4624-4645`), và chưa fixture golden nào vắt qua **ranh
  giới module thật** (`.vym`) cho cả field (`#p`/`#r`) lẫn method. Hai file
  `e_72`/`e_73` (chỉ hai file của corpus có `import slice;`) tới được chỗ
  import nhưng vướng bug codegen không liên quan: tên generic mangle thành
  `slice_int32_t_` sinh hàm không tên, LLVM từ chối module (`invalid
  redefinition of function '?@slice_int32_t_@@YHAAV@Z'`), và interface hỏng đó
  cũng xoá sạch method của `slice<int32_t>` (`len()` hỏng y hệt) — nên chúng
  chưa vào `corpus.txt`. Ghi lại, không sửa trong 0.7.0 (`PLAN.md` cuối mục
  `I1d-9` và bước `I1d-10`).
- `static_cast` giữa hai con trỏ không đòi `unsafe` (`hir/hir_builder.vyn:7744-7762`),
  còn `new` (`:7774-7810`), `delete` (`:7814-7828`) và `->` (`:5835-5841`) chưa có
  gate nào — nên `safe` vẫn dựng và lái được con trỏ. Quyết định giữ `static_cast`
  như C++ (`PLAN.md` mục 1) vì thế đứng trên ngữ nghĩa, không trên lập luận `safe`.

## 0.7.1 — 2026-12-27 (tag `0.7.1`)

Phát hành sau 0.7.0 (tag `0.7.0` = `3cb3c78` giữ nguyên). `vyn --version` →
`0.7.1`. Gồm `I3b`, `A1`, `A2`, `A3`, `A4`, `A4b`, `I4`, `I5`, `L1` và `I6`.

### Breaking

#### MIR move guard `C1` chạy cả trong `unsafe` (issue 0002, `I3b`)

- **Cũ (0.7.0)**: hai guard move-state ở MIR (`selfhost/mir/mir_builder.vyn:2822`,
  `:3144`) bị tắt khi `unsafe_depth_ > 0` (`unsafe` không track, không báo), nên
  ```vyn
  void f() {
      int32 i = 0;
      for (i = 0; i < 3; i = i + 1) { unsafe { move(i); } }
  }
  ```
  biên dịch được trong `unsafe` (dù HIR vẫn từ chối use-after-move trong block).
- **Mới (0.7.1)**: `C1` chạy cả trong `unsafe` (như `unverified` từ O3): chương trình
  trên bị từ chối ở `3:28: use of moved-out variable 'i'`; `--audit-unsafe` không
  còn ghi nhận site `C1` nào trong `unsafe` (vì đó là diagnostic thật). `unsafe` giờ
  đúng là **A + C2** — quyền thao tác thô + nợ bounds check tĩnh có tên.
- **Migrate**: không cần đổi cú pháp. Nếu code dựa vào việc move trong `unsafe` lọt qua
  guard: sửa thứ tự move/đọc hoặc gán lại biến trước khi đọc (gán lại vẫn
  re-initialize như cũ, `hir/move/47_unsafe_assign_reinitializes.vyn`).
- **Fixture / golden**: mở rộng `selfhost/corpus/mir/lifetime/o3_move_c1_rejected.vyn`
  (thêm `g()` dùng `unsafe { move(j); }` trong `for`); golden win64 và linux cập nhật
  cùng record, số fixture/check không đổi.
- **Không đổi**: HIR check, `unverified`, C2 (`emitter.vyn:1276`); `check_store` vẫn
  giữ bypass `unsafe` (`mir_builder.vyn:2477`; I4 giữ guard có chủ đích cho interpreter —
  xem `spec/ownership.md` §7.1 và `I_NOTES.md` mục I4).

#### Layout/`sizeof` không còn phụ thuộc thứ tự `import` (S-F1, `A1`)

- **Cũ (0.7.0)**: `build_structs` (`selfhost/hir/hir_builder.vyn`) duyệt pool struct
  theo thứ tự xuất hiện trong nguồn, trong khi struct của module `import` được nối
  thêm sau nguồn. Struct khai báo field kiểu struct import (vd `Arena`, `string`,
  `vector<T>`) được tính layout trước khi kiểu field có layout, nên field `Arena`
  bị tính **0 B** và `sizeof` phụ thuộc thứ tự `import`: đo trên 0.7.0
  (`std8_layout.py --expect bug`) `sf1:*` = 24/32/24/32/8/16 thay vì
  32/32/32/32/16/16; `InterpreterControl` (có `Arena stream_arena`) tính 64 B
  thay vì 72 B.
- **Mới (0.7.1)**: layout được tính theo phụ thuộc (`ensure_layout` /
  `ensure_layout_deps`, trạng thái `slay_` 0/1/2 để tránh lặp và chặn cycle), áp
  dụng cho cả `build_structs` lẫn `layout_spec`; kiểu field/base của struct import
  luôn được layout trước struct chứa nó. `sizeof(Arena)` = 8,
  `sizeof(struct { Arena a; int64 x; })` = 16, `sizeof(InterpreterControl)` = 72
  (trước 64: `alloc_raw` trong `interpreter.obj` nhận 64 → 72).
  `std8_layout.py --expect fixed`: **123/123** trên cả Win64/Linux (kiểu `bug` pin
  hành vi 0.7.0 nên đỏ đúng 6 dòng `sf1:*` trên compiler đã sửa).
- **Migrate**: cú pháp không đổi. Object/biên dịch lại: object của struct chứa field
  từ module `import` (hoặc bất kỳ struct nào được layout trước kiểu field) do 0.7.0
  sinh ra có kích thước/offset sai; biên dịch lại toàn bộ object và không trộn
  object cũ với 0.7.1.
- **Fixture / golden**: thêm `selfhost/corpus/codegen/279_a1_import_order_layout.vyn`
  pin `sizeof(Arena) = 8` và `sizeof(Holder) = 16` (0.7.0 trả về 2); golden win64
  (1 196 fixture) và linux (1 212 fixture) cập nhật với `provenance=expected:A1`;
  `update_golden.ps1`/`.sh` chấp nhận reason `A<n>`.
- **Seed**: refresh `selfhost/bootstrap/vyn-stage0.exe` (`92122FE9…`) và
  `selfhost/bootstrap/linux/vyn-stage0` (`75b3982a…`) để bản sửa layout có ngay ở
  thế hệ seed đầu (seed cũ sinh `interpreter.obj` 64 B); `stage1 == stage2 ==
  self-link`.
- **Không đổi**: quy tắc layout khác; `std` API.

#### ABI Linux: truyền/trả struct by-value theo SysV x86-64 (`L-F1` + `L-F2`, `A2`)

- **Cũ (0.7.0)**: IR Linux phát trần `%struct.*` cho tham số và giá trị trả về
  struct by-value, không có `byval`/`sret`/`coerce` và không phân loại SysV:
  `abi_fixtures_linux.py` **0/30** (symbol Itanium vẫn 30/30), và `U24` (24 B)
  hỏng thật khi link + gọi từ C++ (`abi_crosslink_linux.py` 28/30). Trên Win64
  (MSVC) IR không đổi.
- **Mới (0.7.1)**: `selfhost/codegen/emitter.vyn` phân loại struct by-value
  Linux theo SysV x86-64 (`platform_ == 1`):
  - struct rỗng `E`: không tham số, trả `void` (`struct_size(E)=1`);
  - > 16 B hoặc field unaligned/cắt qua ranh giới chunk → `MEMORY`: tham số
    `ptr byval(%struct.X) align N`, trả về qua `void` + `ptr sret(%struct.X)
    align N %arg0`;
  - còn lại: tối đa 2 chunk INTEGER/SSE (INTEGER thắng), INTEGER rộng
    `i{bytes*8}` (dùng `struct_size` nếu chunk 0 và size ≤ 8, nếu không theo
    byte cuối thực tế), SSE `double`/`<2 x float>`/`float`; 2 chunk trả
    `{ t0, t1 }`;
  - call-site: thành phần `byval` lấy địa chỉ bản sao, `sret` cấp slot + load
    lại giá trị struct, struct rỗng zero-init; thunk ảo và extern/unresolved
    cũng đi qua cùng đường.
- **Migrate**: cú pháp không đổi. Object/executable Linux sinh bởi 0.7.0 dùng
  ABI struct by-value cũ (không `byval`/`sret`); biên dịch lại toàn bộ object
  Linux bằng 0.7.1 và không trộn object cũ với object mới. Win64 không đổi.
- **Fixture / golden**: golden linux re-bless với `provenance=expected:A2`; golden
  win64 giữ nguyên (IR Win64 không đổi).
- **Seed**: `selfhost/bootstrap/linux/vyn-stage0` refresh
  (`abbb3971…`, 1 735 112 B) để ABI mới có ở thế hệ seed; `stage1 == stage2`;
  seed Win64 giữ nguyên (`92122FE9…`).
- **Không đổi**: mangle Itanium, Win64 MSVC ABI, HIR/parser, `std` API.

#### ABI Linux: D2 của lớp dẫn xuất gọi destructor base (`L-F4`, `A3`)

- **Cũ (0.7.0)**: thân destructor hoàn tất (D2) của lớp dẫn xuất trên Linux
  (`_ZN2DBD2Ev`) không gọi destructor của base (`_ZN2DAD2Ev`): huỷ object
  có base chỉ chạy thân dtor dẫn xuất → `abi_l2_linux.py` 20/21
  (`dtor_base` SAI got=0 want=1). D0 và slot D2/D1 vẫn đúng.
- **Mới (0.7.1)**: `selfhost/codegen/emitter.vyn` (chỉ Linux,
  `platform_ == 1`) nhận diện thân destructor trong `lower_function` (phần
  cuối tên bắt đầu `~` + tham số receiver là struct) và chèn lời gọi D2 của
  các base trực tiếp trước mọi `ret void` của thân (return tường minh nhánh
  `inst.kind == 3`, fallthrough `lower_block`, thân rỗng); base duyệt ngược
  thứ tự khai báo, con trỏ `this` chỉnh qua subobject offset, symbol D2
  (`it_dtor_kind_ = 0`). Không làm D3/base ảo, không đổi thứ tự dtor field,
  không store vptr trong D2. Win64 không đổi.
- **Migrate**: cú pháp không đổi. Object/executable Linux sinh bởi 0.7.0 có
  destructor lớp dẫn xuất không huỷ base; biên dịch lại toàn bộ object Linux
  bằng 0.7.1. Win64 không đổi.
- **Fixture / golden**: golden linux re-bless 6 fixture `235`–`240`
  (`inherit_*`: `--llvm`, `-c`, và `link/stdout` của 235) với
  `provenance=expected:A3`; golden win64 giữ nguyên (IR Win64 không đổi).
- **Seed**: giữ nguyên (seed Linux A2 `abbb3971…` vẫn sinh
  `stage1 == stage2` SHA `76248913…`, 1 739 320 B; seed Win64
  `92122FE9…`; `build.ps1` cho stage1 `8A13F468…`, 27 497 984 B).
- **Không đổi**: HIR/parser, mangle Itanium, Win64 MSVC ABI, `std` API.

#### Đọc `.vym`: tiêu thụ marker `#p`/`#r` hậu tố method (`S-F2`, `A4`)

> Ghi chú A4b: tên công khai lúc A4 đo là `slice<T>`; A4b đổi thành `span<T>`
> (xem mục dưới). Số đo dưới đây giữ tên lúc đo.

- **Cũ (0.7.0)**: `selfhost/parsing/module_io.vyn` đọc bản ghi method trong `.vym`
  nhưng không tiêu thụ nhãn `private:`/`protected:` (`#p`/`#r`) mà `VymBuf::method`
  ghi sau 2 dấu cách: byte dôi ra bị đọc thành token kế tiếp → lệch record các method
  sau (tên/tham số method sai). Hệ quả với `slice<T>`: Win64 `--llvm` báo lỗi H6.2b
  `type mangling is out of scope for H6.2b` (exit 1, IR một phần không `define`);
  Linux exit 0 nhưng phát `declare` trùng (`_ZN5sliceIiE10Ev` ×2,
  `_ZN5sliceIiE10E2[]` ×2) → clang `invalid redefinition of function`.
- **Mới (0.7.1)**: `module_io.vyn` thêm `ModLine::take_method_access()` tiêu thụ
  marker `#p`/`#r` hậu tố record (nếu có, sau dấu tách dôi ra); `read_method` gọi
  sau khi đọc `op`/`op_symbol` để đặt `is_private`/`is_protected`; bỏ đường
  `strip_method_access` cũ. Writer `.vym` không đổi (định dạng giữ nguyên).
  `slice<int32>`: Win64 `--llvm` exit 0, đủ 10 `define` method
  (`?0slice_int32_t_@…`, `?len@…`, `?operator[]@…`, `?subslice@…`) +
  `takes`/`makes`/`slen`/`sub`; Linux exit 0, 10 `define` Itanium
  (`_ZN5sliceIiEC2Ev`, `...E3lenEv`, `...EixEm`, `_ZNK5sliceIiEixEm`,
  `...E8subsliceEmm`), **0** `declare` trùng; clang `-c` cả hai nền exit 0;
  asm `-O2` Linux `takes` đọc len `%rsi`, `makes` trả `%rax`/`%rdx`, `slen`
  trả `%rsi` → dùng `slice<int32>` trực tiếp từ asm, không cần mirror `slicep`.
- **Migrate**: cú pháp/API không đổi. Object sinh bởi 0.7.0 từ module có method
  `private:`/`protected:` nên biên dịch lại bằng 0.7.1 vì tên/tham số method đọc
  từ `.vym` trước đây bị lệch; file `.vym` cũ vẫn đọc được bằng reader mới.
- **Fixture / golden**: golden win64 giữ nguyên (1 196 fixture / 14 157 check);
  golden linux giữ nguyên (1 212 fixture / 14 341 check) — `e_72`/`e_73` vẫn báo
  `module 'slice' not found`. Iris `std8_layout.py` chưa có mode `fixed` cho
  `sf2:*` (3 dòng `sf2:*` đã chuyển đúng hành vi; bàn giao phía Iris).
- **Seed**: giữ nguyên (Win64 `92122FE9…`, Linux `abbb3971…`); `build.ps1` stage1
  `558F7C67…` (27 497 984 B), `build.sh` stage1 `C6612A73…` (1 739 312 B),
  stage1 == stage2, `rt.obj`/`rt.o` không đổi; `check_repro.ps1` REPRO PASS.
- **Không đổi**: mangle primitive (L-F3 giữ `l`/`m`), tên mangled đã chốt, HIR/parser,
  cú pháp, `std` API, định dạng `.vym`.

#### Đổi `slice<T>` → `span<T>` (`A4b`)

- **Cũ (0.7.0 / 0.7.1 trước A4b)**: file `std/slice.vyn`, module `slice`, template
  `struct slice` / `slice<T>`, panic `"slice index out of range"`,
  `"slice subslice range out of range"`; người dùng viết `import slice;` và
  `slice<int32>`. Tên `slice` dễ nhầm với `std::slice` (`<valarray>`), trong khi
  `{ptr, len}` tương đương `std::span<T>` (C++20).
- **Mới (0.7.1)**: `std/slice.vyn` → `std/span.vyn`, module `span`, `struct span` /
  `span<T>`; ctor `span()`, `span(T*, uint64)`, copy `span(span<T>)`; panic
  `"span index out of range"`, `"span subslice range out of range"`; method giữ
  tên `subslice` (`span<T> subslice(uint64 start, uint64 end)`). **Không** có alias
  `slice` — chỉ một tên `span` cho kiểu `{ptr, len}`.
- **Migrate**: `import slice;` → `import span;`; `slice<T>` / `slice<int32>` →
  `span<T>` / `span<int32>`; nếu gọi constructor hoặc method gõ tay thì `slice(...)`
  → `span(...)`; `subslice(...)` giữ nguyên. Interface `.vym`/`.obj` của module sinh
  lại bằng `import span;` (bản `slice.vym` cũ không còn được dùng bởi include path
  mới). Fixture `e_72_private_method_imported.vyn`,
  `e_73_private_method_imported_member.vyn` đổi theo; docs
  `docs/Standard_Modules/Slice.md` → `Span.md`, `Vector.md`, ví dụ
  `examples/test_d3_slice.vyn` → `test_d3_span.vyn`.
- **Đo**: `std/span.vyn` compile sạch cả Win64/Linux (`.vym` 545 B); probe
  `span<int32>` Win64 `--llvm` exit 0, 10 `define` method MSVC (`?0span_int32_t_@…`,
  `?len@…`, `?n_secret@…`, `?n_guarded@…`, `?len_revealed@…`, `?operator[]@…` ×2,
  `?subslice@…`), 0 `declare` span, clang `-c` exit 0; Linux exit 0, 10 `define`
  Itanium (`_ZN4spanIiEC2Ev`, `...E3lenEv`, `...EixEm`, `_ZNK4spanIiEixEm`,
  `...E8subsliceEmm`), 0 `declare` span, clang `-c` exit 0; asm `-O2` `takes` đọc
  len `%rsi`, `makes` trả `%rax`/`%rdx`, `slen` trả `%rsi`.
- **Fixture / golden**: golden win64 giữ nguyên (1 196 fixture / 14 157 check / 0
  lỗi); golden linux re-bless 16 record của `e_72`/`e_73` (`manifest.txt`
  `provenance=…|expected:A4b`, `updated_reason=A4b`), chạy lại **1 212 fixture /
  14 341 check / 0 lỗi**; hai fixture giờ báo `module 'span' not found`.
  `selfhost/update_golden.sh`/`.ps1` nhận reason `A<n>[a-z]` (`A4b`).
- **Seed**: giữ nguyên (Win64 `92122FE9…`, Linux `abbb3971…`); `rt.obj`/`rt.o` không
  đổi; compiler source không đổi. `check_repro.ps1` REPRO PASS — 91 artifact, stage1
  Win64 `C817AB32…` (27 497 984 B); `build.sh --self-link` PASS stage1 Linux
  `AB9CE28F…` (1 739 312 B). Hai SHA này khác A4 (`558F7C67…`/`C6612A73…`) vì A4
  build gắn `-GitHash e2b4fe7`, nay gắn HEAD `b6d238a`.
- **Iris**: `theory/std8_layout.py` chưa cập nhật (còn `MODULES` `slice`, probe
  `slice<int32>`, chưa có mode `fixed` cho `sf2:*`) → chạy trên repo sau A4b exit 2
  ở bước build 10 module; bàn giao phía Iris đổi `span`/`fixed`.
- **Không đổi**: cú pháp/HIR/parser, mangle primitive (L-F3 giữ `l`/`m`), định dạng
  `.vym`, API method (`len`, `operator[]`, `operator[] const`, `subslice`).

### Không breaking

#### Tài liệu std ↔ module khớp (`I5`)

- **Bản đồ 14 module ↔ tài liệu**: thêm [`std/README.md`](std/README.md) — 12 module có
  trang (9 trang cũ + 2 trang mới [`docs/Standard_Modules/Alloc.md`](docs/Standard_Modules/Alloc.md)
  cho `alloc` và [`docs/Standard_Modules/Arena.md`](docs/Standard_Modules/Arena.md) cho
  `arena`), hai module `rt`/`start` là **nội bộ runtime** ghi chú tại `std/README.md`
  (không thành API công khai). Không viết module mới, không đổi API std.
- **Hai trang ownership link hai chiều**: `Unsafe_and_Casts.md` §1 trỏ sang
  `Unsafe_vs_Unverified.md`; `Unsafe_vs_Unverified.md` §10 trỏ ngược lại và trỏ `std/README.md`.
- **Không hứa provenance trong 0.7.1**: `Unsafe_vs_Unverified.md` §4 đánh dấu **sau 0.7.1
  (0.7.2 / `I8`)**; `Expected.md` ghi rõ provenance note cho `unverified { }` là 0.7.2;
  §9 tách hàng 0.7.0 / 0.7.1 (shipped, kèm gate win64 1 198/14 182/0, linux 1 214/14 366/0,
  audit `sites=448`) / 0.7.2 / later / 0.8; §10 ghi `check_store` I4 giữ guard cho
  interpreter. `spec/ownership.md` đổi `std/slice` → `std/span` (ghi chú tên cũ trước A4b).
- **Seed/compiler/`rt.*`**: giữ nguyên.

#### Pin ba lỗ hổng bằng fixture + tài liệu (`I4`)

- **Không đổi hành vi biên dịch**: chương trình compile được trước I4 vẫn compile như cũ;
  chỉ thêm 2 fixture golden và một dòng/spec cho mỗi mục (§7.1, §7.5.1, §7.5.2).
- **Nested mutable khác binding vẫn bị từ chối** (§7.5.1, sửa ở `I9`): O2 đã đổi
  `has_mutable` boolean thành counter `mutable_depth`, nhưng B1 vẫn so `> 0` tại mỗi
  binding; chỉ reborrow của O5 (`int32& s = a` từ `T&` đang sống) đẩy depth lên 2 và được
  nhận là **một** exclusive borrow dùng chung. Fixture
  `mir/lifetime/i4_nested_mutable_pin.vyn` pin cả hai: nested `int32& b = x` báo
  `cannot create a second mutable reference to 'x'`, reborrow được nhận và outer borrow còn
  sống sau block.
- **`check_store` giữ guard `unsafe` có chủ đích** (§7.1): hình dạng chạm tới nó là store
  `&<local>` của interpreter (`mir/interpreter.vyn:348-350`, `lenptr.p = &dec_len;` trong
  `unsafe`); bỏ guard sẽ từ chối chính runtime, còn `check_store` là *dead by construction*
  với chương trình tới được MIR. Không làm nó tới được; `I9` xét lại.
- **C2 nợ có tên** (§7.5.2, sửa ở `I10`): `unsafe` vẫn tắt bounds check của array tĩnh.
  Fixture `codegen/i4_c2_bounds_pin.vyn` pin: `safe_read` (safe) có `icmp` +
  `__vyn_panic`, `unsafe_write` (trong `unsafe`) không có; tài liệu người dùng vẫn phải nói
  rõ không được dựa vào hành vi này.
- **Fixture / golden**: thêm 2 fixture vào danh sách win64/linux (đủ 10 mode);
  `manifest.txt` `provenance=expected:I4`, `updated_reason=I4`; không record cũ nào đổi.
  Golden win64 **1 198 fixture / 14 182 check / 0 lỗi**, golden linux **1 214 fixture /
  14 366 check / 0 lỗi**; `audit_unsafe.ps1` corpus `sites=448 files=1 214 failed=435
  diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=5` (C2 +1 do fixture mới),
  `-MirAfterHir -AllowEmpty` `sites=35 files=1 214 failed=435 ... C1=35`; coverage
  **57.82 %** giữ nguyên (`logical=49150`, `unsafe_lines=20732`, `unverified_lines=1063`).
- **Seed**: giữ nguyên (Win64 `92122FE9…`, Linux `abbb3971…`); `rt.obj`/`rt.o` và
  compiler source không đổi.

#### Chạy 56 fixture Loki trên 0.7.1 (`L1`)

- **Kết quả gửi Loki**: [`selfhost/L1_LOKI_RESULTS.md`](selfhost/L1_LOKI_RESULTS.md) —
  56/56 fixture chạy xong, **0 crash**; **6 accepted** (3 `ok` + 3 `reject`), **50 rejected**.
  Freeze `FREEZE.sha256` xác minh **58/58 OK**; gói Loki không bị sửa.
- **Accepted**: `D-M1-2_ok`, `D-M3-5_ok`, `D-M5-3_ok` (đúng `ok`); `D-M2-1_bad`
  (`L0101`), `D-M3-5_bad` (`L0140`) là **false-accept checker** — 0.7.1 không từ chối;
  `D-M5-3_bad` (`L0190`, runtime) accepted và compile được nhưng chưa quan sát được trap vì
  fixture không có `main` và 0.7.1 chưa có trap `L0190`. Cả 6 accepted đều `--mir`/
  `--llvm`/`-c` exit 0, có object; `--run` trên 4 file accepted báo
  `VynInterpret v0.2: function 'main' not found`.
- **Thời gian chạy**: đo lại 56 fixture bằng driver stage1 Win64: **2 238 ms** tổng
  (trung bình **40.0 ms**/fixture, max **140 ms**; gồm `--mir` và `--llvm`/`-c` cho 6
  accepted, không gồm `--run`); kết quả trùng khít lần chạy đầu.
- **Rejected (50)**: chẩn đoán của 0.7.1 (không có mã `Lxxxx`, `LOKI-TRAP` hay
  `UnsupportedFeature` trong 0.7.1). Nhóm chính: `undeclared identifier 'make'` (19),
  `expected ',' in attribute argument list` (9), `binding a reference to a temporary value` (5),
  `expected field or method declaration in struct body` (4), `undeclared identifier 'use'` (3),
  các nhóm nhỏ khác (10). Phần lớn là khoảng cách giữa đề xuất M1–M5 và phạm vi 0.7.1,
  không phải hồi quy.
- **Không đổi**: không sửa gói fixture Loki, `selfhost/corpus/`, golden, seed/compiler hay
  `rt.*`. Không cần chạy lại build gate.

#### Cổng phát hành 0.7.1 (`I6`)

- **Bump**: `selfhost/app/buildinfo.vyn:19`, `selfhost/build.ps1:52` (và comment `:23`/`:40`),
  `selfhost/build.sh:71` (help `:56`), `selfhost/bootstrap/README.md:133`; driver báo
  `vyn 0.7.1 (46ea1107a9c5)`.
- **G1 — Win64 self-link + golden**: `pwsh -NoProfile -File selfhost/build.ps1 -SelfLink -Golden`
  PASS; stage1 == stage2 == self-link SHA-256 `945516B954C5F4993113E5008096D92D191B9B2E31EF27B009B8E83C2A922A70`,
  27 497 984 B; golden **1 198 fixture / 14 182 check / 0 lỗi**; `BOOTSTRAP PASS`.
- **G1b — Linux (WSL) self-link + golden**: `selfhost/build.sh --temp-root /tmp/i6_g1b --self-link --golden`
  PASS; stage1 == stage2 == self-link SHA-256 `F579A399CBB51031A82D2B5F8778195CA9AE3D9AC7652A0531377389AED29A94`,
  1 739 312 B; golden **1 214 fixture / 14 366 check / 0 lỗi** (4 link fixture segfault expected
  giữ nguyên); `BOOTSTRAP PASS`.
- **G2 — tái lập**: `check_repro.ps1` **REPRO PASS** — 91 artifact (46 object, 42 `.vym`,
  3 executable), stage1 SHA `945516B9…`, 27 497 984 B.
- **G3 — `o0_audit.ps1 -Check`**: **CHECK OK**; coverage **57.82 %** (`logical=49150`,
  `unsafe_lines=20732`, `unverified_lines=1063`; std 45.16 %, selfhost 58.26 %); negative
  corpus `listed=12 accepted=6 rejected=6 rejected-wrong=0`.
- **G4/G4b — ABI**: `o6a_abi.ps1` PASS **87/87** (`mismatches=0`); `o6a_interop.ps1` PASS
  **13/13**; `o6b_m1.ps1` PASS (`constants=40 structs=11 triple=x86_64-unknown-linux-gnu
  elf=ok win64_default=ok`); `o6b_m3.ps1` PASS (`layout_constants=62 structs=29 globals=61
  thunks=3 mangle=17 interop_lines=20`).
- **G5/G5b/G5c — Iris**: `std8_layout.py --expect bug` và `--expect fixed` đều exit 2 ở bước
  build module (Iris còn `MODULES` `slice`; chỉ đọc, bàn giao); `abi_fixtures_linux.py` **30/30**,
  `abi_crosslink_linux.py` **30/30**, `abi_l2_linux.py` **21/21**; `abi_fixtures.py` **0/30**
  (baseline đã biết).
- **G6 — `audit_unsafe.ps1`**: corpus (không `-VymDir`) `sites=448 files=1214 failed=435
  diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=5`; `-MirAfterHir -AllowEmpty`
  `sites=35 files=1214 failed=435 ... C1=35`.
- **G7 — L1**: 56/56 fixture, 0 crash; 6 accepted / 50 rejected giữ nguyên khi đối chiếu lại
  bằng driver 0.7.1 phát hành (SHA `945516B9…`); đo lại **1 554 ms** (trung bình 27.8 ms,
  max 98 ms) — báo cáo L1 giữ số đo lần đầu 2 238 ms / SHA `558F7C67…`.
- **G10**: ngoài phạm vi 0.7.1 (`X1` ở 0.7.11); bảng so sánh ghi `chưa đo`.
- **Seed/compiler/`rt.*`**: giữ nguyên.

## 0.7.2 — 2026-12-28 (tag `0.7.2`)

Codegen tối ưu (`P1`), ABI nguồn + binding C++ trực tiếp (`I11`) và benchmark
so sánh (`X1`). Tag `0.7.1` = `92cbc01` và `0.7.0` = `3cb3c78` giữ nguyên. `P1` không đổi parser/HIR/ABI/layout;
`I11` mở ABI nguồn và binding C++ trực tiếp (có thay đổi hành vi/ABI, ghi dưới).

### LLVM `default<O2>` + C vararg promotion (`P1`)

- **Cũ (0.7.1)**: `ObjEmit.emit_text_for` phát IR trực tiếp sau khi đặt target
  data layout, không chạy pass tối ưu nào; mọi biến cục bộ còn `alloca` +
  `load`/`store`, vòng lặp chưa unroll/LICM, nên `native_host` chậm
  ~1,83× `native_cpp` (số đo 2026-12-27, xem `selfhost/I_NOTES.md`).
  Đối số variadic trong emitter cũng chưa promote theo C default argument
  promotions: `i1`/`i8`/`i16`/`float` đi thẳng vào lời gọi `...`.
- **Mới (0.7.2)**: `LlvmC.run_passes` gọi `LLVMRunPasses` với pipeline
  `default<O2>` sau target data layout và trước
  `LLVMTargetMachineEmitToFile` (lỗi pass trả mã thoát 7); emitter promote
  đối số variadic sau các tham số cố định: `i1` → `i32` (zext), `i8`/
  `i16` → `i32` (zext/sext theo tính unsigned), `float` → `double`
  (fpext). Các build/smoke script và `Linker.collect_self_link` link thêm
  thư viện `passes` (`llvm-config --libs x86 passes`).
- **Migrate**: cú pháp nguồn không đổi. Biên dịch lại toàn bộ object/executable
  bằng 0.7.2; không trộn object 0.7.1 với object 0.7.2. Harness nào tự link
  compiler selfhost phải thêm `passes` vào danh sách thư viện LLVM.
- **Diagnostic**: không thêm/đổi diagnostic nguồn; lỗi pipeline LLVM là lỗi nội
  bộ (mã thoát 7). Hành vi runtime của bốn fixture UB và hai fixture vararg
  dưới đây đổi theo, không có migrate nguồn.

#### Hành vi đổi *cũ → mới* (đã re-bless `provenance=expected:P1`)

- **Vararg `float64` trên Linux** — `165_printf_multi`:
  `3 hi 0.000000` → `3 hi 1.500000`; `226_structured_binding_mixed`:
  `7 0.00 1` → `7 2.50 1`. Win64 giữ nguyên output đã pin
  (`0.000000`/`0.00`). Dump `llvm` của `199_operator_binary` và
  `226_structured_binding_mixed` đổi (có `zext i1 ... to i32`); `compile/c.txt`
  và link Win64 của hai fixture này không đổi.
- **UB con trỏ null trong `struct` (`41/42/43_struct_arrow_*`)** —
  Win64: mã thoát `-1073741819` (`0xC0000005`) → `-2147483645`
  (`0x80000003`, trap); Linux: `139` (SIGSEGV, kèm
  `timeout: the monitored command dumped core`) → `176` (dừng do trap,
  stderr rỗng). Đây là chương trình đọc field qua con trỏ null; hành vi cũ
  là truy cập bộ nhớ không hợp lệ, hành vi mới là trap.
- **UB số học con trỏ null (`172_ptr_arith`)** — Win64: `-1073741819` →
  `0`; Linux: `139` (core dumped) → `0`. Load từ null bị mem2reg/DCE loại
  bỏ; không còn truy cập bộ nhớ không hợp lệ (UB nên không đảm bảo trap).
- **Chẩn đoán linker Linux (`168_ptr_arg`, `171_variadic_zero`)** — chỉ
  offset/độ dài thông báo `ld` đổi do mã đã tối ưu ngắn/khác
  (vd `168`: `(.text+0x1b)` → `(.text+0x16)`, thêm tham chiếu trong
  `main`; `171`: thêm tham chiếu `(.text+0x3f)` trong `main`).
  Win64 của hai fixture này không đổi.

#### Golden / seed / cổng

- **Re-bless Win64**: `compile/objects.tsv` 723 record, `dump/llvm.txt`
  cho `199`/`226`, `link` cho `41`/`42`/`43`/`172`;
  `manifest.txt` provenance `expected:P1` (723 fixture), runtime
  `rt.obj` `39E1BF8D…` (11 411 B). Golden đầy đủ: **1 198 fixture /
  14 182 check / 0 lỗi**.
- **Re-bless Linux**: `compile/objects.tsv` 767 record, `dump/llvm.txt`
  cho `199`/`226`, `link` cho `41`/`42`/`43`/`172`,
  `165`/`226` (stdout), `168`/`171` (diag); `manifest.txt` provenance
  `expected:P1` (767 fixture), runtime `rt.o` `1674ba5b…` (12 368 B).
  Golden đầy đủ: **1 214 fixture / 14 366 check / 0 lỗi**.
- **Seed**: Win64 `selfhost/bootstrap/vyn-stage0.exe` = `B9C4FAAA…`
  (38 891 008 B); Linux `selfhost/bootstrap/linux/vyn-stage0` =
  `08711bb0…` (1 367 128 B); cả hai báo `vyn 0.7.1 (4f62847a2931)`.
  `self-link` Win64 xanh (`B9C4FAAA…`); `check_repro.ps1` **REPRO PASS**
  (91 artifact, stage 1 `B9C4FAAA…`); cổng Linux sạch
  `build.sh --temp-root /tmp/p1_gate_final --self-link --golden` **PASS**.
- **Số đo**: `selfhost/I_NOTES.md` mục `P1 in 0.7.2`; `X1` sẽ đưa vào
  `docs/BENCHMARKS.md` kèm lệnh tái lập.
- **Sai khác với PLAN §6**: dòng "không re-bless golden hành vi" không giữ
  được hoàn toàn vì `default<O2>` đổi hành vi UB (41/42/43/172) và lộ đúng
  bug vararg double Linux (165/226), cộng chẩn đoán linker (168/171); đã ghi
  rõ ở trên và trong `PLAN.md`.

### ABI nguồn + binding C++ trực tiếp (`I11`)

- **Cũ (0.7.1)**:
  - MSVC mangling chỉ là *hình dạng* MSVC: free function thiếu calling
    convention (`?add@@YHHH@Z`), member function không có access/virtual
    (`?bump@CppCounter@@YAHHH@Z`, const là `ABV`), constructor/destructor dùng
    `?0@...@@AEX...`/`?1@...`, con trỏ luôn `PAV`/`AAV`, struct by-value
    mangle `H`, không có backref tên/kiểu hay template scope chuẩn.
  - Free function export qua `.vym` bị module-qualify khi mangle
    (`module::fn` khác `fn` của module định nghĩa).
  - Parser chỉ nhận `extern "C"`; `extern "foo"` báo
    `only 'extern "C"' is supported in the Vyn subset`.
  - Win64 truyền/trả struct by-value bằng kiểu aggregate LLVM (không theo
    đúng ABI MSVC x64 cho struct lớn/non-trivial/đa hình); Linux Itanium
    chưa có alias `C1`/`D1` cho constructor/destructor và chưa khai báo `D0`
    khi import lớp có virtual destructor.
  - `.vym` không mang cờ `virtual`/`override`/`pure`, nên lớp đa hình
    export/import mất hình dạng vtable.
- **Mới (0.7.2)**:
  - **Mangling chuẩn**: MSVC x64 theo clang/MSVC (backref tên/kiểu,
    template-id/scope, calling convention `A`: `?add@@YAHHH@Z`, member
    `QEAA`/`QEBA`/access `Q/A/I` (public/private/protected) và virtual
    `U/E/M`, ctor/dtor `??0Name@@QEAA@...@Z`/`??1Name@@...`, con trỏ
    struct `PEAV` (class)/`PEAU` (struct), hậu tố `?A` khi trả aggregate
    ẩn). Itanium x64 (`_Z...`) giữ chuẩn, thêm alias `C1`/`D1` trỏ vào
    thân `C2`/`D2` (lớp Vyn không có virtual base) để C++ tạo/huỷ object
    Vyn; importer khai báo `D0` cho virtual destructor được import.
  - **Free function không module-qualify**: `module::fn` export qua `.vym`
    mangle như `fn`, khớp symbol của module định nghĩa.
  - **`extern "C++"`** (khối hoặc một khai báo; free function, member,
    constructor/destructor, `struct`/`class`, `enum`, `using`): khai báo
    C++ ngay trong nguồn Vyn; hàm chỉ có `;` phát LLVM `declare` và resolve
    lúc link với object C++. Không cần mirror C++ cho phía Vyn, không thunk
    tay; `extern "C"` giữ nguyên.
  - **ABI aggregate by-value trên Win64 (MSVC x64)**: struct 1/2/4/8 byte
    truyền/trả qua thanh ghi integer (struct chứa `float`/`double` vẫn
    integer); struct lớn hơn trả qua hidden `ptr sret`, tham số là `ptr`
    thẳng (không `byval`); lớp đa hình hoặc có ctor/dtor trả qua hidden
    `ptr sret` kể cả khi ≤ 8 byte. Linux giữ phân loại SysV eightbyte cũ.
  - **`.vym` giữ đa hình**: `ModMethod` thêm `is_virtual`/`is_override`/
    `is_pure_virtual` (record 136 → 160 B nội bộ), writer ghi suffix
    `#v`/`#o`/`#u` trước `#c`/`#n`, reader đọc lại; record cũ không có
    suffix giữ nguyên byte. `pipeline.merge_unit` gán lại cờ vào `AFunction`.
  - **Fixture chính thức** `selfhost/abi/i11_binding_vyn.vyn` +
    `i11_binding_cpp.cpp` + `i11_binding_expected.txt`, script
    `selfhost/i11_binding.ps1` chạy 4 toolchain (Win64 clang++, Win64 MSVC
    `cl.exe`+`link.exe`, Linux clang++, Linux g++): hai chiều C++ ↔ Vyn với
    free function, struct by-value, member/ctor/dtor, vtable và RTTI
    (`typeid`), không thunk tay.
- **Diagnostic**: `extern "X"` (X khác `C`/`C++`) và `extern` thiếu chuỗi
  nay báo `expected 'C' or 'C++' after 'extern'` thay cho
  `only 'extern "C"' is supported in the Vyn subset` (cùng vị trí token sau
  `extern`); `extern "C"` và `extern "C++"` hợp lệ như cũ.
- **Migrate**:
  - Biên dịch lại **toàn bộ** object/executable bằng 0.7.2; không trộn object
    0.7.1 với 0.7.2 (symbol Vyn không-`extern "C"` trên Win64 đổi tên, ví dụ
    `?add@@YHHH@Z` → `?add@@YAHHH@Z`, `?0Logger@@AEXAAVH@Z` →
    `??0Logger@@QEAA@H@Z`).
  - Phía C++ khai báo đúng chữ ký chuẩn (free/member/ctor/dtor/struct); bỏ
    thunk/mirror mangled tay cũ; với Vyn dùng `extern "C"` nếu cần boundary
    C ổn định. Với C++ gọi vào Vyn, dùng symbol chuẩn của 0.7.2
    (`?host_step@@YA_K_K@Z` / `_Z9host_stepm`).
  - Khai báo C++ phía Vyn đặt trong `extern "C++" { ... }` (struct/class C++
    khai báo lại layout đúng; hàm không có thân kết thúc `;`).
  - Rebuild các `.vym` do module export lớp đa hình (record cũ vẫn đọc được
    nhưng thiếu cờ `#v/#o/#u`, nên vtable hình dạng có thể sai).
  - Test/script nào so khớp thông báo `only 'extern "C"' is supported...` cập
    nhật sang thông báo mới.
  - **Chưa làm** (giữ kế hoạch, không phải lỗi): tự parse header kiểu
    `import cpp` (hiện khai báo tay bằng `extern "C++"`, namespace `cpp::`
    vẫn là thiết kế dự kiến), layout `std::`/`S11`, `union`, overload
    `const`, virtual base. `I1d-11` đã được sửa từ O6a (xem
    `spec/deferred.md` §2.3).

#### Hành vi đổi *cũ → mới* (đã re-bless `provenance=expected:I11`)

- **Symbol Win64** — mọi hàm không-`extern "C"` đổi tên sang mangling chuẩn
  MSVC (free/member/ctor/dtor, con trỏ struct, template scope, backref); object
  cũ không link chung. Linux: thêm alias `C1`/`D1` và `declare` `D0`, free
  function module import bỏ tiền tố module.
- **`226_structured_binding_mixed` (Win64)** — trước ở
  `golden/win64/link/nondet.txt` (không có record link vì hai lần chạy không
  khớp); nay hai lần chạy khớp, có record link mới: stdout `7 0.00 1` (10 B,
  exit `7`), stderr rỗng; `link/nondet.txt` rỗng (`nondet=0`). Linux
  fixture này đã pin từ P1 và không đổi.
- **Bảng check Win64** — 1 198 fixture / **14 182 → 14 184** check / 0 lỗi
  (fixture không đổi; +2 check là stdout/stderr link mới của `226`).
  Linux giữ 1 214 fixture / 14 366 check / 0 lỗi.

#### Golden / seed / cổng

- **Re-bless Win64** (`provenance=expected:I11`, 586 fixture):
  `compile/objects.tsv` `+0 ~552 -0`, `dump/llvm.txt` `+0 ~584 -0`,
  `link/stdout.txt` +1 và `link/stderr.txt` +1 (`226`),
  `link/nondet.txt` 1 → 0; records `+2 ~1136 -0`; manifest
  `updated_reason=I11`, `nondet=0`. Golden check **PASS**: **1 198
  fixture / 14 184 check / 0 lỗi**.
- **Re-bless Linux** (`provenance=expected:I11`, 38 fixture):
  `dump/llvm.txt` `+0 ~37 -0`, `compile/objects.tsv` `+0 ~37 -0`
  (records `+0 ~74 -0`); `c`/`o`/`run`/`link` không đổi; manifest
  `updated_reason=I11`. Golden check **PASS**: **1 214 fixture / 14 366
  check / 0 lỗi**.
- **Fixed point / seed**: Win64 stage1 == stage2 == self-link
  `B353B293ED19A0CC7AF546012B3A9B889146CA85F404CA8817F1D0730F2E01BE`
  (38 928 896 B); Linux stage1 == stage2 == self-link
  `43716671cb687cabb14d0a14ff52822633b034b5a7c33c56e2d90c6ccd38d4d3`
  (1 393 032 B); seed Win64/Linux và `.sha256` đã refresh, cả hai báo
  `vyn 0.7.1 (3e6a52ef4a07)`.
- **Cổng**: `selfhost/i11_binding.ps1` **PASS** 4 toolchain (7 dòng
  `binding: PASS` khớp `i11_binding_expected.txt`, `llvm-nm` kiểm hai
  chiều); `o6a_abi` **87/87**, `o6a_interop` **13/13**, `o6b_m3` Linux
  **PASS** (`layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
  interop_lines=20`); probe import module Win64+Linux **PASS**.
- **Số đo**: `selfhost/I_NOTES.md` mục `I11 in 0.7.2`; bảng
  benchmark nằm trong `docs/BENCHMARKS.md` (mục `X1` dưới).
- **Sai khác với PLAN §6**: mục `import cpp` (tự parse header) không làm
  trong 0.7.2; `I11` hiện thực khai báo C++ tường minh bằng `extern "C++"`
  (không cần mirror/thunk tay); `I1d-11` đã sửa sẵn từ O6a; golden Win64
  tăng 2 check do `226` hết nondet (ghi trên).

### Benchmark + bảng so sánh (`X1`)

- **Thêm vào repo**: `bench/` — nguồn 6 nhánh (Vyn `extern "C"`, Vyn C++ ABI
  vtable, C++ thuần vtable baseline nội bộ, Rust FFI `extern "C"`, Rust `cxx`
  1.0.206, Zig `@cImport`) + harness C++ dùng chung + `bench/run_bench.py`
  (build/đo trong thư mục `--work`, mặc định temp; không ghi vào repo).
  `docs/BENCHMARKS.md` ghi môi trường, phương pháp, số đo, glue code, lệnh tái
  lập, checksum.
- **Đo trên cây đã commit** (`be244a5`, `vyn 0.7.1 (be244a5e22aa)`; stage 1
  `BEFFF9E7…`, `rt.obj` `39E1BF8D…`; Win11 10.0.26300, i3-1215U, clang++
  21.1.6 + MSVC linker 14.51.36248.0, rustc/cargo 1.97.1, Zig 0.13.0), 7 vòng
  xen kẽ, `n = 100 000 000`, median (ms):
  - Vyn `extern "C"`: `native_host` **93,503** (0,99× `native_cpp`),
    `host_to_cpp` **50,100**, `cpp_to_host` **49,902**; clean 589,0 ms / incr
    145,3 ms; exe 215 040 B.
  - Vyn C++ ABI vtable: 97,488 / 104,444 / 102,833; clean 622,6 ms / incr 164,3 ms;
    `cpp_to_host` **0,996×**, `host_to_cpp` **0,997×** C++ vtable; exe 215 552 B.
  - Rust FFI: 94,230 / 47,926 / 48,220; clean 648,1 ms / incr 231,0 ms; exe
    144 896 B. Rust `cxx`: 94,814 / 50,393 / 50,655; cargo clean 14 128,4 ms,
    incr 1 329,2 ms; exe 137 216 B.
  - Zig: 117,614 / 48,772 / 48,980; clean 873,2 ms / incr 277,3 ms; exe 144 896 B.
  - C++ thuần vtable (baseline nội bộ, không phải cặp chính): 94,346 / 101,778 /
    101,137.
  - Checksum cả 6 nhánh, cả 7 vòng: `12750000000` (`native_*`) và
    `12326261514825405568` (gọi chéo).
- **Đã làm**: cập nhật bảng §1.2 trong `PLAN.md` bằng số Win64 (Linux ghi
  `chưa đo`); thêm bảng build/link, glue code, trước/sau (P1, mốc sơ bộ 0.7.1)
  trong `docs/BENCHMARKS.md`; `bench/rust_cxx/src/main.rs` bỏ 3 dòng comment
  `// incr` sót từ lần chạy nháp; sửa `run_bench.py` tìm exe trong thư mục arm.
- **Không breaking**: không đổi compiler, parser, HIR/MIR, ABI hay ngôn ngữ;
  ở commit `X1` golden/seed/`rt.*` giữ nguyên (bump/seed 0.7.2 ở mục phát hành
  dưới).
- **Sai khác / giới hạn**: chỉ đo Win64; Linux x64 (Itanium) giữ `chưa đo`.
  Lần chạy đầu của nhánh rustc (`rust_ffi`) và Zig bị cold (5 796,5 / 3 629,8 ms)
  — median không bị ảnh hưởng, có ghi trong doc. `rust_cxx` clean là một
  `cargo build --release --offline` nên không tách bước link; Rust `cxx` không
  nằm trong bảng 3 cặp của §1.2 (chỉ là nhánh phụ trong `docs/BENCHMARKS.md`).

### Phát hành 0.7.2 — bump version, seed mới, cổng đầy đủ (2026-12-28)

- **Bump version**: `selfhost/app/buildinfo.vyn:19`, default `-Version` ở
  `selfhost/build.ps1:52` và `selfhost/build.sh:71` → `0.7.2`;
  `vyn --version` báo `vyn 0.7.2 (54f4f06b2251)` (hash commit cha nơi seed
  được build — seed không thể chứa hash commit thêm nó, cùng quy ước các bản
  trước).
- **Seed refresh (fixed point)**: Win64 stage1 == stage2 == self-link
  `25A2E611FA7125BB3EF56E710CEFE48FB3CEECA9F096F2B4B7EEBCC87FBFC9FA`
  (38 928 896 B); Linux stage1 == stage2 == self-link
  `691501FCBC9CC216FC64E64CD72F3637DD7D04EADA1D8EB1E457467D1265C2F7`
  (1 393 032 B). Đã cập nhật `selfhost/bootstrap/vyn-stage0.exe`,
  `selfhost/bootstrap/linux/vyn-stage0`, hai file `.sha256` và
  `selfhost/bootstrap/README.md`.
- **Cổng 0.7.2** (cây bump trên seed mới):
  - Win64 `build.ps1 -SelfLink -Golden`: bootstrap PASS, self-link SHA
    `25A2E611…`, golden **1 198 fixture / 14 184 check / 0 lỗi**;
    `check_repro.ps1` **REPRO PASS**; `o6a_abi` **87/87**; `o6a_interop`
    **13/13**; `i11_binding` **PASS** 4 toolchain (Win64 clang++, Win64 MSVC,
    Linux clang++, Linux g++); `audit_unsafe` `sites=448 files=1214 failed=435
    A=426 B1=31 B2=0 C1=0 C2=5`; `o0_audit -Check` **CHECK OK** (coverage
    **57,86 %**, logical 49 749, unsafe_lines 20 962, unverified_lines 1 072).
  - Linux `build.sh --self-link --golden`: bootstrap PASS, self-link SHA
    `691501FC…`, golden **1 214 fixture / 14 366 check / 0 lỗi** (cảnh báo
    `runtime differs` chỉ do so sánh hash hoa/thường — false positive);
    `o6b_m1` **PASS** (`constants=40 structs=11 triple=x86_64-unknown-linux-gnu
    elf=ok win64_default=ok`); `o6b_m3` **PASS**
    (`layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
    interop_lines=20`).
- **Rebaseline `o0_audit.ps1 -Check`**: P1 + I11 thêm block `unsafe` trong
  `emitter.vyn`, `hir_builder.vyn`, `mir_builder.vyn`, `parser.vyn`,
  `module_io.vyn` (selfhost 1 959 → 2 014, +55; std giữ 76; tổng 2 035 →
  2 090); coverage tăng 56,57 % → 57,86 %. Ghi chú cũ → mới ngay trong
  `selfhost/o0_audit.ps1`; ngưỡng ±2 % và corpus âm giữ nguyên.
- **Tài liệu**: `README.md` cập nhật cho 0.7.2 (14 184 check, `extern "C++"`,
  hand-off 0.7.2, bảng ABI + I11, `docs/BENCHMARKS.md`, next 0.7.3);
  `PLAN.md` §0/§7/§8/§9 cập nhật trạng thái phát hành; `selfhost/I_NOTES.md`
  thêm mục release 0.7.2.
- **Không đổi**: tag `0.7.1` = `92cbc01` và tag `0.7.0` = `3cb3c78` giữ
  nguyên; không đổi ngôn ngữ/ABI ngoài P1/I11 đã ghi ở trên.

## 0.7.3 — 2026-12-28 (tag `0.7.3`)

**Linux x64** (`Z1`): đo bộ benchmark X1 trên GitHub Actions CI/CD cho cả Linux
x64 (Itanium ABI) lẫn Win64 (MSVC ABI), điền số vào `docs/BENCHMARKS.md` + bảng
`PLAN.md` §1.2, đóng G10 hai nền, cổng Linux + seed + bump. Không đổi
parser/HIR/ABI/layout/ngôn ngữ; golden và `rt.*` giữ nguyên byte.

### Benchmark trên GitHub Actions CI/CD (`Z1a`–`Z1c`)

- **Driver bench (`Z1a`)**: `bench/run_bench.py` thêm nhánh Linux
  (`--platform auto|win64|linux`): clang++ `-O2 -std=c++17`, exe không đuôi
  `.exe`, Vyn `--target itanium` + `rt.o`, Rust FFI `libhost.a` +
  `-lpthread -ldl -lm`, Rust `cxx` native Linux (`CC/CXX=clang++`), Zig
  `-target x86_64-linux-gnu`, `--runtime` nhận `rt.obj`/`rt.o`; nhánh Win64
  giữ nguyên (thêm `-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH` để clang 21
  dùng được MSVC STL 14.52 trên runner, `CXXFLAGS` tương ứng cho `cxx`).
- **Workflow (`.github/workflows/bench.yml`)**: `workflow_dispatch` +
  `push`/`pull_request` khi đổi `bench/**` hoặc workflow; job `bench-linux`
  (`ubuntu-latest`, Ubuntu 26.04: cài `llvm-21-dev` + `clang-21` bản 21.1.8 vì
  archive LLVM 21.1.6 Linux phát hành lib tĩnh dạng bitcode không link được
  bằng ld.bfd) và `bench-win64` (`windows-latest`, LLVM 21.1.6 archive như
  dogfood); dựng stage 1 + runtime từ seed, chạy
  `python bench/run_bench.py --rounds 7 --n 100000000`, upload JSON artifact
  `bench-linux-x64`/`bench-win64`.
- **Kết quả run `52285308117`** (commit `76c2baf`, driver
  `vyn 0.7.2 (76c2baf0b0e0)` — trước bump 0.7.3): cả hai job thành công,
  checksum khớp `12750000000`/`12326261514825405568` trên cả 6 arm × 7 vòng.
  Số chi tiết (median/min/max, build/link, lệnh tái lập) trong
  `docs/BENCHMARKS.md`; bảng `PLAN.md` §1.2 điền Linux x64 + Win64-CI; bảng
  Win64 local 0.7.2 giữ ở mục "Previous milestones".

### Phát hành 0.7.3 — bump version, seed mới, cổng đầy đủ (2026-12-28)

- **Bump version**: `selfhost/app/buildinfo.vyn:19`, default `-Version` ở
  `selfhost/build.ps1:52` và `selfhost/build.sh:71` → `0.7.3`; `vyn --version`
  báo `vyn 0.7.3 (531a1e208147)` (hash commit cha nơi seed được build — Z1c,
  cùng quy ước các bản trước).
- **Seed refresh (fixed point)**: Win64 stage1 == stage2 == self-link
  `E67CD99E6B263DD93239010AE2726BA3504D91D1DFA62055DC1FDF78FAB450B8`
  (38 928 896 B); Linux stage1 == stage2 == self-link
  `39D1268BFB37D3F78791C39EAAB0778A1B9921C3DE5F809D9F407D00B515D093`
  (1 393 032 B). Đã cập nhật `selfhost/bootstrap/vyn-stage0.exe`,
  `selfhost/bootstrap/linux/vyn-stage0`, hai file `.sha256` và
  `selfhost/bootstrap/README.md`; dựng lại với seed mới cho đúng hai SHA trên.
- **Cổng 0.7.3** (cây bump trên seed mới):
  - Win64 `build.ps1 -SelfLink -Golden`: bootstrap PASS, self-link SHA
    `E67CD99E…`, golden **1 198 fixture / 14 184 check / 0 lỗi`;
    `check_repro.ps1` **REPRO PASS** (91 artifact, stage 1 SHA
    `E67CD99E…`); `o6a_abi` **87/87**; `o6a_interop` **13/13`;
    `i11_binding` **PASS** 4 toolchain (Win64 clang++, Win64 MSVC, Linux
    clang++, Linux g++); `audit_unsafe` `sites=448 files=1214 failed=435
    A=426 B1=31 B2=0 C1=0 C2=5`; `o0_audit.ps1 -Check` **CHECK OK**
    (coverage **57,86 %**, logical 49 749, unsafe_lines 20 962,
    unverified_lines 1 072; blocks 2 090 = selfhost 2 014 + std 76).
  - Linux `build.sh --self-link --golden`: bootstrap PASS, self-link SHA
    `39D1268B…`, golden **1 214 fixture / 14 366 check / 0 lỗi** (cảnh báo
    `runtime differs` chỉ do so sánh hash hoa/thường — false positive); dựng
    lại trên seed mới xác nhận stage1 == stage2 == self-link `39D1268B…`;
    `o6b_m1` **PASS** (`constants=40 structs=11
    triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok`); `o6b_m3`
    **PASS** (`layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
    interop_lines=20`).
- **Tài liệu**: `docs/BENCHMARKS.md` (bảng Linux x64 + Win64-CI + previous
  milestones), `PLAN.md` §1.2/G10/trạng thái, `README.md`,
  `selfhost/I_NOTES.md`.
- **Không đổi**: tag `0.7.2` (deref `721b150`), tag `0.7.1` = `92cbc01`, tag
  `0.7.0` = `3cb3c78` giữ nguyên; không đổi ngôn ngữ/parser/HIR/ABI/layout;
  golden và `rt.*` giữ nguyên byte (`rt.obj` `39E1BF8D…`, `rt.o`
  `1674BA5B…`).

## 0.7.4 - 2026-12-28 (tag `0.7.4`)

**Provenance cho `unverified` và lint opt-in `--warn-unverified-escape`** (`I8`):
giá trị đi qua khối `unverified { }` có provenance note đầy đủ (side-table, summary
callee, dataflow nhiều khối); thêm cờ tùy chọn cảnh báo khi giá trị thoát khối
`unverified`. Bật/tắt cờ chỉ điều khiển hiển thị — không đổi semantics, borrow
checking, exit code, HIR dump hay chẩn đoán khác. Không đổi parser/HIR/ABI/layout/
ngôn ngữ; golden và `rt.*` giữ nguyên byte.

### Provenance note & lint (`I8`)

- **Side-table `pv_*` trong `HirBuilder`** (`selfhost/hir/hir_builder.vyn`): không
  thêm field vào `HExpr`/`HStmt`/`AExpr`/`AStmt`/`BorrowState`/`ActiveRef`
  hay parser pool; `prov_analyze()` chạy cuối `build()` (trước `dump_provenance`),
  chỉ khi unit có block `unverified` (kind 15); block id = index của HStmt pool.
  Event khoá theo `(fn, name, line)`; alias theo ident→ident và lối thoát block;
  summary callee lặp tới fixed point (≤ 8 vòng) để lời gọi kế thừa dòng unverified
  của callee. Liệt kê đủ mọi block trên chuỗi dataflow, oldest-first; block lồng
  nhau ngoài→trong. Cast, field access, element access, pointer và call không có
  summary xoá dấu (không đoán). Mark thu thập luôn; cờ chỉ điều khiển việc in.
- **Side-table chẩn đoán MIR** (`selfhost/mir/mir_builder.vyn`): `dsubj_`/`dfn_`
  ghi subject và tên hàm cho 5 chẩn đoán B1 (`diag_subject`, `diag_fn`).
- **Pipeline/CLI** (`selfhost/app/{pipeline,cli,main}.vyn`): `--audit-provenance`
  in note sau mỗi lỗi (chỉ thêm note; exit code và phần còn lại byte-identical,
  im lặng khi biên dịch sạch). `--warn-unverified-escape` (mặc định off) in
  warning trước bước kiểm tra lỗi trong `hir_stage` và truyền cờ vào
  `HirBuilder`; không đổi exit code. Định dạng:

  ```text
  note: this value passed through an `unverified` block at <file>:<line>
  note: the ownership assumptions made there are the programmer's responsibility
  <file>:<line>:<col>: warning: a value escapes an `unverified` block; the ownership assumptions made there are the programmer's responsibility
  ```

### Fixture & gate

- `selfhost/i8/` (7 fixture ngoài corpus nên không re-bless golden):
  `notes_dataflow.vyn`, `notes_summary.vyn`, `no_note_cast.vyn`,
  `no_note_member.vyn`, `no_note_element.vyn`, `no_note_call.vyn`,
  `lint_ok.vyn`; gate `selfhost/i8_provenance.ps1` tách stdout/stderr qua file
  tạm (strip ANSI): `dataflow_notes=2 summary_notes=1 lint_warnings=2` /
  `I8 PROVENANCE PASS`.
- `o4_provenance.ps1` vẫn `O4 PROVENANCE PASS` (`discard_lines=2`,
  `chain='b <- a <- r'`, `expr=1`, `drop_exit=1`).
- `o0_audit.ps1` rebaseline cho I8: `blocks=2150` (selfhost 2074 + std 76),
  coverage **58,00 %** (logical 50 648, unsafe_lines 21 270, unverified_lines
  1 072); `-Check` **CHECK OK**.
- `audit_unsafe.ps1` (corpus) không đổi: `sites=448 files=1214 failed=435
  diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=5`.

### Phát hành, seed & bump

- **Bump `0.7.4`**: `selfhost/app/buildinfo.vyn:19`, default `-Version` ở
  `selfhost/build.ps1:52` và `selfhost/build.sh:71` (kèm comment/usage).
- **Seed mới** (dựng lại từ cây 0.7.4 trên commit `dbf41cf`): Win64
  `selfhost/bootstrap/vyn-stage0.exe` SHA
  `9110A9CC8788203B3710DE797762C0567EB7206E12E8BDAA3BC5473FF7987E47`
  (38 940 672 B); Linux `selfhost/bootstrap/linux/vyn-stage0` SHA
  `442267DC5811EDD68E6B6E18CA7DB6251BF329E73DC7B21771739A501DF17E1D`
  (1 403 448 B); cập nhật hai file `.sha256` và `selfhost/bootstrap/README.md`.
  Cả hai seed báo `vyn 0.7.4 (dbf41cf5f0a9)`.
- **Cổng 0.7.4** (cây bump trên seed mới):
  - Win64 `build.ps1 -SelfLink -Golden`: bootstrap PASS, stage1 == stage2 ==
    self-link `9110A9CC…`, golden **1 198 fixture / 14 184 check / 0 lỗi**.
  - Linux `build.sh --self-link --golden`: bootstrap PASS, stage1 == stage2 ==
    self-link `442267DC…`, golden **1 214 fixture / 14 366 check / 0 lỗi**
    (cảnh báo `runtime differs` chỉ do so sánh hash hoa/thường — false positive).
  - `check_repro.ps1` **REPRO PASS** (91 artifact: 46 object + 42 `.vym` + 3
executable, stage 1 SHA `9110A9CC…`); `i11_binding` **PASS** 4 toolchain
  (Win64 clang++, Win64 MSVC, Linux clang++, Linux g++); `o6a_abi` **87/87`;
  `o6a_interop` **13/13**; `o6b_m1` **PASS** (`constants=40 structs=11
  triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok`); `o6b_m3`
  **PASS** (`layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
  interop_lines=20`).
  - `i8_provenance.ps1` **PASS**; `o4_provenance.ps1` **PASS**;
    `audit_unsafe.ps1` `448/435`; `o0_audit.ps1 -Check` **CHECK OK**.
- **Tài liệu**: `spec/ownership.md` (§7.6/§7.7/§8 đánh dấu I8 ✅ 0.7.4),
  `docs/Ownership/Unsafe_vs_Unverified.md`, `docs/Standard_Modules/Expected.md`
  (§5b), `PLAN.md` (rev 10, bảng 0.7.4 ✅, gate G1/G1b/G3/G6), `README.md`,
  `selfhost/I_NOTES.md`.
- **Không đổi**: tag `0.7.3` = `009079a`, tag `0.7.2` (deref `721b150`), tag
  `0.7.1` = `92cbc01`, tag `0.7.0` = `3cb3c78` giữ nguyên; không đổi
  parser/HIR/ABI/layout/ngôn ngữ; golden và `rt.*` giữ nguyên byte (`rt.obj`
  `39E1BF8D…`, `rt.o` `1674BA5B…`).

## 0.7.5 — 2026-12-31 (tag `0.7.5`)

**An toàn bộ nhớ** — bản cuối 2026: `I9` (borrow graph thật) → `I10` (C2: bounds check
trong `unsafe`) → `I7` (`unverified fn`) → `Z2` (kiểm toán âm/dương), kèm nhóm sửa lỗi
`I9-fix` lộ ra nhờ `Z2`, cùng các gói `Z2.1`–`Z2.4` sửa phát hiện kiểm toán độc lập `Z2`,
`Z2.5` sửa 6 lỗi compiler từ kiểm toán độc lập vòng 2 (kèm fix review vòng 3), `Z2.6` dọn
manifest/tài liệu kiểm toán, `Z2.7` sửa 8 finding kiểm toán độc lập vòng 3, `Z2.8` sửa 8
finding kiểm toán độc lập vòng 4 + 3 nhóm false positive phụ và `Z2.9` sửa 12 finding
kiểm toán độc lập vòng 5 (10 lỗi soundness + 1 crash-risk + 1 false positive).
Mỗi gói một chuỗi commit riêng, quy tắc fix ở `PLAN.md` §6. Đã phát hành 2026-12-31 (tag `0.7.5`, GitHub Release `0.7.5`).

### Breaking

#### Borrow graph thật thay counter `mutable_depth`/`has_mutable` (`I9`)

- **Cũ** (0.7.0–0.7.4): mỗi `BorrowState` chỉ có counter `mutable_depth`/`shared_count`;
  B1 vẫn so `> 0` tại mỗi binding nên `int32& a = x; { int32& b = x; }  bị từ chối
  (`cannot create a second mutable reference to 'x'`) dù hai borrow lồng nhau đúng nghĩa;
  ngược lại reborrow qua sibling và call trả ref trên biến thường được nhận thoáng hơn
  cần thiết.
- **Mới**: mỗi borrow được cấp là một node trong borrow graph (root, mutability, parent,
  borrow-scope depth, live; side-table trong `mir_builder.vyn`, `ActiveRef` nối node
  qua `ar_node_`). Counter `mutable_depth`/`shared_count` trong `--audit-unsafe` chỉ
  còn là số dẫn xuất; định dạng trace giữ nguyên.
  - Nested mutable **khác binding** trong block lồng **được nhận** (outer borrow tạm treo
    khi block trong chạy, sống lại sau block): `int32& a = x; { int32& b = x; x = ... }`
    compile được; fixture `mir/lifetime/i4_nested_mutable_pin.vyn` đổi từ
    `nested_mut_rejected` sang `nested_mut_accepted`.
  - Cùng scope vẫn bị reject: `int32& a = x; int32& b = x;` -> `cannot create a second
    mutable reference to 'x' — only one mutable borrow at a time`.
  - **Chặt hơn**: sibling reborrow (`int32& b = a; int32& c = a;`) bị reject — reborrow chỉ
    nhận khi mọi mutable node đang sống là parent/ancestor; call trả ref mà nguồn là biến
    thường (`int32& a = x; int32& b = get(x);`) cùng scope cũng bị reject như borrow độc
    lập.
  - Shared vs mutable vẫn xung đột trên cùng biến ở mọi scope (kể cả khác scope lồng nhau).
  - `check_store` vẫn giữ guard `unsafe` (`spec/ownership.md` §7.1); không đổi
    `unsafe`/`unverified`/`C2`.
- **Fixture / golden**: `i4_nested_mutable_pin.vyn`, `o2_borrow_accounting_mut.vyn`,
  `o3_unverified_accounting.vyn`, `o3_unverified_borrow.vyn`, `h10_H19_ref_to_temp.vyn`
  đổi kỳ vọng; thêm `mir/lifetime/i9_borrow_graph.vyn`; golden Win64/Linux re-bless
  `provenance=expected:I9` (**1 199 fixture / 14 195 check / 0 lỗi** Win64; **1 215 /
  14 377 / 0** Linux).
- **Gate**: `o0_audit.ps1 -Check` **CHECK OK** sau rebaseline (`blocks=2147`,
  selfhost 2071 + std 76; coverage **58,01 %**, logical 50 735, unsafe_lines 21 302,
  unverified_lines 1 072); `o2_accounting.ps1` PASS; `i8_provenance.ps1` PASS;
  `o4_provenance.ps1` PASS; `audit_unsafe.ps1` corpus `sites=448 files=1215
  failed=435 diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=5`;
  bootstrap Win64 `DB2B7BC8…` / Linux `3FBF61B5…` PASS. `o5_borrow.ps1`: mọi kiểm tra
  thuộc phạm vi `I9` PASS; hai kỳ vọng cũ (mangle thời 0.7.0, R-ref chưa loại fixture
  âm `selfhost/i8/`) là lỗi thời từ 0.7.2/0.7.4, không liên quan `I9` — ghi vào hàng đợi
  `Y1` ở `PLAN.md` §6.
- **Migrate**: code cũ từng dựa vào counter reject hoặc sibling reborrow được nhận cần
  đưa borrow vào block lồng riêng / dùng một tên reference duy nhất theo chuỗi reborrow.

#### Bounds check array tĩnh luôn bật trong `unsafe` (C2 đóng, `I10`)

- **Cũ** (0.7.0–0.7.4): `unsafe` tắt bounds check runtime của **array tĩnh** — `a[i]` trong
  `unsafe` không có `icmp` + `__vyn_panic`, truy cập vượt bounds ghi/đọc ngoài mảng (nợ có tên
  `spec/ownership.md` §7.5.2, pin bởi fixture I4 `codegen/i4_c2_bounds_pin.vyn`). Đây là hành
  vi codegen, không phải định nghĩa của `unsafe`.
- **Mới** (0.7.5/I10): `Emitter.emit_bounds_check` (`selfhost/codegen/emitter.vyn`) **luôn**
  phát bounds check cho array tĩnh ở mọi truy cập chỉ số, bất kể có nằm trong `unsafe` hay
  `unverified`; trường `cur_in_unsafe_` bị xoá và `lower_inst` không còn chép `inst.in_unsafe`.
  Không còn site `C2` trong `--audit-unsafe` (`C2=0`). `unsafe` giờ chỉ còn **A** (raw
  operations) — `unverified` không bao giờ tắt bounds check (như cũ).
  - Chương trình vượt bounds trong `unsafe` giờ **panic runtime** thay vì ghi ngoài mảng:
    `codegen/26_array_unsafe.vyn` (`a[5] = 1` trên `int32 a[3]`) in `index out of bounds
    (line 4)` rồi abort (exit `-1073740791` Win64 / `134` Linux trong golden link).
  - **Fixture / golden**: `codegen/i4_c2_bounds_pin.vyn` đổi kỳ vọng — cả `safe_read` lẫn
    `unsafe_write` mang `icmp` + `__vyn_panic`; `codegen/26_array_unsafe.vyn` (LLVM/object/link
    output) và `mir/cfg/05_assign_array_element.vyn` (chỉ LLVM; fixture `#pragma vyn cnumber`
    có `unsafe` bọc cả mảng + ghi chỉ số — object `-c` 335 B và C/HIR/MIR không đổi) đổi kỳ
    vọng; golden Win64/Linux re-bless
    `provenance=expected:I10` (4 + 2 + 1 record mỗi nền; **1 199 fixture / 14 195 check / 0 lỗi**
    Win64; **1 215 / 14 377 / 0** Linux).
- **Gate**: `audit_unsafe.ps1` corpus `sites=443 files=1215 failed=435 diagnostics=435
  errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=0` (C2 +5 site cũ biến mất); `o0_audit.ps1
  -Check` **CHECK OK** (blocks 2 147 không đổi — I10 không đổi unsafe block; logical 50 725,
  unsafe_lines 21 302, unverified_lines 1 072, coverage **58,00 %**); `o2_accounting.ps1`,
  `i8_provenance.ps1`, `o4_provenance.ps1` PASS; bootstrap Win64 `3046F437…` / Linux
  `4DB6A9E2…` PASS (I10 đổi output codegen nên bootstrap cần 2 vòng: seed 0.7.4 dựng stage1
  theo luật C2 cũ, lấy stage1 làm stage0 dựng vòng 2 đạt fixpoint stage1 == stage2).
- **Migrate**: code cũ dựa vào `unsafe` để truy cập array tĩnh ngoài bounds phải sửa chỉ số
  (hoặc cố ý dùng con trỏ thô trong `unsafe`); không có từ khóa nào tái tạo hành vi cũ. Code
  dùng `unsafe` đúng cách (chỉ raw operations) không đổi gì ngoài việc có thêm bounds check
  runtime (chi phí nhỏ; mọi truy cập hợp lệ chạy như trước).

### Added

#### `unverified fn` — effect ở chữ ký hàm (`I7`)

- **Mới** (0.7.5/I7): `unverified` trước đây chỉ nhận dạng block `unverified { ... }`; gặp
  `unverified fn ...` parser báo `expected 'fn' or a return type after 'unverified'` (còn
  message nội bộ ghi `planned for 0.7.1 / I7`). Nay `unverified` là effect ở mức chữ ký hàm:
  `unverified fn f(...) { ... }`, `unverified <return-type> f(...) { ... }`,
  `export unverified ...`, và trong struct `unverified` method / constructor / destructor /
  operator / virtual method (`virtual unverified int32 get() { ... }`). `unverified` field
  vẫn bị từ chối (`expected a method after 'unverified' in struct body`).
  - Parser desugar thân hàm thành `block { unverified { body } }`
    (`wrap_unverified_body`/`wrap_fn_body_unverified` trong `selfhost/parsing/parser.vyn`):
    stmt `unverified` AST kind 18 bọc block thân gốc, một compound block kind 1 bọc ngoài giữ
    root thân hàm vẫn là block (HIR/MIR đọc `sp[body].sstart`; bản đầu thiếu outer block làm
    dump HIR/MIR chỉ còn `block` rỗng — đã sửa). HIR kind 15 / MIR `st_unverified`, nên
    `unverified fn` chạy **đúng** đường của `unverified { }`: suppress B1 message, B2/C1/C2
    chạy đầy đủ, **không** cấp A (raw pointer/C-style cast/nullptr vẫn cần `unsafe`).
  - Không thêm field nào vào `AFunction` (stride 272 B giữ nguyên) hay `HFunction`
    (184 B giữ nguyên). `unverified template ...` / `template <typename T> unverified ...`
    chưa được parser hỗ trợ (parser báo `expected 'fn' or a return type after 'unverified'`)
    — ghi nhận cho đợt sau.
    - Local function (`fn` lồng trong thân hàm): parser vẫn từ chối với message mới (fixture
      `selfhost/corpus/parser/err/i7_unverified_fn_local.vyn`); `unverified` không dùng làm tên
      biến/hàm được nữa vì là keyword.
- **Không breaking**: chương trình trước đây không compile được với `unverified fn`; code dùng
  `unverified { }` giữ nguyên hành vi. **Migrate**: có thể thay `fn f(...) { unverified { body } }`
  bằng `unverified fn f(...) { body }` khi toàn bộ thân hàm cần suppress B1; nếu chỉ một đoạn
  cần suppress thì giữ block hẹp hơn. `unverified fn` không thay thế `unsafe`.
- **Fixture / golden**: thêm `mir/lifetime/i7_unverified_fn.vyn` (dương: free fn, method
  `Box::bump`, `export unverified`, ctor/dtor/operator/virtual method), `i7_unverified_fn_no_a.vyn`
  (âm: raw pointer/cast trong `unverified fn` vẫn bị từ chối 3 lỗi A),
  `parser/err/i7_unverified_fn_local.vyn`; `parser/err/o3_unverified_fn.vyn` đổi golden (message
  mới, 2 lỗi `1:19`/`1:21`); golden Win64/Linux re-bless `provenance=expected:I7`
  (**1 202 fixture / 14 228 check / 0 lỗi** Win64; **1 218 fixture / 14 410 check / 0 lỗi**
  Linux).
- **Gate**: `audit_unsafe.ps1` corpus `sites=449 files=1218 failed=437 diagnostics=437
  errors=0 crashed=0 A=426 B1=37 B2=0 C1=0 C2=0` (B1 +6 do 3 fixture mới); `o0_audit.ps1
  -Check` **CHECK OK** sau rebaseline (`blocks=2149` = selfhost 2 073 + std 76, logical
  50 805, unsafe_lines 21 334, unverified_lines 1 072, coverage **58,01 %**);
  `o2_accounting.ps1` PASS (`files=44 borrow_lines=201 scope_lines=65`);
  `i8_provenance.ps1` PASS (`dataflow_notes=2 summary_notes=1 lint_warnings=2`);
  `o4_provenance.ps1` PASS (`discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1`);
  bootstrap Win64 `D9D90E8D…` / Linux `770EB18A…` PASS (`std-vym` 6 module build đủ).
- **Tài liệu**: `spec/ownership.md` (§7.1, §7.7, §8), `docs/Ownership/Unsafe_vs_Unverified.md`
  (status, §7, §9), `PLAN.md` (rev 13), `selfhost/I_NOTES.md` (mục I7).

#### Kiểm toán âm/dương (`Z2`)

- **Mới** (0.7.5/Z2): bộ kiểm toán riêng `selfhost/z2/` (59 fixture) + `selfhost/z2/manifest.txt`
  (6 cột TAB: id / file / mode / expect / expect_detail / note) + `selfhost/z2_audit.ps1`
  (tham số `-Driver`, `-Root`, `-VymDir`; tự tìm `std-vym` cạnh runDir của driver).
  Fixture đặt **ngoài** `selfhost/corpus/` để không đổi golden. 105 dòng kiểm tra qua bốn
  mode: `hir` (`--hir`), `mir` (`--mir`), `llvm` (`--llvm`), `c` (`-c -o obj`).
  - Ca **dương** (`expect=ok`): exit 0 và mọi regex trong `expect_detail` khớp output (vd
    `n01` có `__vyn_panic` + `icmp`, `a04` có `define i32`, `u01` HIR có `unverified`).
  - Ca **âm** (`expect=err`): exit != 0, mọi dòng `<file>:<dòng>:<cột>: error: <message>`
    phải khớp **đúng** một kỳ vọng `dòng:cột:regex` và mọi kỳ vọng đều phải được khớp (không
    thừa/thiếu), dùng chung cho HIR, MIR, LLVM và `-c`. Nhóm: parser/cú pháp (`p*`), kiểu/
    HIR (`t*`), A raw ops (`a*`), B1 borrow (`b*`), I9 borrow graph (`i*`), C1 move
    (`c*`), I7 `unverified` (`u*`), I10 bounds check (`n01`), `expected` must-use (`e*`).
  - Ca **khoảng trống đã biết** (`expect=gap`): chỉ kiểm exit hiện tại (`exit=N`); exit đổi
    thì audit FAIL để nhắc cập nhật manifest; báo `GAP` riêng, không tính FAIL. Toàn bộ gap
    được ghi vào hàng đợi `Y1` ở `PLAN.md` §6.
  - **Kết quả** (stage1 sau `I9-fix`): `Z2 audit: 105 rows, 96 pass, 0 fail, 9 gap (known Y1)`.
  - **Lỗi tìm thấy & sửa trong 0.7.5** (nhóm `I9-fix`, mục "Sửa lỗi" bên dưới): bind tham
    chiếu vào member bị từ chối nhầm (kind 13); bind tham chiếu vào ternary lọt lưới; trả
    tham chiếu tới member/phần tử của local hoặc tham số by-value lọt lưới; `move` biến đang
    bị borrow lọt lưới; hai tham chiếu tới cùng phần tử/member lọt lưới borrow check.
  - **Lỗi còn lại vào `Y1` (không sửa trong 0.7.5)**: implicit `bool -> int32`, float literal
    sang `int32`, `T&` non-const nhận rvalue từ lời gọi hàm (`get(1)`), `move` xuyên loop
    backedge, reference field trong struct, chia cho 0 hằng, array field bị parser từ chối,
    `break`/`continue` ngoài vòng lặp được nhận, lỗi EOF báo vị trí `0:0`.
- **Fixture pin / golden** (`I9-fix`): thêm `mir/lifetime/i9fix_member_ref_bind.vyn` (dương)
  và `mir/lifetime/i9fix_lifetime_gaps.vyn` (âm, 6 lỗi lifetime/borrow/move); golden Win64/Linux
  re-bless `provenance=expected:I9` (+2 fixture, +20 record mỗi nền; `+20 ~0 -0`).
- **Gate** (Win64, driver = stage1 `C09F36C9…`): `o0_audit.ps1 -Check` **CHECK OK** (blocks
  2 161 = selfhost 2 085 + std 76, logical 50 933, unsafe_lines 21 379, unverified_lines
  1 072, coverage **58,03 %**); `audit_unsafe.ps1` corpus `sites=449 files=1220 failed=438
  diagnostics=438 errors=0 crashed=0 A=426 B1=37 B2=0 C1=0 C2=0`; `i8_provenance.ps1`,
  `o4_provenance.ps1`, `o2_accounting.ps1` PASS (`files=46 borrow_lines=210 scope_lines=68`);
  `z2_audit.ps1` 96 pass / 0 fail / 9 gap.
- **Bootstrap** (sau `I9-fix`): Win64 stage1 == stage2 == self-link
  `C09F36C971195E3C1AD04A0FE9609E1F165048A701061ED1C58F54FAD45413C6` (38 944 256 B);
  Linux `/tmp/z2_linux_build/h97_bootstrap_rBqudd`: stage1 == stage2 == self-link
  `B8285D956C2CD181F9AFCF9A10DAA1BC715006A84B00331230E9F0A647C5751A` (1 408 160 B).

#### Z2.1 — lifetime (sửa lỗi kiểm toán độc lập Z2)

- **Sửa lỗi** (0.7.5/Z2.1, commit `Z2.1:`): sáu lỗ/false positive lifetime lộ ra khi kiểm toán
  độc lập `Z2` (Gemini/Antigravity) — chi tiết từng mục ở "Sửa lỗi" bên dưới: local che tham
  số reference vẫn lọt `check_return`; trả/bind member hoặc phần tử của lời gọi tạm
  (`make().x`); FP `return s.p[0]` qua field con trỏ của struct by-value; FP trả tham số
  reference qua biến local ref (`int32& r = x; return r;`); ternary trả local/tham số
  by-value lọt tới LLVM.
- **Cơ chế mới** (`selfhost/mir/mir_builder.vyn`): side-table `sc_ext_` theo scope (resize
  cùng `sc_*`, khởi tạo 0 trong `declare`) + `local_ext`/`mark_local_ext`; helper
  `place_is_external`/`place_is_temp`/`synth_ret_danger`; message mới `returning a
  reference to a temporary value (dangling reference)` (lifetime tổng hợp kind 5, không thêm
  trường vào `MExpr`/MIR dump).
- **Fixture pin / golden**: `mir/lifetime/z21_lifetime_gaps.vyn` (âm+dương); golden Win64/Linux
  re-bless `provenance=expected:I9` (+1 fixture, +11 check mỗi nền): Win64 **1 205 / 14 261 /
  0**, Linux **1 221 / 14 443 / 0**.
- **Gate** (Win64, driver = stage1 `1618A27A…`): `o0_audit.ps1 -Check` **CHECK OK** (blocks
  2 177 = selfhost 2 101 + std 76, logical 51 167, unsafe_lines 21 472, unverified_lines 1 072,
  coverage **58,04 %**); `audit_unsafe.ps1` corpus `sites=450 files=1221 failed=439
  diagnostics=439 errors=0 crashed=0 A=427 B1=37 B2=0 C1=0 C2=0` (+1 fixture pin); `z2_audit.ps1`
  105 dòng / 96 pass / 0 fail / 9 gap; `i8_provenance.ps1` PASS (`dataflow_notes=2
  summary_notes=1 lint_warnings=2`), `o4_provenance.ps1` PASS (`discard_lines=2 chain='b <- a <-
  r' expr=1 drop_exit=1`), `o2_accounting.ps1` PASS (`files=47 borrow_lines=213
  scope_lines=69`).
- **Bootstrap**: Win64 stage1 == stage2 == self-link
  `1618A27A0B45A43A4697BE7B59F395C6863D97650BDFF504D21B572CE2D04244` (38 946 816 B); Linux
  `/tmp/z21_linux_build/h97_bootstrap_Ko4EPN`: stage1 == stage2 == self-link
  `709C00F5AB13EAA4AAC7512E0BB8BC5295C6BF200CC09D21BCDD393B930D3CFC` (1 412 544 B).
- **Tài liệu**: `spec/ownership.md` (§3.5), `PLAN.md` (rev 15), `selfhost/I_NOTES.md` (mục
  Z2.1).

#### Z2.2 — borrow/alias (sửa lỗi kiểm toán độc lập Z2)

- **Sửa lỗi** (0.7.5/Z2.2, commit `Z2.2:`): các lỗ borrow/alias lộ ra khi kiểm toán độc lập
  `Z2` (Gemini/Antigravity) — chi tiết từng mục ở "Sửa lỗi" bên dưới: gán member/phần tử của
  biến đang bị borrow lọt; alias qua tham số lời gọi lọt (kể cả method mutate struct đang bị
  borrow); cast/deref trong `unsafe` rửa alias và `&x` gán vào `int32*&`; `move` do người
  dùng định nghĩa bị coi là builtin; `move(r)` trên tham chiếu tiêu thụ nhầm `x`.
- **Cơ chế mới** (`selfhost/mir/mir_builder.vyn`, `selfhost/hir/hir_builder.vyn`): helper
  `place_root_var`, `canon_root_l`, `expr_is_active_ref_l`, `expr_same`, `place_same`,
  `check_call_borrow_l`, `check_call_alias_l`, `check_bind_strict_l`; `ex_assign` đi theo
  root place; `ex_call` kiểm tham số ref ở call site (mọi check chạy cả trong `unsafe`, báo
  audit B1 khi `unverified`); `st_decl` nhánh place (`ik == 8 || 12 || 13 || 19`) dùng
  `place_root_var`/`check_bind_strict_l`; `place_is_temp` bóc cast kind 19.
- **Luật ngôn ngữ chốt trong Z2.2**:
  - cast/deref không "rửa" alias trong `unsafe`: `int32& b = (int32&)x;`/`int32& b = *p;` đi
    qua borrow check chặt (`check_bind_strict_l`); `&x` không phải place nên không bind được
    vào tham chiếu con trỏ (`int32*&`) (`binding a reference to a temporary value (dangling reference)`);
  - call site: tham số ref không được trùng place với tham số ref khác khi ít nhất một bên
    mutable (`cannot pass 'x' as multiple references when at least one is mutable`), và tham số
    ref không được trùng biến đang có borrow sống (`cannot pass 'x' by mutable reference — it is
    already borrowed mutably`, `cannot pass 'x' by reference — it is already borrowed mutably`),
    trừ khi đối số là active reference (reborrow); method non-const nhận `this` mutable nên
    `p.bump()` khi `p` đang bị borrow cũng bị chặn;
  - quy tắc **mut-vs-shared tại call site**: đối số mutable **không** bị reject chỉ vì còn const
    ref sống tới cùng biến (Vyn cho phép mutable call arg khi const view còn sống — corpus hợp lệ
    `248_std_unique_ptr.vyn`: `io::println("{} {} {}", r.get(), cr, rr)`); cặp const+mutable
    cùng place vẫn bị `check_call_alias_l` bắt, alias mut+const ở binding/gán vẫn chặt;
  - destructor compiler-sinh ở scope exit/return không phải call site của người dùng: bỏ qua
    call-site borrow/alias check và `scan_expr_uses` không kéo last-use của ref tới call
    destructor (destructor chạy khi scope/borrow đã kết thúc; sửa hồi quy corpus 236/237/238/
    248/249);
  - `move(r)` trên tham chiếu tiêu thụ **handle tham chiếu** `r` (không phải `x`): `r` thành
    moved-out (`use of moved-out variable 'r'`), `x` vẫn hợp lệ;
  - `move` do người dùng định nghĩa **shadow** builtin `move` (HIR + MIR): `34_fn_user_defined_move.vyn`
    exit 0 cả `--hir`/`--mir`; corpus `hir/move/30_builtin_beats_user_function.vyn` đổi luật
    (user-defined thắng) và exit 0;
  - không báo trùng: khi call-site đã báo lỗi cho tham số ref, bind kết quả call trả ref không
    báo lại lần nữa (`i04_call_ref_conflict_err`/`i9_borrow_graph` 1 lỗi `7:19`).
- **Fixture pin / golden**: thêm `mir/lifetime/z22_borrow_gaps.vyn` (âm+dương); đổi
  `hir/move/30_builtin_beats_user_function.vyn`; golden Win64/Linux re-bless `provenance=expected:I9`
  cho `30_builtin_beats_user_function.vyn`, `i9_borrow_graph.vyn`, `z22_borrow_gaps.vyn`.
  Win64 **1 206 / 14 272 / 0**, Linux **1 222 / 14 454 / 0**.
- **Gate** (Win64, driver = stage1 `9E2036E8BDE2866768211F8881EB1A01B9465AAE0886D29250C73092F19386B5`): `o0_audit.ps1 -Check` **CHECK OK** (blocks
  2 207 = selfhost 2 131 + std 76, logical 51 580, unsafe_lines 21 582, unverified_lines 1 072, coverage **58,16 %**,
  rebaseline lexed count `blocks=2207; std=76; sh=2131`); `audit_unsafe.ps1` corpus
  `sites=457 files=1222 failed=439 diagnostics=439 errors=0 crashed=0 A=428 B1=43 B2=0 C1=0 C2=0`; `z2_audit.ps1` 105 dòng / 96 pass / 0 fail / 9 gap (manifest `i04` đổi message
  `7:19`); `i8_provenance.ps1` PASS (`dataflow_notes=2 summary_notes=1 lint_warnings=2`), `o4_provenance.ps1` PASS (`discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1`), `o2_accounting.ps1` PASS (`files=48 borrow_lines=231 scope_lines=75`).
- **Bootstrap**: Win64 stage1 == stage2 == self-link `9E2036E8BDE2866768211F8881EB1A01B9465AAE0886D29250C73092F19386B5` (38 958 080 B); Linux
  `/tmp/z22_linux_build/h97_bootstrap_N8liYw`: stage1 == stage2 == self-link `23B7713DC294C6A468EF43D458D1D60771C5ABDED0368191B003752E4D0E2333` (1 421 224 B).
- **Tài liệu**: `spec/ownership.md` (§3.5, §7), `PLAN.md` (rev 16), `selfhost/I_NOTES.md`
  (mục Z2.2).
- **Không sửa trong 0.7.5** (ghi `Y1` ở `PLAN.md` §6): Low14 whole-root borrowing (từ chối
  nhầm borrow hai field/phần tử rời nhau của cùng biến), Low15 HIR abort che chẩn đoán borrow
  của MIR.

#### Z2.3 — const/rvalue ref binding (sửa lỗi kiểm toán độc lập Z2)

- **Sửa lỗi** (0.7.5/Z2.3, commit `Z2.3:`): các lỗ const/rvalue lộ ra khi kiểm toán độc lập
  `Z2` (Gemini/Antigravity) — chi tiết ở "Sửa lỗi" bên dưới: `int32& r = x;` bind được const
  local/array/member/param; `set(1)`/`take(make().x)`/`p.bump_by(1)`/`get(1)` nhận rvalue cho
  tham số `T&` non-const.
- **Cơ chế mới** (`selfhost/mir/mir_builder.vyn`): helper `expr_is_rvalue_arg_l`,
  `check_const_bind_l` (`cannot bind a mutable reference to a const value`, audit B1
  `mutable reference bound to a const value`), `check_rvalue_ref_l` (`cannot bind a temporary
  value to a non-const reference`, audit B1 `mutable reference bound to a temporary value`);
  `ex_call` kiểm tham số ref non-const (receiver `this` miễn luật rvalue nhưng vẫn kiểm const);
  `st_decl` kiểm bind mut ref vào place const; overload resolution ở MIR `rank_hfn_call_l` +
  `find_hfn_l(name, an, argstart)` để chọn đúng `f(int32&)`/`f(const int32&)`.
- **Fixture pin / golden**: `mir/lifetime/z23_const_rvalue_ref.vyn` (8 ca âm + ca dương); manifest
  `g03_call_ref_rvalue_err/hir` đổi gap → `err` (`5:19: cannot bind a temporary value to a
  non-const reference`). Golden Win64/Linux re-bless `provenance=expected:I9` (+1 fixture, +10
  record): Win64 **1 207 / 14 283 / 0**, Linux **1 223 / 14 465 / 0**.
- **Gate** (Win64, driver = stage1 `35CEDE1A…`): `o0_audit.ps1 -Check` **CHECK OK** sau rebaseline
  (blocks 2 214 = selfhost 2 138 + std 76, logical 51 759, unsafe_lines 21 619,
  unverified_lines 1 072, coverage **58,23 %**); `audit_unsafe.ps1` corpus `sites=457 files=1223
  failed=440 diagnostics=440 errors=0 crashed=0 A=428 B1=43 B2=0 C1=0 C2=0` (+1 fixture pin);
  `z2_audit.ps1` 105 dòng / 97 pass / 0 fail / 8 gap (manifest `g03` đóng); `i8_provenance.ps1`
  PASS (`dataflow_notes=2 summary_notes=1 lint_warnings=2`), `o4_provenance.ps1` PASS
  (`discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1`), `o2_accounting.ps1` PASS
  (`files=49 borrow_lines=248 scope_lines=80`).
- **Bootstrap**: Win64 stage1 == stage2 == self-link
  `35CEDE1A6382946C20EDF3BA4266851B4307352B00AD6895EA624CA4A651A4A9` (38 960 640 B); Linux
  `/tmp/z23_linux_build/h97_bootstrap_C2BWJl`: stage1 == stage2 == self-link
  `58C91B7C98E683756EE26B868DD4309E97D38FEB3C59C0EDD1526B3C49691AA2` (1 425 576 B).
- **Tài liệu**: `spec/ownership.md` (§3.5), `PLAN.md` (rev 17), `selfhost/I_NOTES.md` (mục Z2.3).

#### Z2.4 — runner/manifest/tài liệu (sửa lỗi kiểm toán độc lập Z2)

- **Sửa lỗi** (0.7.5/Z2.4, commit `Z2.4:`): Med13/Low16/Low17 từ kiểm toán độc lập `Z2`
  (Gemini/Antigravity) — chi tiết ở "Sửa lỗi" bên dưới. Không đổi mã compiler nên golden
  Win64 **1 207 / 14 283 / 0**, Linux **1 223 / 14 465 / 0** và bootstrap `35CEDE1A…` /
  `58C91B7C…` giữ nguyên.
- **Runner `selfhost/z2_audit.ps1`**: fail trước khi chạy khi trùng `id` hoặc trùng
  `(file, mode)`; `expect=err` so `file` trong chẩn đoán với fixture của dòng và fail khi có
  warning hoặc dòng lỗi/crash không khớp `file:line:col: error: msg` (mode `c`: mọi dòng
  non-diagnostic fail; `hir`/`mir`/`llvm`: cho phép dump in trước lỗi); `expect_detail` tách
  bằng `;;` (dùng được alternation `|`); mode `c`: `ok` cần object tồn tại + size > 0, `err`
  cần không có object.
- **Manifest `selfhost/z2/manifest.txt`**: 31 dòng `ok` hir/mir/llvm pin toàn bộ output
  (`\A...\z`); 4 dòng `c` kiểm bằng object non-empty; id `a04/llvm`/`b09/llvm`/`n01/llvm` đổi
  thành `a04_raw_ops_unsafe_ok/llvm`/`b09_member_ref_bind_ok/llvm`/`n01_bounds_unsafe_llvm_ok/llvm`;
  `p02_unclosed_brace/hir` chuyển `err` → `gap` `exit=1` (Y1 EOF 0:0); note `c03`/`c04` ghi
  đúng nguyên nhân builtin `move` chỉ nhận identifier → `undeclared identifier 'move'`.
- **Low17**: bỏ dòng `- **Tài liệu**:` trùng trong `CHANGELOG.md` (I7), sửa backtick lỗi ở
  gate `Z2.2`; `spec/ownership.md` §3.5 nêu `I9-fix` tham số by-value root IdentRef đi nhánh
  `ek == 6` và ghi FP `s.p[0]` nhận nhờ dừng chuỗi khi base `ptr_depth > 0`.
- **Gate** (Win64, driver = stage1 `35CEDE1A…`): `z2_audit.ps1` **105 dòng / 96 pass / 0 fail
  / 9 gap** (8 gap + `p02`); `o0_audit.ps1 -Check` CHECK OK (blocks 2 214 không đổi).
- **Tài liệu**: `PLAN.md` (rev 18), `selfhost/I_NOTES.md` (mục Z2.4).

#### Z2.5 — sửa 6 lỗi compiler vòng 2 + fix review vòng 3 (kiểm toán độc lập Z2)

- **Sửa lỗi** (0.7.5/Z2.5, commit `Z2.5:`): 6 lỗi compiler từ kiểm toán độc lập vòng 2
  (Luna/Codex + Gemini/Antigravity) và các fix phát sinh từ review vòng 3 (probe `&x`,
  phạm vi function cho nhánh con trỏ, `this`/receiver qua con trỏ, place `p[0]`/`p->x`/
  ternary/chuỗi con trỏ, const xuyên base con trỏ, const-drop trong `unverified`) — chi tiết
  ở "Sửa lỗi" bên dưới. Không đổi luật mut-vs-shared tại call site (Z2.2) hay gap `Y1`.
- **Fixture pin**: corpus `selfhost/corpus/mir/lifetime/z25_audit_round2.vyn` (9 lỗi MIR +
  ca dương); 8 fixture `selfhost/z2/z25_*` vòng 2 + 8 fixture hồi quy vòng 3
  (`z25_deref_probe_ok`, `z25_const_ptr_deref_ok`, `z25_unverified_const_return_ok`,
  `z25_ptr_deref_scope_alias_err`, `z25_this_place_alias_err`, `z25_ptr_place_alias_err`,
  `z25_ptr_chain_alias_err`, `z25_ptr_receiver_alias_err`); manifest 146 dòng.
- **Golden** (re-bless `-Reason I9 -Fixture "z25_audit_round2.vyn"`): Win64 **1 208 fixture /
  14 294 check / 0 lỗi**; Linux **1 224 fixture / 14 476 check / 0 lỗi**.
- **Bootstrap chính thức** (2 round từ seed 0.7.4): Win64 `454E0EA8…` (38 963 200 B); Linux
  `ED30A33F…` (1 426 136 B).
- **Gate** (Win64, driver = stage1 `454E0EA8…`): `z2_audit.ps1` **142 dòng / 133 pass /
  0 fail / 9 gap**; `o0_audit.ps1 -Check` CHECK OK sau rebaseline (blocks 2 233 / selfhost
  2 157 + std 76, logical 52 059, unsafe_lines 21 692, unverified_lines 1 072, coverage
  58.33 %); `audit_unsafe.ps1` corpus: sites=497 files=1224 failed=435 diagnostics=435 errors=0 crashed=0 A=473 B1=24 B2=0 C1=0 C2=0; `i8_provenance.ps1` / `o4_provenance.ps1` /
  `o2_accounting.ps1` PASS (`o2` files=50 borrow_lines=253 scope_lines=82).
- **Tài liệu**: `spec/ownership.md` (§3.5 + header), `PLAN.md` (rev 20),
  `selfhost/I_NOTES.md` (mục Z2.5).

#### Z2.6 — dọn manifest/tài liệu kiểm toán sau vòng 2

- **Tài liệu runner** (`selfhost/I_NOTES.md`): mục Z2 cập nhật đúng runner `Z2.4` — regex
  `;;`-separated, fail khi trùng `id`/`(file, mode)`, fail warning/dòng lỗi lạ, kiểm `file`
  chẩn đoán, kiểm object non-empty mode `c ok` (và không có object mode `c err`), không còn ghi
  "warnings ignored".
- **Manifest `selfhost/z2/manifest.txt`**: header dòng 4 sửa thành
  `c ok detail empty (object checked); c err giữ line:col:regex`; đổi id
  `g03_call_ref_rvalue_gap/hir` → `g03_call_ref_rvalue_err/hir` (giữ nguyên fixture
  `g03_call_ref_rvalue_gap.vyn`, rà tham chiếu id).
- **Không đổi** compiler/golden/bootstrap: `z2_audit` **142 dòng / 133 pass / 0 fail / 9 gap**;
  golden Win64 1 208 / 14 294 / 0, Linux 1 224 / 14 476 / 0; self-link Win64 `454E0EA8…` /
  Linux `ED30A33F…`.

#### Z2.7 — sửa 8 finding kiểm toán độc lập vòng 3

- **Sửa lỗi** (0.7.5/Z2.7, commit `Z2.7:`): 8 finding kiểm toán độc lập vòng 3
  (Gemini/Antigravity): 7 lỗi soundness + 1 false positive — chi tiết ở "Sửa lỗi" bên dưới.
  Không đổi luật mut-vs-shared tại call site (Z2.2) hay gap `Y1`.
- **Fixture pin**: corpus `selfhost/corpus/mir/lifetime/z27_audit_round3.vyn` (7 lỗi MIR
  alias/chain + ca dương) và 9 fixture `selfhost/z2/z27_*` (8 âm + 1 dương
  `z27_ptr_receiver_param_ok`); manifest 165 dòng / 161 rows.
- **Golden** (re-bless `-Reason I9 -Fixture "z27_audit_round3.vyn"`): Win64 **1 209 fixture /
  14 305 check / 0 lỗi**; Linux **1 225 fixture / 14 487 check / 0 lỗi**.
- **Bootstrap chính thức** (stage0 = stage1 0.7.5 trước Z2.7): Win64 `A593D0A0…` (38 966 272 B);
  Linux `D9F7AA86…` (1 435 016 B).
- **Gate** (Win64, driver = stage1 `A593D0A0…`): `z2_audit.ps1` **161 dòng / 152 pass /
  0 fail / 9 gap**; `o0_audit.ps1 -Check` CHECK OK sau rebaseline (blocks 2 259 / selfhost
  2 183 + std 76, logical 52 431, unsafe_lines 21 806, unverified_lines 1 072, coverage
  58.41 %); `audit_unsafe.ps1` corpus: sites=592 files=1225 failed=436 diagnostics=436 errors=0 crashed=0 A=568 B1=24 B2=0 C1=0 C2=0;
  `i8_provenance.ps1` / `o4_provenance.ps1` / `o2_accounting.ps1` PASS (`o2` files=51
  borrow_lines=261 scope_lines=85).
- **Tài liệu**: `spec/ownership.md` (§3.5 + header), `PLAN.md` (rev 22),
  `selfhost/I_NOTES.md` (mục Z2.7).

#### Z2.8 — sửa 8 finding kiểm toán độc lập vòng 4 + 3 nhóm false positive phụ

- **Sửa lỗi** (0.7.5/Z2.8, commit `Z2.8:`): 8 finding kiểm toán độc lập vòng 4
  (Gemini/Antigravity): 8 lỗi soundness + 3 nhóm false positive phụ — chi tiết ở "Sửa lỗi"
  bên dưới. Không đổi luật mut-vs-shared tại call site (Z2.2) hay gap `Y1`.
- **Fixture pin**: corpus `selfhost/corpus/mir/lifetime/z28_audit_round4.vyn` (11 chẩn
  đoán MIR + ca dương) và 7 fixture `selfhost/z2/z28_*` (5 âm: `z28_double_ptr_alias_err`,
  `z28_const_ptr_bind_err`, `z28_const_ptr_arith_ret_err`, `z28_ternary_wide_err`,
  `z28_ret_local_casts_err`; 2 dương: `z28_recv_ptr_param_ok`, `z28_deep_const_mut_ok`);
  manifest 180 dòng / 176 rows (bỏ `z28_const_ptr_arith_err.vyn` cũ).
- **Golden** (re-bless `-Reason I9 -Fixture "z28_audit_round4.vyn"`): Win64 **1 210 fixture /
  14 316 check / 0 lỗi**; Linux **1 226 fixture / 14 498 check / 0 lỗi**.
- **Bootstrap chính thức** (stage0 = stage1 0.7.5 trước Z2.8): Win64 `4D95A7C7…` (38 967 808 B);
  Linux `713418E6…` (1 435 288 B).
- **Gate** (Win64, driver = stage1 `4D95A7C7…`): `z2_audit.ps1` **176 dòng / 167 pass /
  0 fail / 9 gap**; `o0_audit.ps1 -Check` CHECK OK sau rebaseline (blocks 2 283 / selfhost
  2 207 + std 76, logical 52 703, unsafe_lines 21 869, unverified_lines 1 072, coverage
  58.51 %); `audit_unsafe.ps1` corpus: sites=725 files=1226 failed=437 diagnostics=437 errors=0 crashed=0 A=701 B1=24 B2=0 C1=0 C2=0;
  `i8_provenance.ps1` / `o4_provenance.ps1` / `o2_accounting.ps1` PASS (`o2` files=52
  borrow_lines=261 scope_lines=85).
- **Tài liệu**: `spec/ownership.md` (§3.5 + header), `PLAN.md` (rev 23),
  `selfhost/I_NOTES.md` (mục Z2.8).

#### Z2.9 — sửa 12 finding kiểm toán độc lập vòng 5

- **Sửa lỗi** (0.7.5/Z2.9, commit `Z2.9:`): 12 finding kiểm toán độc lập vòng 5
  (Gemini/Antigravity): 10 lỗi soundness + 1 crash-risk + 1 false positive — chi tiết ở
  "Sửa lỗi" bên dưới. f09 (ref-returning call với đối số non-ident/nhiều tham số) không tái
  hiện với driver chính thức nên không sửa và không đưa vào fixture. Không đổi luật
  mut-vs-shared tại call site (Z2.2), gap `Y1` hay ABI/`rt.*`.
- **Fixture pin**: corpus `selfhost/corpus/mir/lifetime/z29_audit_round5.vyn` (24 chẩn đoán
  MIR + ca dương) và 13 fixture `selfhost/z2/z29_*` (11 âm: `z29_release_shadow_err`,
  `z29_self_ref_field_err`, `z29_ternary_65_err`, `z29_ptr_arith_alias_err`,
  `z29_const_cast_return_err`, `z29_const_cast_call_err`, `z29_indirect_ptr_reassign_err`,
  `z29_this_borrow_err`, `z29_const_compound_err`, `z29_inc_borrowed_member_err`,
  `z29_ret_temp_indirect_err`; 2 dương: `z29_reborrow_shadow_const_ok`,
  `z29_shadowed_ref_ok`); manifest 206 dòng / 202 rows (193 pass / 0 fail / 9 gap).
- **Golden** (re-bless `-Reason I9`: `11_compound_assign_no_reinit.vyn` modes
  `ast,hir,mir,llvm,c`, `274_own_type_pointer.vyn` mode `mir`, `z29_audit_round5.vyn`
  full modes): Win64 **1 211 fixture / 14 327 check / 0 lỗi**; Linux **1 227 fixture /
  14 509 check / 0 lỗi**.
- **Bootstrap chính thức** (stage0 = stage1 0.7.5 trước Z2.9): Win64 `6F9C572A…` (38 970 880 B);
  Linux `7648036C…` (1 439 512 B).
- **Gate** (Win64, driver = stage1 `6F9C572A…`): `z2_audit.ps1` **202 dòng / 193 pass /
  0 fail / 9 gap**; `o0_audit.ps1 -Check` CHECK OK (không cần rebaseline; blocks 2 309 / selfhost
  2 233 + std 76, logical 53 029, unsafe_lines 21 965, unverified_lines 1 072, coverage
  58.58 %); `audit_unsafe.ps1` corpus: sites=806 files=1227 failed=444 diagnostics=444 errors=0 crashed=0 A=783 B1=23 B2=0 C1=0 C2=0;
  `i8_provenance.ps1` / `o4_provenance.ps1` / `o2_accounting.ps1` PASS (`o2` files=53
  borrow_lines=280 scope_lines=90).
- **Tài liệu**: `spec/ownership.md` (§3.5 + header), `PLAN.md` (rev 24),
  `selfhost/I_NOTES.md` (mục Z2.9).

### Sửa lỗi

- **`Z2.7`: alias qua place con trỏ/member/deref/ternary lọt call-site check**
  (`selfhost/mir/mir_builder.vyn`, `origins_into`/`ptr_origins_l`/`place_origins_l`/
  `place_overlap_l`/`place_overlap_deref_l` + `path_overlap_l`/`path_reverse_steps_l`): call
  site trước đây chỉ so `place_same`/kind trực tiếp nên `f(x, *p)`, `f(p[0], *p)`,
  `g(s, ps->x)`, `g(p.q, p.q.z)` và `set(*p, x)`/`set(*p, y)` lọt. Nay mỗi place được quy về
  **hợp mọi origin** (root biến chuẩn hoá / `this`, qua deref/member/index/ternary, cast trong
  suốt; path root→leaf chuẩn hoá) rồi so overlap mọi cặp origin; `p.q` vs `p.q.z` nhận đúng
  quan hệ cha–con. Fixture `z27_call_alias_ptr_place_err.vyn`,
  `z27_call_alias_ternary_ptr_err.vyn`, `z27_call_alias_ternary_call_err.vyn`.
- **`Z2.7`: receiver qua con trỏ không resolve pointee + FP `pp->m(pp)`** (`mir_builder.vyn`,
  `ex_call` + `place_overlap_deref_l`): `pp->m(...)` trước đây dùng `pp` thay vì pointee `*pp`
  làm `this` nên `pp->m(s)`, `pq->n(p.q.z)`, `pq->n(pq2->q.z)` lọt; đồng thời `pp->m(pp)`
  (truyền chính biến `pp` cho tham số `S*&`) bị từ chối nhầm. Nay receiver lấy origin pointee
  của receiver (deref depth 1) còn tham số `pp` giữ origin biến `pp` → các ca alias bị từ
  chối, FP được nhận. Fixture `z27_call_alias_ptr_recv_err.vyn`,
  `z27_ptr_receiver_param_ok.vyn`.
- **`Z2.7`: mọi nhánh ternary** (`ptr_origins_l`/`place_origins_l`/`ptr_origin_first_l`):
  origin của ternary trước đây chỉ lấy nhánh non-zero đầu tiên nên `int32* p = c ? &x : &y;`
  bỏ sót `y` (`ay = 3; b = 4;` lọt). Nay hợp origin của tất cả nhánh → `cannot create a
  second mutable reference to 'y'`; nhánh `w/x` và `y/z` rời nhau vẫn được nhận.
- **`Z2.7`: const pointee dừng ở `ptr_depth > 0`** (`ptr_const_l`/`expr_const_l` +
  `hir_ptr_const`/`hir_expr_const`): `*(int32*)s.p` và `((int32*)s.p)[0]` trên field
  `const int32*` trước đây lọt const-return vì phép kiểm dừng khi base là con trỏ. Nay const
  đi xuyên cast/deref/index (field con trỏ mutable `int32*` vẫn được nhận) → từ chối
  `cannot return a mutable reference to a const value`. Fixture `z27_const_ptr_deref_ret_err.vyn`.
- **`Z2.7`: chuỗi con trỏ/độ sâu cast–ternary bị cắt** (`ptr_origins_l`/`place_origins_l`/
  `ptr_const_l` depth 256; `expr_const_l`/`ptr_const_l` + HIR `hir_expr_const`/`hir_ptr_const`
  depth 128): chuỗi 66 con trỏ trước đây vượt giới hạn 64 nên `int32& b = *p65;` không truy
  về `x` (lọt second mutable reference); cast lồng 33 lớp / ternary 34 lớp vượt giới hạn 32
  nên lọt const-drop. Nay đều bị từ chối. Fixture `z27_call_alias_ptr_chain_err.vyn`,
  `z27_const_depth_ret_err.vyn`, `z27_const_depth_bind_err.vyn`.
- **`Z2.8`: con trỏ đôi và root con trỏ chuẩn hoá lọt** (`selfhost/mir/mir_builder.vyn`,
  `path_add_canon_roots_l`/`check_call_borrow_roots_l`/`bind_ref_source_l`): place qua
  `**pp` trước đây không quy về root biến được trỏ nên `g(x, **pp)`, `int32& b = **pp` và
  `(*pp)->m(s)` lọt. Nay mọi path cộng thêm root chuẩn hoá (strict khi `ik == 8 || ik == 19 ||
  place_is_ptr_deref_l`), `st_decl` dùng `bind_ref_source_l` cho cả 3 nhánh → báo
  `cannot pass 'x' as multiple references...`, `cannot create a second mutable reference to 'x'`,
  `cannot pass 'p' as multiple references...`. Fixture `z28_double_ptr_alias_err.vyn`.
- **`Z2.8`: tham chiếu đa origin không nhả hết origin** (`release_early`): `int32& b = *p`
  với `p = c ? &x : &y` chỉ nhả một origin nên `int32& ax = x` / `int32& ay = y` sau đó bị
  từ chối nhầm (3 FP phụ). Nay nhả cả nhóm liền kề cùng `ref_var`. Fixture
  `z28_recv_ptr_param_ok.vyn`.
- **`Z2.8`: origin base offset, receiver ternary và const qua place ternary**
  (`origins_var_l`/`origins_into` base offset + mode 1 deref `*`; `mconst_c =
  expr_const_l(mi_c, 0)`): receiver `pp->mc(c ? s : t)` và `gc(b, x)`/`gc(b, y)` với
  `const int32& b = *p` (p ternary) trước đây lọt. Nay bị từ chối (`cannot pass 's'/'y' as
  multiple references...`). Fixture `z28_double_ptr_alias_err.vyn`, `z28_ternary_wide_err.vyn`.
- **`Z2.8`: `p[0]` khác path với `*p`/`p->m`/`(*p).m`** (`place_path_l` kind 12 bỏ
  index step khi `bk == 0 && bi == 0`): `gp(p[0], s.x)`, `gp(p[0], p->x)`,
  `g((*p).x, p[0].x)` trước đây lọt. Nay bị từ chối `cannot pass 's'/'p' as multiple
  references...`. Fixture `z28_ternary_wide_err.vyn`.
- **`Z2.8`: ternary 17 root bị cắt + layout path mới** (`path_overlap_l` + layout roots
  `p[0]/p[1+2i]`, steps `p[129]/p[130+2i]`, overflow `p[386]`; root dedup cap 64, step
  cap 128, overflow conservative): `g(*p, x17)` với ternary 17 root trước đây lọt. Nay bị từ
  chối. Fixture `z28_ternary_wide_err.vyn`.
- **`Z2.8`: chuỗi 65 cast trả local lọt** (`check_return` guard 4096 thay vì 64;
  `synth_ret_danger` loop guard 4096; `place_is_ptr_deref_l`/`place_root_var_core` guard
  1024): `return (int32&)...(int32&)x` 65 lớp trước đây lọt dangling. Nay báo `returning a
  reference to a local variable (dangling reference)`. Fixture `z28_ret_local_casts_err.vyn`.
- **`Z2.8`: const pointee xuyên cast/số học con trỏ lọt** (`ptr_const_l`/`expr_const_l`
  viết lại thành vòng lặp dùng `cs_pstk_`/`cs_stk_` 1024*8, guard 100000, tràn stack trả
  true; binary `+`/`-` unwrap toán hạng có `ptr_depth > 0`; HIR `hir_ptr_const`/
  `hir_expr_const` vòng lặp dùng `he_stk_`/`hp_stk_`): `set(*(int32*)s.p)`,
  `set(((int32*)s.p)[0])`, `set(((Q*)t.q)->x)` và `return *((int32*)s.p + 1)` trước đây lọt const. Nay bị
  từ chối (`cannot bind a mutable reference to a const value` / `cannot return a mutable
  reference to a const value`); chuỗi cast/ternary sâu trên tham chiếu mutable vẫn được nhận.
  Fixture `z28_const_ptr_bind_err.vyn`, `z28_const_ptr_arith_ret_err.vyn`,
  `z28_deep_const_mut_ok.vyn`.
- **`Z2.8`: FP receiver tự truyền con trỏ của mình** (`ex_call` bỏ cặp receiver/tham số khi
  `d1 == 1 && expr_same(e1, e2, 0) && hp[pstart_c + pi2].type.ptr_depth > 0`): `pp->p(pp)`
  sau khi gán lại `pp = &t` và `h.p->p(h.p)` bị từ chối nhầm. Nay được nhận. Fixture
  `z28_recv_ptr_param_ok.vyn`.
- **`Z2.9`: `release_early` nhả nhầm tham chiếu shadow** (`selfhost/mir/mir_builder.vyn`,
  `release_early` dừng ở scope hiện tại thay vì quét ngược qua `ars_`): nhả inner `r` không
  còn nhả outer `r` cùng tên nên `x = 99` và `int32& s = x` sau block bị từ chối đúng
  (`cannot assign to 'x' — it is mutably borrowed`, `cannot create a second mutable
  reference to 'x' — only one mutable borrow at a time`). Fixture `z29_release_shadow_err.vyn`.
- **`Z2.9`: `skip_pair` bỏ kiểm alias cho field tự trỏ** (`ex_call` chỉ bỏ cặp receiver/tham
  số khi receiver là con trỏ không chứa tham số): `s.self->p(s.self)` với `s.self = &s` bị
  từ chối `cannot pass 's' as multiple references when at least one is mutable`.
  Fixture `z29_self_ref_field_err.vyn`.
- **`Z2.9`: overflow 65 root ternary bị cắt im lặng** (`origins_add_l` bật cờ overflow
  `p[386]` khi tràn cap 64 root thay vì bỏ qua): `q = c ? p : &x65` với 64 root trước đây
  lọt, nay báo `cannot pass 'x1' as multiple references when at least one is mutable`.
  Fixture `z29_ternary_65_err.vyn`.
- **`Z2.9`: reborrow const shadow lồng nhau bùng nổ O(4^N)** (`bind_ref_source_l` và helper
  đa origin chỉ khớp binding trong cùng scope): `const int32& r = r;` lồng 16 lớp chạy tuyến
  tính thay vì treo/OOM. Fixture `z29_reborrow_shadow_const_ok.vyn`.
- **`Z2.9`: false positive tham chiếu bị shadow** (`path_add_canon_roots_l`,
  `check_call_borrow_roots_l`, `bind_ref_source_l` dừng ở binding innermost):
  `reborrow_shadow` / `call_shadow` với inner `r` che outer `r` (y tách biệt x) được nhận
  lại. Fixture `z29_shadowed_ref_ok.vyn`.
- **`Z2.9`: số học con trỏ `+`/`-` xóa alias** (`origins_into`/`place_root_var_core` unwrap
  binary `+`/`-`): `g(x, *(p + 0))`, `g(*(p + 0), *(p + 0))` và `int32& b = *(p + 0)` bị từ
  chối (`cannot pass 'x' as multiple references...`, `cannot create a second mutable
  reference to 'x'...`). Fixture `z29_ptr_arith_alias_err.vyn`.
- **`Z2.9`: const pointee mất qua deref/index sau cast** (`ptr_const_l`/`expr_const_l` + HIR
  `hir_ptr_const`/`hir_expr_const` unwrap deref/index): `*(int32**)pp` và `((int32**)pp)[0]`
  giữ const trong trả về (`cannot return a mutable reference to a const value`, HIR+MIR) và
  đối số call (`cannot bind a mutable reference to a const value`, MIR). Fixture
  `z29_const_cast_return_err.vyn`, `z29_const_cast_call_err.vyn`.
- **`Z2.9`: gán lại con trỏ không cập nhật origin** (`origins_var_l` + `var_orig_` theo dõi
  store qua `*pp = &y` lẫn `p = &y`): `g(y, *p)` sau `*pp = &y`/`p = &y` và `int32& b = *p`
  sau `*pp = &y` bị từ chối. Fixture `z29_indirect_ptr_reassign_err.vyn`.
- **`Z2.9`: `this` không phải origin borrow** (`origins_into`/`place_root_var_core` thêm
  `this`; `st_decl`/`this_name_` theo dõi binding): `int32& a = this.x; int32& b = this.x`,
  `this.x = 99`, `this.m(a)` và `S& r1 = this; S& r2 = this` bị từ chối đúng (second mutable
  reference / assign while borrowed / pass by mutable reference). Fixture
  `z29_this_borrow_err.vyn`.
- **`Z2.9`: compound assignment và `++`/`--` thiếu kiểm** (HIR `build_assign` nhánh
  compound + `build_unary` kiểm const; MIR `ex_unary` dùng `place_root_var`, `ex_assign`
  chỉ set `in_assign_lhs_` cho `=` thuần, `st_exprstmt` kiểm UAM cho compound): `x += 1`/
  `++x` trên const hoặc moved-out bị từ chối, `++s.x` trên member đang bị borrow báo
  `cannot assign to 's' — it is mutably borrowed`. Fixture `z29_const_compound_err.vyn`,
  `z29_inc_borrowed_member_err.vyn`.
- **`Z2.9`: trả literal/temp và local qua con trỏ lọt dangling** (`synth_ret_danger`/
  `check_return` xử lý literal, binary, call by-value, ternary không ref; `st_exprstmt` cập
  nhật lifetime cho member/deref/ternary LHS): `return 1`, `return c ? make_int() : p` báo
  `returning a reference to a temporary value (dangling reference)`; `*pp = &x; return *p` và
  `s.p = &x; return s.p[0]` báo `returning a reference to a local variable (dangling
  reference)`. Fixture `z29_ret_temp_indirect_err.vyn`.
- **`Z2.5`: const-drop khi trả tham chiếu** (`selfhost/hir/hir_builder.vyn`,
  `hir_expr_const` + `build_return`; `selfhost/mir/mir_builder.vyn`, `expr_const_l` +
  `check_return`): trả place/value const dưới dạng `T&` (`int32& f(const int32& p) { return
  p; }`, `int32& f(const P& p) { return p.x; }`) trước đây exit 0 ở HIR/MIR/LLVM → từ chối
  `cannot return a mutable reference to a const value` ở cả HIR + MIR; bóc cast/ternary/
  member/index, dừng đệ quy khi base có `ptr_depth > 0` (fix review: `s.p[0]`/`s.q->v` trên
  struct const không còn bị coi là const; `const Q* p` → `p->v` vẫn reject); trong
  `unverified` HIR bỏ kiểm như MIR (`unverified_depth_ == 0`). Fixture
  `selfhost/z2/z25_const_return_err.vyn`, `z25_const_return_ok.vyn`,
  `z25_const_ptr_deref_ok.vyn`, `z25_unverified_const_return_ok.vyn`; corpus
  `z25_audit_round2.vyn`.
- **`Z2.5`: alias cha/con tại call site** (`mir_builder.vyn`, `place_contains_l` +
  `place_overlap_l`): `g(p, p.x)`, `g(p.x, p)`, `p.m(p.x)`, `g(p.q, p.q.z)` lọt vì
  `place_same` so khớp đúng kind → phát hiện overlap parent/child khi ít nhất một bên
  mutable (`cannot pass 'p' as multiple references...`), kể cả trong `unsafe`; member anh
  em `g(p.x, p.y)` vẫn nhận. Fixture `z25_parent_child_alias_err.vyn`,
  `z25_distinct_places_ok.vyn`.
- **`Z2.5`: deref con trỏ thô + probe `&x`** (`mir_builder.vyn`, `ptr_origin_root_l` +
  `place_root_var_origin`/`place_root_var_core`; `check_borrow_probe` + tham số `keep` của
  `check_borrow_p`): `int32& a = x; unsafe { int32* p = &x; int32& b = *p; }` lọt B1 vì
  `place_root_var` dừng ở biến con trỏ, còn probe `&x` lại rò borrow node → truy pointee gốc
  và strict-check mọi borrow sống (`second mutable reference to 'x'`); `&x` probe không tạo
  node/không in trace nên `int32* p = &y; int32& b = *p; b = 3;`, `const int32& b = *p;`,
  `set(*p)` hợp lệ; `*p = 2` vẫn qua nhánh gán `place_root_var` không-origin. Fix review:
  `fn_inst_start_` giới hạn quét trong function hiện tại + so binding id (`MExpr.b`) + store
  chỉ sau `init_pos` (biến cùng tên `p` ở function/block trước không che alias);
  `place_root_var_core` resolve thêm `p[0]`/`p->x`, ternary `c ? p : q`, chuỗi tới 64 con
  trỏ; `place_is_ptr_deref_l` cho `st_decl` dùng `check_bind_strict_l`. Fixture
  `z25_deref_ref_alias_err.vyn`, `z25_deref_probe_ok.vyn`,
  `z25_ptr_deref_scope_alias_err.vyn`, `z25_ptr_place_alias_err.vyn`,
  `z25_ptr_chain_alias_err.vyn`.
- **`Z2.5`: `this` và receiver qua con trỏ** (`mir_builder.vyn`, `check_call_alias_l` +
  `ex_call`): receiver fallback tên `'this'` khi `name_l == 0` và unwrap `pp->m` về base
  pointer cho tham số `this` → `this.m(this.x)`, `g(this.x, this.x)`, `pp->m(pp->x)` bị từ
  chối `cannot pass 'this'/'pp' as multiple references...`. Fixture
  `z25_this_place_alias_err.vyn`, `z25_ptr_receiver_alias_err.vyn`.
- **`Z2.5`: cast trong ternary trả về** (`synth_ret_danger`/`check_return`): `return c ?
  (int32&)x : y;` với `x` local lọt MIR rồi `--llvm` mới báo `expression is not assignable`
  và in `ret ptr null` → bóc cast trong ternary để từ chối ở MIR (dangling reference). Fixture
  `z25_ternary_cast_return_err.vyn`.
- **`Z2.5`: cast rvalue làm đối số** (`expr_is_rvalue_arg_l`): `(int32&)x` bị coi là place
  nên `set((int32&)x)`/`set((int32&)const_param)` lọt → coi cast tạo ref là rvalue/không phải
  place, từ chối `cannot bind a temporary value to a non-const reference`. Fixture
  `z25_rvalue_cast_arg_err.vyn`.
- **`Z2.5`: const sau cast ở binding** (`st_decl` + `expr_const_l`): `const int32 x = 1;
  unsafe { int32& r = (int32&)x; }` lọt MIR → kiểm const sau khi bóc cast/ternary/member, từ
  chối `cannot bind a mutable reference to a const value`. Fixture
  `z25_const_cast_bind_err.vyn`.

- **`I9-fix`: bind tham chiếu vào member bị từ chối nhầm / vào ternary lọt lưới**
  (`selfhost/mir/mir_builder.vyn`, `check_ref_binding`): danh sách kind kiểm tra "place hợp
  lệ" ghi nhầm `10` (Ternary) thay vì `13` (Member), nên `int32& a = s.x;` bị báo
  `binding a reference to a temporary value` còn `int32& r = c ? x : y;` lại lọt. Sửa thành
  `6 || 7 || 12 || 13` (IdentRef, This, Index, Member): member bind chạy đúng, ternary bị từ
  chối đúng `4:5: binding a reference to a temporary value (dangling reference)`. Fixture
  `mir/lifetime/i9fix_member_ref_bind.vyn` (dương, có borrow check cho member place).
- **`I9-fix`: trả tham chiếu tới member/phần tử của local hoặc tham số by-value**
  (`mir_builder.vyn`, `is_byval_param` mới + `check_return`): trước đây chỉ chặn `return x;`
  trên biến local; `return s.x;`, `return a[0];` và `return x;` với `int32 x` by-value đều
  lọt (trả con trỏ vào frame đã chết). Nay `check_return` đi ngược chuỗi base (Index/Member)
  tới root IdentRef cho `T&` (`isref != 0`) và áp luật local/by-value param như bare
  identifier; pointer thô (`char* msg() { return d.msg; }`) không bị ảnh hưởng (điều kiện
  `isref != 0`). Fixture `mir/lifetime/i9fix_lifetime_gaps.vyn` (`7:5`, `4:5`, `2:5`
  `returning a reference to a local variable (dangling reference)`).
- **`I9-fix`: `move(x)` khi `x` đang bị borrow** (`mir_builder.vyn`, `ex_call` nhánh move
  bare ident): trước đây `move(x)` bỏ qua borrow guard nên tham chiếu sống trỏ vào biến đã
  move. Nay gọi `check_assign_borrow` trước `mark_moved_out`: `4:9: cannot assign to 'x' —
  it is immutably borrowed`. Fixture `mir/lifetime/i9fix_lifetime_gaps.vyn`.
- **`I9-fix`: hai tham chiếu tới cùng phần tử/member lọt borrow check**
  (`mir_builder.vyn`, `st_decl` nhánh `ik == 12 || ik == 13`): `int32& p = a[0]; int32& q =
  a[0];` (hoặc `s.x`/`s.y`) trước đây không đi qua borrow graph. Nay đi ngược base tới root
  IdentRef rồi dùng `find_active_ref_l`/`reborrow_into_l`/`check_borrow_l`/`register_borrower_l`
  như nhánh ident: `4:5: cannot create a second mutable reference to 'a' — only one mutable
  borrow at a time`; `const int32& first = cv[0]` (shared) vẫn hợp lệ. Fixture
  `mir/lifetime/i9fix_lifetime_gaps.vyn`.
- **`Z2.1`: local che tham số reference vẫn trả con trỏ stack** (`mir_builder.vyn`,
  `check_return`): điều kiện cũ `loc && !par` bỏ qua local khi có tham số trùng tên, nên
  `int32& f(int32& x) { { int32 x = 1; return x; } }` lọt. Nay local được phân loại trước
  tham số; local ref gắn storage ngoài frame (`sc_ext_`) được phép escape, còn lại báo
  `returning a reference to a local variable (dangling reference)`.
- **`Z2.1`: member/phần tử của lời gọi tạm lọt** (`check_ref_binding` + `check_return`):
  `int32& r = make().x;` và `return make().x;` trước đây exit 0 (con trỏ vào frame tạm). Nay
  `place_is_temp` loại member/index có root là call trả by-value/giá trị khỏi danh sách
  place (`binding a reference to a temporary value (dangling reference)`), và `check_return`
  tổng hợp lifetime kind 5 cho chain root call by-value/temporary
  (`returning a reference to a temporary value (dangling reference)`).
- **`Z2.1`: FP `return s.p[0]` qua field con trỏ của struct by-value**
  (`place_is_external`/`synth_ret_danger`): walk Index/Member dừng ở base có `ptr_depth > 0`
  (pointee nằm ngoài frame) — `s.p[0]`/`copy.p[0]` được nhận lại.
- **`Z2.1`: FP trả tham số reference qua biến local reference**
  (`st_decl` + `mark_local_ext`): `int32& r = x;` với `x` là tham số ref ghi `sc_ext_`;
  `return r;` được nhận (đồng nhất với `return x;`), còn `int32& r = p.x;` với `p` local vẫn
  bị từ chối.
- **`Z2.1`: ternary trả local/tham số by-value lọt tới LLVM** (`synth_ret_danger` nhánh
  MIR kind 10, đệ quy từng nhánh với chain): `return c ? x : y;` với local `x` (hoặc
  `c ? p.x : y`, `c ? v : y` tham số by-value) bị từ chối ngay ở MIR thay vì lỗi
  `expression is not assignable` muộn.
- **Không sửa trong 0.7.5** (ghi `Y1` ở `PLAN.md` §6): các gap `Z2` còn lại (`g01`/`g02`/
  `g04`–`g07`, `t05`/`t07`, `g03` đóng ở `Z2.3`) và vị trí EOF `0:0` (parser, ngoài chủ đề an
  toàn bộ nhớ / cần quyết định semantics; `p02_unclosed_brace/hir` ghi `gap` `exit=1` từ `Z2.4`).

- **`Z2.2`: gán member/phần tử của biến đang bị borrow lọt** (`selfhost/mir/mir_builder.vyn`,
  `ex_assign`): trước đây chỉ kiểm root khi LHS là bare ident; `p.x = 2;`/`a[0] = 2;`/
  `p.x += 1;` trong lúc `p`/`a` đang bị borrow lọt. Nay `ex_assign` đi theo
  `place_root_var(li)` rồi gọi `check_assign_borrow`: `cannot assign to 'p' — it is mutably
  borrowed`.
- **`Z2.2`: alias qua tham số lời gọi lọt + method mutate biến bị borrow lọt**
  (`mir_builder.vyn`, `ex_call` + `check_call_borrow_l`/`check_call_alias_l`/`place_same`/
  `canon_root_l`/`expr_same`/`expr_is_active_ref_l`): call site kiểm từng tham số ref (trừ
  active reference = reborrow) và từng cặp tham số ref có một bên mutable. `g(x, x)`,
  `g(a[0], a[0])`, `g(p.x, p.x)` → `cannot pass 'x' as multiple references when at least one
  is mutable`; `get(x)` khi `x` đang bị borrow → `cannot pass 'x' by mutable reference — it
  is already borrowed mutably`; method non-const (`p.bump()` khi `p` đang bị borrow) cũng bị
  chặn qua `this`. Check chạy cả trong `unsafe`; `unverified` chỉ báo audit B1.
- **`Z2.2`: cast/deref trong `unsafe` rửa alias; `&x` vào `int32*&`**
  (`mir_builder.vyn`, `check_return`/`check_ref_binding`/`st_decl`/`place_is_temp` +
  `check_bind_strict_l`): `check_return` chỉ bóc cast kind 19 khi `isref != 0`;
  `check_ref_binding` chỉ nhận place (ident/this/member/index/deref/call trả ref/cast của
  place) nên `&x` gán vào `int32*&` bị từ chối; `st_decl` nhánh `ik == 8 || 12 || 13 || 19`
  dùng `place_root_var` và `check_bind_strict_l` cho ik 8/19: `int32& b = (int32&)x;` và
  `int32& b = *p;` kiểm chặt với mọi borrow sống (kể cả scope ngoài), không lọt trong `unsafe`.
- **`Z2.2`: `move` do người dùng định nghĩa bị coi là builtin** (`selfhost/hir/hir_builder.vyn`
  ~8124 + `mir_builder.vyn` `ex_call` nhánh move): HIR chỉ coi `move(...)` là builtin khi
  `count_fns("move") == 0 && find_template("move") < 0`; MIR `is_move` kiểm
  `find_hfn_l(sval_l, an, argstart) < 0`. `void move(int32 a) {}` do người dùng định nghĩa giờ được gọi
  như hàm thường (`34_fn_user_defined_move.vyn` exit 0 cả `--hir`/`--mir`;
  `hir/move/30_builtin_beats_user_function.vyn` đổi kỳ vọng sang user-defined thắng).
- **`Z2.2`: `move(r)` trên tham chiếu tiêu thụ nhầm `x`** (`mir_builder.vyn`): builtin
  `move` trên biến tham chiếu nay tiêu thụ **handle tham chiếu** `r` (`r` moved-out:
  `use of moved-out variable 'r'`), còn biến gốc `x` vẫn hợp lệ (`27_fn_move_ref_var.vyn`
  exit 0; `f19_move_ref_var_leaves_x_valid.vyn` bị từ chối đúng).
- **`Z2.3`: bind mutable reference vào const place lọt** (`selfhost/mir/mir_builder.vyn`,
  `st_decl` + `ex_call` + `check_const_bind_l`): `int32& r = x;` với `x` const local, phần tử
  mảng const, member const hoặc tham số `const T&`, và `set(c)` với `c` const local đều được
  nhận. Nay bị báo `cannot bind a mutable reference to a const value` tại dòng bind/call;
  trong `unverified` ghi audit B1 `mutable reference bound to a const value`.
- **`Z2.3`: tham số `T&` non-const nhận rvalue lọt** (`mir_builder.vyn`, `ex_call` +
  `expr_is_rvalue_arg_l`/`check_rvalue_ref_l`): `set(1)`, `take(make_p().x)`, `p.bump_by(1)`,
  `int32& r = get(1);` (manifest `g03`) được nhận. Nay báo `cannot bind a temporary value to a
  non-const reference`; receiver `this` của method được miễn luật rvalue (`make_p().bump()` và
  `make_p().peek()` vẫn hợp lệ) nhưng vẫn kiểm const; `const int32&` vẫn nhận const place và rvalue.
- **`Z2.3`: overload const/ref chọn sai ở MIR** (`mir_builder.vyn`, `rank_hfn_call_l` +
  `find_hfn_l(name, an, argstart)`): trước đây `find_hfn_l` lấy ứng viên cùng tên+arity đầu
  tiên nên cặp `f(int32&)`/`f(const int32&)` bị chọn nhầm gây false positive. Nay xếp hạng
  ứng viên theo const/ref/ptr/array/base giống HIR `rank_overload` (hòa điểm: ứng viên đầu thắng).
- **Không sửa trong 0.7.5** (ghi `Y1` ở `PLAN.md` §6): Low14 whole-root borrowing (từ chối
  nhầm hai borrow tới field/phần tử rời nhau của cùng biến), Low15 HIR abort che chẩn đoán
  borrow của MIR.
- **`Z2.4`: `z2_audit.ps1` bỏ lọt trùng/`file` chẩn đoán/warning/dòng lỗi lạ và assertion `ok` lỏng**
  (`selfhost/z2_audit.ps1`, `selfhost/z2/manifest.txt`): thêm kiểm trùng `id`/`(file, mode)`;
  `expect=err` so `file` trong chẩn đoán với đúng fixture của dòng, fail khi có warning hoặc
  dòng lỗi/crash không khớp `file:line:col: error: msg` (mode `c`: mọi dòng non-diagnostic;
  `hir`/`mir`/`llvm`: cho phép dump in trước lỗi); `expect_detail` tách bằng `;;` thay `||`;
  mode `c` yêu cầu object non-empty khi `ok` và không tạo object khi `err`; 31 dòng `ok`
  hir/mir/llvm pin toàn bộ output (`\A...\z`).
- **`Z2.4`: phân loại manifest sai + tài liệu lệch** (Low16/Low17): id `a04/llvm`/`b09/llvm`/
  `n01/llvm` đổi thành `a04_raw_ops_unsafe_ok/llvm`/`b09_member_ref_bind_ok/llvm`/
  `n01_bounds_unsafe_llvm_ok/llvm`; `p02_unclosed_brace/hir` chuyển `err` → `gap` `exit=1`
  (Y1 EOF 0:0); note `c03`/`c04` ghi đúng nguyên nhân builtin `move` chỉ nhận identifier →
  `undeclared identifier 'move'`; bỏ dòng `- **Tài liệu**:` trùng trong `CHANGELOG.md` (I7) +
  sửa backtick lỗi ở gate `Z2.2`; `spec/ownership.md` §3.5 nêu `I9-fix` tham số by-value root
  IdentRef đi nhánh `ek == 6` và ghi FP `s.p[0]` nhận nhờ dừng chuỗi khi base `ptr_depth > 0`.

### Phát hành, seed & bump

- **Bump `0.7.5`**: `selfhost/app/buildinfo.vyn:19`, default `-Version` ở
  `selfhost/build.ps1:52` và `selfhost/build.sh:71` (kèm comment/usage).
- **Seed mới** (dựng từ cây 0.7.5 trên commit `ed9a74d`, stage0 = stage1 Z2.9):
  Win64 `selfhost/bootstrap/vyn-stage0.exe` SHA
  `0330376BF861682DD995956238546813361F05F8E0A76FA86E30391D16839822`
  (38 970 880 B); Linux `selfhost/bootstrap/linux/vyn-stage0` SHA
  `809F673F66EADED6E0BFFB351E51D7985A7EF2D1F529A90B434A430D19DC4D63`
  (1 439 512 B); cập nhật hai file `.sha256` và `selfhost/bootstrap/README.md`.
  Cả hai seed báo `vyn 0.7.5 (ed9a74d5dfb2)`.
- **Cổng 0.7.5** (cây bump trên seed mới):
  - Win64 `build.ps1 -SelfLink -Golden`: bootstrap PASS, stage1 == stage2 ==
    self-link `0330376B…`, golden **1 211 fixture / 14 327 check / 0 lỗi**.
  - Linux `build.sh --self-link --golden`: bootstrap PASS, stage1 == stage2 ==
    self-link `809F673F…`, golden **1 227 fixture / 14 509 check / 0 lỗi**.
  - `check_repro.ps1` **REPRO PASS** (91 artifact: 46 object + 42 `.vym` + 3
    executable, stage 1 SHA `0330376B…`); `i11_binding` **PASS** 4 toolchain
    (win64-clang++, win64-msvc, linux-clang++, linux-g++); `o6a_abi` **87/87**;
    `o6a_interop` **13/13**; `o6b_m1` **PASS** (`constants=40 structs=11
    triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok`); `o6b_m3`
    **PASS** (`layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
    interop_lines=20`).
  - `i8_provenance.ps1` **PASS** (`dataflow_notes=2 summary_notes=1
    lint_warnings=2`); `o4_provenance.ps1` **PASS** (`discard_lines=2
    chain='b <- a <- r' expr=1 drop_exit=1`); `o2_accounting.ps1` **PASS**
    (`files=53 borrow_lines=280 scope_lines=90`); `audit_unsafe.ps1`
    `sites=806 files=1227 failed=444 diagnostics=444 errors=0 crashed=0 A=783
    B1=23 B2=0 C1=0 C2=0`; `o0_audit.ps1 -Check` **CHECK OK** (blocks 2 309 /
    selfhost 2 233 + std 76, logical 53 029, unsafe_lines 21 965,
    unverified_lines 1 072, coverage 58,58 %, không cần rebaseline);
    `z2_audit.ps1` **202 dòng / 193 pass / 0 fail / 9 gap**.
- **Tài liệu**: `PLAN.md` (rev 25, bảng 0.7.5 ✅, gate G1/G1b/G3/G6/G6b),
  `README.md`, `selfhost/bootstrap/README.md`, `spec/ownership.md` (header),
  `CHANGELOG.md`, `selfhost/I_NOTES.md`.
- **Không đổi**: tag `0.7.4` = `1531aad`, `0.7.3` = `009079a`, `0.7.2` (deref
  `721b150`), `0.7.1` = `92cbc01`, `0.7.0` = `3cb3c78` giữ nguyên; không đổi
  parser/ABI/layout; golden giữ nguyên so với Z2.9 (chỉ bump version/seed).

## 0.7.6 — 2027-01-01 (tag `0.7.6`)

**Hướng B — LLVM nhúng**: `W1` static LLVM cho bản Linux release (Win64 đã
static), kèm `W1-fix`. Không đổi ngôn ngữ, parser/HIR/MIR/ABI/layout, ngữ
nghĩa hay `rt.*`; golden Win64/Linux giữ nguyên; chỉ đổi cách link/đóng gói
bản Linux và bump version/seed.


### Changed

#### Bản Linux release link static LLVM; `--llvm-shared` cho distro (`W1`)

- **Cũ** (0.7.0–0.7.5 trên Linux): `selfhost/build.sh` và self-link của driver
  (`collect_self_link()` trong `selfhost/codegen/codegen.vyn`) link động
  `libLLVM.so.21.1` kèm `-Wl,-rpath,<libdir>`; `ldd` của `vyn` Linux báo
  `libLLVM.so.21.1` (cùng `libz3.so.4`, `libxml2.so.2`), nên máy không có
  đúng LLVM 21 không chạy được (bản 0.7.5: `vyn` 1 439 512 B, tar.gz
  666 149 B). Win64 vẫn link static LLVM (38 970 880 B) như cũ.
- **Mới** (0.7.6/W1): mặc định Linux link **archive LLVM tĩnh**
  (`llvm-config --link-static --libs x86 passes` + `--link-static
  --system-libs`) cho cả harness `selfhost/build.sh` lẫn self-link của driver;
  thêm `-Wl,--gc-sections -Wl,--as-needed -Wl,-s` (cùng thứ tự trong driver để
  stage 1 == stage 2 == self-link). `ldd` chỉ còn `libm.so.6`, `libz.so.1`,
  `libzstd.so.1`, `libstdc++.so.6`, `libgcc_s.so.1`, `libc.so.6`,
  `ld-linux-x86-64.so.2` — **không còn `libLLVM.so*`** (cũng không kéo
  `libz3`/`libxml2`, nhờ `--as-needed`).
  - **Giữ nhánh shared cho distro**: `selfhost/build.sh --llvm-shared` dùng
    `--link-shared`, thêm `-Wl,-rpath,<libdir>` khi `--shared-mode` là
    `shared`, export `VYN_LLVM_SHARED=1`; driver đọc env này trong self-link
    để chọn đúng nhánh. Nhánh shared vẫn PASS bootstrap + self-link
    (stage1 == stage2 == self-link `9D92041E…`, 1 329 840 B, `ldd` có
    `libLLVM.so.21.1`).
  - **Không dùng LLVM bitcode LTO**: `/opt/llvm-21.1.6-clean` là archive
    bitcode, GNU ld báo `file format not recognized`; dùng archive ELF tĩnh
    của LLVM 21.1.8 Debian (`/usr/lib/llvm-21`) + `zlib1g-dev`,
    `libzstd-dev`.
  - **Kích thước Linux x64 (cùng objects)**: shared 0.7.5 `1 439 512 B`;
    static trước strip/gc `62 567 000 B` (`--gc-sections --as-needed`,
    không `-s`); static release sau `--gc-sections --as-needed -s`
    `42 903 808 B` (−19 663 192 B so với static chưa strip).
  - **Seed Linux refresh**: `selfhost/bootstrap/linux/vyn-stage0`
    `CE44E141FAB9795E342FA10A17F74F12635C1F067CBF7A5B30CBC633FBB8C49E`
    (42 903 808 B, `vyn 0.7.6 (14db72ed5efc)`), `.sha256` +
    `selfhost/bootstrap/README.md` cập nhật. Seed Win64 giữ nguyên (0.7.5).
  - **License**: thêm `LICENSE-LLVM.txt` (Apache-2.0 with LLVM Exceptions, từ
    `llvm-project` nhánh `release/21.x`) vào repo và gói phát hành Linux/Win64
    khi nhúng LLVM tĩnh; `PACKAGE.txt` liệt kê file này.
  - **`update_golden`**: `update_golden.ps1`/`update_golden.sh` nhận thêm
    `W<n>`, `B<n>` và hậu tố `-fix` (ví dụ `W1`, `W1-fix`, `B0`).
- **Không breaking ngôn ngữ**: không đổi parser/HIR/MIR/ABI/layout/ngữ
  nghĩa/`rt.*`; golden Win64/Linux giữ nguyên. Golden Win64 **1 211 fixture /
  14 327 check / 0 lỗi**, Linux **1 227 / 14 509 / 0**. Người dùng Linux chỉ
  cần linker/CRT hệ thống (`clang++`/`VYN_LINKER`) như trước, không cần
  LLVM; distro packaging có thể build lại với `--llvm-shared`.
- **Fixture / golden**: không thêm/đổi fixture; golden Win64/Linux giữ kết quả.
- **Gate**: Linux `build.sh --self-link --golden` (static) **BOOTSTRAP PASS**
  (stage1 == stage2 == self-link `CE44E141…`), golden Linux **1 227 / 14 509 /
  0**, gói tar.gz chạy độc lập (biên dịch + chạy hello); Win64
  `build.ps1 -SelfLink -Golden` **BOOTSTRAP PASS** (stage1 == stage2 ==
  self-link `660C3514…`, 38 970 880 B), golden Win64 **1 211 / 14 327 / 0**;
  `o6a_abi` **87/87**, `o6a_interop` **13/13**, `o6b_m1`/`o6b_m3` **PASS**,
  `i11_binding` **PASS 4 toolchain**; `check_repro.ps1` **REPRO PASS**
  (91 artifact: 46 object, 42 `.vym`, 3 executable; stage1 == stage2 ==
  self-link `72387915…` with `GitHash 0d2a010fc2c1`);
  gói Linux tar.gz ~17,6 MB
  (0.7.5 shared: 666 149 B), Win64 zip ~17,9 MB (0.7.5: 17 849 606 B).

### Fixed

#### `W1-fix` — so hash runtime trong `check_golden.sh` không phân biệt hoa/thường

- **Cũ** (từ O5.5): `check_golden.sh` in hoa hash `rt.o` (`have_rt`) nhưng so
  trực tiếp với `runtime_sha256` trong `manifest.txt`; manifest Linux ghi hash
  chữ thường (`1674ba5b…`) nên lần chạy nào cũng in
  `warning: runtime differs from the frozen one (… vs …)` dù `rt.o` đúng.
- **Mới**: đưa giá trị manifest về chữ hoa (`tr '[:lower:]' '[:upper:]'`) trước
  khi so; `check_golden.sh` hết cảnh báo giả, các check golden không đổi
  (`checks: 14509, failures: 0`).
- **Fixture / golden**: không đổi. `rt.o` và manifest giữ nguyên.

## 0.7.7 — 2027-01-01 (tag `0.7.7`)

### Changed

#### Driver ưu tiên `VYN_LINKER`/lld, link COFF/ELF trực tiếp (`W2`)

- **Cũ** (đến 0.7.6): `find_linker`/`link_text` chỉ dò `where clang++`/`command
  -v clang++`, nên mọi bản build cần `clang++` chỉ để link; `VYN_LINKER` phải
  là compiler driver; không có nhánh link trực tiếp bằng lld.
- **Mới** (0.7.7/W2):
  - **Thứ tự dò:** `VYN_LINKER` → `lld-link.exe` (Windows) / `ld.lld` (Linux)
    cạnh executable driver → `lld-link`/`ld.lld` (hoặc `ld.lld-<version>`) trên
    `PATH` — Linux chỉ nhận khi đủ CRT hệ thống (`crt1.o`/`crti.o`/`crtn.o`,
    `crtbegin.o`, `ld-linux-x86-64.so.2`) — → `clang++` → `clang` (Linux thêm
    `cc`/`gcc`).
  - **`lld-link` (COFF trực tiếp):** `/nologo /Brepro /subsystem:console
    /out:"<exe>" "<obj>" <hobjs> <mods> "<rt>" [extras] /defaultlib:libcmt
    /defaultlib:oldnames`; extras: đường dẫn giữ quote, `-Wl,/Brepro` bỏ (đã
    có), `-Wl,<rest>` → `<rest>`, `-l<name>` → `/defaultlib:<name>`.
  - **`ld.lld` (ELF trực tiếp):** `--hash-style=gnu --build-id --eh-frame-hdr
    -m elf_x86_64 -dynamic-linker "<dyn>" -no-pie -o "<exe>" "<crt1>"
    "<crti>" "<crtbegin>" -L<gcc_dir> -L<crt_dir> -L/usr/lib64 -L/lib
    -L/usr/lib "<obj>" <hobjs> <mods> "<rt>" [extras] -lm --as-needed
    -lstdc++ --no-as-needed -lgcc --as-needed -lgcc_s --no-as-needed -lc
    -lgcc "<crtend>" "<crtn>"`; extras: đường dẫn giữ quote, `-no-pie` bỏ,
    `-Wl,-rpath,<dir>` → `-rpath=<dir>` (quote), `-Wl,<rest>` → dấu `,`
    thành space, còn lại giữ.
  - **CRT Linux:** dò `/usr/lib/x86_64-linux-gnu`, `/lib/x86_64-linux-gnu`,
    `/usr/lib64`, `/lib64`, `/usr/lib`, `/lib`; `crtbegin.o`/`crtend.o` từ
    `gcc|cc|clang|clang++ -print-file-name=crtbegin.o` rồi fallback
    `/usr/lib/gcc/x86_64-linux-gnu/{22..10}/crtbegin.o`; dynamic linker
    `/lib64/ld-linux-x86-64.so.2` và các đường dẫn Debian/Ubuntu tương ứng.
    Thiếu CRT/dynamic linker → lỗi exit 2 gợi ý đặt `VYN_LINKER` là compiler
    driver.
  - **Header `import c`/`import cpp`:** khi link bằng lld trực tiếp, driver dò
    compiler riêng (`clang++`/`clang` trên Windows; `clang++`/`clang`/`g++`/
    `gcc` trên Linux); không có → lỗi exit 2 `cannot locate a C/C++ compiler
    (clang++/clang/gcc) to compile import c/cpp headers; set VYN_LINKER to a
    compiler driver or add clang++ to PATH`. Khi linker là compiler driver,
    hành vi giữ nguyên.
  - **Chẩn đoán:** thiếu linker báo `cannot locate a linker
    (lld-link/ld.lld/clang++); set VYN_LINKER or add one to PATH`;
    `linker_probe` thêm `2>nul`/`2>/dev/null` để không lọt `INFO: Could not
    find files`. `main.vyn` gọi `lk.set_argv0(argv0)` để tìm lld cạnh driver.
  - **Giới hạn (tài liệu ở `README.md`, `selfhost/bootstrap/README.md`):**
    static LLVM **không** bỏ yêu cầu linker/CRT hệ thống (Windows: MSVC
    CRT/SDK; Linux: libc/CRT + `ld-linux`). `lld-link.exe` 68 974 080 B
    (~69 MB) nên không đóng gói kèm; người dùng cài lld hoặc đặt `VYN_LINKER`
    trỏ lld/compiler driver sẵn có.
  - **Scripts/golden:** `check_golden.ps1/.sh`, `freeze_golden.ps1/.sh`,
    `update_golden.ps1/.sh` export `VYN_LINKER=<linker>`;
    `bootstrap_smoke.ps1`/`build_link_smoke.ps1` pin `VYN_LINKER=$clang`;
    `build.ps1` xuất `VYN_LINKER` sau khi xác định `$clang` (`W2-fix`) và
    truyền `clang++.exe` cho `-Golden`. Golden Win64/Linux giữ nguyên.
    Thêm `selfhost/check_linker.ps1`/`.sh` kiểm `VYN_LINKER` trỏ
    `lld-link`/`ld.lld` khi máy có lld (in `SKIP` nếu không).
- **Không breaking ngôn ngữ**: không đổi parser/HIR/MIR/ABI/layout/ngữ
  nghĩa/`rt.*`; không đổi `--llvm`/`-o .ll`; golden Win64 **1 211 fixture /
  14 327 check / 0 lỗi**, Linux **1 227 / 14 509 / 0**.
- **Fixture / golden**: không thêm/đổi fixture; golden Win64/Linux giữ kết quả.
- **Gate** (cây 0.7.7 trên seed mới): Win64 `build.ps1 -SelfLink -Golden`
  **BOOTSTRAP PASS** (stage1 == stage2 == self-link `C0136942…`, 38 979 072 B,
  `vyn 0.7.7 (7f987ac4e6cb)`), golden Win64 **1 211 fixture / 14 327 check /
  0 lỗi**; Linux `build.sh --llvm-root /usr/lib/llvm-21 --self-link --golden`
  **BOOTSTRAP PASS** (stage1 == stage2 == self-link `9379B0FD…`, 42 920 192 B),
  golden Linux **1 227 / 14 509 / 0**; `check_linker.ps1` **PASS 3/3**
  (`lld-link`), `check_linker.sh` **PASS 3/3** (`ld.lld`); `o6a_abi` **87/87**
  (`target=x86_64-pc-windows-msvc`), `o6a_interop` **13/13**, `o6b_m1` **PASS**
  (`constants=40 structs=11 triple=x86_64-unknown-linux-gnu elf=ok
  win64_default=ok`), `o6b_m3` **PASS** (`layout_constants=62 structs=29
  globals=61 thunks=3 mangle=17 interop_lines=20`), `i11_binding` **PASS 4
  toolchain** (win64-clang++, win64-msvc, linux-clang++, linux-g++),
  `check_repro.ps1` **REPRO PASS** (91 artifact: 46 object, 42 `.vym`,
  3 executable; stage1 == stage2 == self-link `C0136942…`, `GitHash
  7f987ac4e6cb`).

### Fixed

#### `W2-fix` — `build.ps1` gán `VYN_LINKER` sau khi đã xác định `$clang`

- **Cũ**: `selfhost/build.ps1` export `VYN_LINKER = $clang` khi `$clang` chưa
  được gán (dòng export đứng trước `$clang = Join-Path $LlvmRoot "bin\clang.exe"`),
  nên biến rỗng/không được đặt; driver phải tự dò `where clang++` (chỉ trùng
  với harness vì cùng nằm trên `PATH`). Không ảnh hưởng golden.
- **Mới**: chuyển export xuống sau khi `$clang` được gán (và kiểm tồn tại), để
  harness và driver dùng chung đúng một `clang.exe`; lệnh `-Golden` truyền
  `-Linker <llvm>/bin/clang++.exe` cho `check_golden.ps1` để tên linker trong
  chẩn đoán `link` giữ `clang++: error` như golden.
- **Fixture / golden**: không đổi.

### Phát hành, seed & bump

- **Bump `0.7.7`**: `selfhost/app/buildinfo.vyn:19`, default `-Version` ở
  `selfhost/build.ps1:52` và `selfhost/build.sh:79` (kèm comment/usage).
- **Seed mới** (dựng lại từ cây 0.7.7 trên commit `7f987ac`): Win64
  `selfhost/bootstrap/vyn-stage0.exe` SHA
  `C01369425B9053F620D6F40366E691C58CE56E9EBBD28F2C1DC6676C248FDA83`
  (38 979 072 B); Linux `selfhost/bootstrap/linux/vyn-stage0` SHA
  `9379B0FD8F3CF7810D5DA8045CA1E8EF99E87FCA11BB10DBA0D12377E2AE0247`
  (42 920 192 B); cập nhật hai file `.sha256` và `selfhost/bootstrap/README.md`.
  Cả hai seed báo `vyn 0.7.7 (7f987ac4e6cb)`.
- **Gói phát hành**: `vyn-0.7.7-linux-x64.tar.gz` (~17,7 MB) và
  `vyn-0.7.7-win64.zip` (~17,9 MB), mỗi gói 49 file kèm `LICENSE-LLVM.txt`
  và `PACKAGE.txt` cập nhật; kiểm tra compiler trong gói chạy độc lập (biên
  dịch + chạy hello), Linux `ldd` không có `libLLVM`/`libz3`/`libxml2`,
  biên dịch hello OK với cả linker mặc định (`ld.lld`) lẫn `VYN_LINKER`
  trỏ `ld.lld`; Win64 OK với mặc định và `VYN_LINKER=lld-link`.
- **Không đổi**: tag `0.7.6` = `cadfea3`, `0.7.5` = `3ac7a5f`,
  `0.7.4`, `0.7.3`, `0.7.2`, `0.7.1`, `0.7.0` giữ nguyên; không đổi
  parser/HIR/MIR/ABI/layout/ngôn ngữ/`rt.*`; golden giữ nguyên byte.
