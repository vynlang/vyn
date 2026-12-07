# H10 - Bug-compat & sửa sau self-host

> Kế hoạch đầy đủ: [PLAN.md](../../PLAN.md) mục **H10**; danh sách bug và
> bằng chứng: [ORACLE_BUGS.md](../ORACLE_BUGS.md).

## 0. Quy ước

- Mỗi mục `H10.x` = một nhóm bug cùng cơ chế. Code + `selfhost/golden/` +
  fixture hồi quy nằm trong **cùng commit**.
- Golden trước H10.0 do oracle sinh (`oracle`); từ H10.0 trở đi do
  `selfhost/update_golden.ps1` sinh và ghi `expected:H10.x`.
- Sau mỗi fix: F2 (stage1 == stage2) + self-link phải xanh; nếu mã self-host
  đang dựa vào quirk vừa sửa thì sửa mã self-host trong cùng mục.
- Gate mỗi mục: `build.ps1 -SelfLink -Golden` (golden đã cập nhật) +
  `check_repro.ps1` ở các mốc, CI dogfood xanh.
- Mỗi mục ghi vào file này theo mẫu dưới đây.

## 1. Mẫu ghi chú

```text
### H10.x - <tên ngắn>

- **Bug**: <ID> - <triệu chứng>
- **Sửa**: <file/hàm> - <cách sửa>
- **Fixture**: selfhost/corpus/<layer>/h10_<ID>_<tên>.vyn (+ file phụ)
- **Golden**: <record thêm/đổi/xoá, provenance expected:H10.x>
- **Gate**: F2 ..., self-link SHA ..., golden <n>/0, check_repro ...
- **Ghi chú**: <ảnh hưởng, ngoại lệ, việc còn lại>
```

### H10.0 - Công cụ golden hậu-oracle

- **Mục đích**: thay `freeze_golden.ps1` sau khi oracle bị xoá. Chạy driver
  self-host đã build (stage1) trên đúng `-Fixture`/`-Modes` được chọn và chỉ
  ghi lại các record thuộc phạm vi đó.
- **Cách dùng**:
  ```powershell
  pwsh -NoProfile -File selfhost/update_golden.ps1 -Driver <stage1>\vyn_selfhost.exe `
      -Reason H10.4 -Fixture "h10_C1_*" -IvmDir <std-vym>
  pwsh -NoProfile -File selfhost/update_golden.ps1 ... -Fixture 245_move_pointer.vyn -Modes llvm,link
  pwsh -NoProfile -File selfhost/update_golden.ps1 ... -Fixture "*" -Modes c
  pwsh -NoProfile -File selfhost/update_golden.ps1 ... -DryRun
  ```
- **Định dạng**: y hệt `freeze_golden.ps1` (`@@ <key> <nbytes> <exit>` + byte
  thô, CRLF→LF, `<OUT>`/`<RT>`/`<CLANG>`, bỏ ` -Wl,/Brepro`). Chỉ ghi các file
  thực sự đổi; record ngoài phạm vi giữ nguyên từng byte.
- **Provenance**: `manifest.txt` nhận thêm dòng
  `provenance=<fixture>|expected:H10.x` cho fixture vừa đổi; fixture không có
  dòng provenance vẫn là baseline `oracle`. `oracle_sha256` được giữ làm mốc
  lịch sử.
- **An toàn**: bắt buộc `-Reason H10.x`; fixture mới chỉ được thêm vào
  `corpus.txt` khi cập nhật đủ 10 mode; driver crash (exit âm) làm script dừng
  trước khi ghi; mọi output compiler nằm trong TEMP riêng.
- **Kiểm chứng (2026-11-22)**, stage1 dựng từ `56677e4`
  (SHA-256 `23F5BCF7…C48EA`, 27 138 560 B), golden thử nghiệm là bản copy trong
  TEMP:
  - `-DryRun` trên `01_return_const.vyn -Modes lex`: `no golden changes`,
    file golden không đổi;
  - thêm fixture tạm `zz_h10_tool_test.vyn` với đủ 10 mode: **+10 record**,
    `corpus.txt` +1, `manifest.txt` provenance `expected:H10.0`;
    `check_golden.ps1 -Filter zz_h10_tool_test.vyn` → **11 checks / 0
    failures**;
  - chạy lại cùng lệnh: `no golden changes` (idempotent);
  - sửa header exit của một record thành `1` rồi cập nhật `-Modes lex`:
    **~1 record**, sửa lại đúng; check xanh trở lại;
  - `-Modes link` trên `01_return_const.vyn` và trên fixture
    `138_new_struct_noparen.vyn` (nondet): `no golden changes`, không đụng
    `link/nondet.txt`;
  - fixture mới + `-Modes lex` bị từ chối đúng thông báo; `-Reason H9.9` bị
    từ chối;
  - golden thật trong repo không bị sửa (`git status` chỉ có script mới).

### H10.1 - `&<local struct>` và record sống qua call

- **Bug**: **B-C3** - `&<biến local kiểu struct>` làm oracle crash
  `0xC0000005`; bản port cũ báo lỗi `no matching operator '&'` vì
  `build_unary` coi mọi operand struct là cần `operator&` (7.4). **C19** -
  oracle làm hỏng khung stack khi một record local còn sống trong lúc gọi hàm
  trả record theo giá trị (`setDataLayout("")`), bug machine-code không lộ ở IR.
- **Sửa**:
  - `hir/hir_builder.vyn` `build_unary`: nhánh "struct operand cần operator
    overload" bỏ qua khi toán tử là `&` (`this.seq(a.sval, "&") == false`).
    `&` không nằm trong tập operator nạp chồng; nó đi tiếp xuống đường
    address-of bình thường và nhận địa chỉ local.
  - `codegen/codegen.vyn`: không đổi code. Đường emit hiện lấy data layout từ
    `TargetMachine` (`create_target_data_layout` + `set_module_data_layout`)
    **trước** `target_machine_emit_to_file`, nên pattern C19 không tái hiện.
    Fixture mới khoá hành vi này.
- **Fixture**:
  - `selfhost/corpus/codegen/h10_B-C3_addr_of_struct.vyn` - `S* p = &s`,
    ghi/đọc qua `p->x`; kỳ vọng exit `7`.
  - `selfhost/corpus/codegen/h10_C19_record_across_call.vyn` - ba record local
    (`keep`, `pad1..3`) còn sống qua `Pair got = make(7)`; kiểm tra cả record
    cũ lẫn record trả về; kỳ vọng exit `15`.
- **Golden**: thêm 2 fixture (10 mode mỗi fixture, 26 record; +2 `corpus.txt`)
  qua `update_golden.ps1 -Reason H10.1 -Fixture "h10_*"`; `manifest.txt`
  provenance `expected:H10.1`; `link/stdout.txt` của B-C3 không có output,
  C19 không có output (chỉ exit code).
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, self-link SHA
  `4892DB3E0D02150279B47D355BABECD4A81336FD342D98169F0BE0FDE593B021`
  (27 138 560 B), golden **12365 checks / 0 failures** (1054 fixture).
  `check_repro.ps1` → PASS. Trước khi freeze, driver stage1 chạy trực tiếp hai
  fixture: link 0, exit `7` và `15`.
- **Ghi chú**: đây là bug **loại B** (port không tái hiện oracle); sau H10.1
  port làm đúng thay vì báo lỗi, nên `ORACLE_BUGS.md` §3 cập nhật lại mô tả
  port. Không đổi hành vi của bất kỳ fixture cũ nào.

### H10.2 - RAII/Dtor: duplicate, return, jump, aggregate init

- **Bug**:
  - **H17**: `build_return` emit dtor cho mọi scope tới `dbase_` nhưng chỉ clear
    scope trong cùng; scope ngoài bị emit lần nữa ở cuối block → HIR có dtor
    trùng.
  - **H18**: lần `return` đầu clear danh sách dtor của scope, nên `return` thứ
    hai **cùng scope** không có dtor và không tạo temp `__ret`.
  - **C4**: `break`/`continue`/`nextcase` trong `if` lồng chỉ chạy dtor của
    scope trong cùng, bỏ qua local của loop body.
  - **H26**: aggregate init `T x = {...}` bypass ctor nhưng vẫn record dtor;
    port còn so sai kind (`17` = alignof thay vì `19` = init-list).
- **Sửa** (`hir/hir_builder.vyn`):
  - `build_return`: danh sách dtor là trạng thái **lexical**, không clear sau
    khi emit. Mỗi `return` tự emit dtor và tự tạo `__ret`; `build_compound`
    không emit dtor cuối block khi câu lệnh cuối cùng là terminator
    (`is_terminator`), nên không còn bản trùng của scope ngoài.
  - `wrap_scope_dtors` + `jump_target`: thêm hai stack `jscope_` (loop body) và
    `nscope_` (switch). `break` destroy tới construct sâu hơn trong hai;
    `continue` tới loop trong cùng; `nextcase` tới switch trong cùng (đi xuyên
    loop bên trong). Không truncate danh sách dtor, nên nhánh fall-through của
    cùng block vẫn còn dtor.
  - `build_decl`: nhận đúng `init-list` (`kind == 19`); khi aggregate đã bypass
    ctor, đặt `rec_dtor = 0` — không destroy object chưa được construct.
- **Fixture**:
  - `h10_H17_nested_return.vyn` - `return` trong block lồng; HIR chỉ còn một
    `Res::~Res` trên mỗi đường return; chạy in `dtor 1` hai lần, exit `15`.
  - `h10_H18_two_returns.vyn` - hai `return` trong cùng scope (switch); cả hai
    có `__ret`/`__ret0` + dtor; chạy in `box 7` hai lần, exit `17`.
  - `h10_C4_break_nested.vyn` - `break` trong `if` lồng; in `bye 0..2` (3 lần),
    exit `2`.
  - `h10_H26_agg_ctor_dtor.vyn` - `Pair p = {7, 8}` với ctor+dtor; không in
    `ctor`/`dtor`, exit `15`.
- **Golden**: `195_raii_break`, `196_raii_continue` đổi (5 record mỗi fixture:
  dtor của loop body xuất hiện trước `break`/`continue`); `196` có thêm dòng
  `dtor 1` khi chạy. Thêm 4 fixture × 10 mode; `corpus.txt` +4; provenance
  `expected:H10.2`. Fixture `194_ctor_agg_bypass` không đổi.
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, self-link SHA
  `E506FD7D94F9A154596B3408ABB19AB6AF1E5063A954BA5054C3CA7F39188C36`
  (27 140 096 B), golden **12421 checks / 0 failures** (1058 fixture).
  `check_repro.ps1` → PASS.
- **Ghi chú**: switch mà mọi case đều `return` vẫn có một dtor cuối function
  body (đường không bao giờ chạy); đây là dead code, không phải emit trùng
  trong cùng một đường thực thi. Test trực tiếp stage1: cả 4 fixture link 0 và
  cho output/exit như trên.

### H10.3 - Borrow-checker lỏng (soundness)

- **Bug**: **H19** — oracle (và port bug-compat) không chẩn đoán ba lỗ hổng
  an toàn của borrow-checker: (a) ghi vào biến đang có borrow sống
  (`stage/s14_assign_through_borrow.vyn` → exit 0); (b) buộc reference vào
  temporary rồi dùng lại, tức use-after-destroy (`stage/s9_ref_to_temp.vyn`,
  `stage/s8_use_after_destroy.vyn` → exit 0); (c) `checkStore` gần như không
  tới được vì mọi giá trị lifetime `Local` đều cần `unsafe`, mà `unsafe` tắt
  mọi check. Chi tiết: `LIFETIME_NOTES.md` §8.7, `H52_NOTES.md` §9.1.
- **Sửa** (`mir/mir_builder.vyn`):
  - `check_assign_borrow(name, line, col)`: tra borrow state từ trong ra ngoài
    (giống `check_borrow`), báo
    `cannot assign to '<n>' — it is mutably borrowed` hoặc
    `... it is immutably borrowed`.
  - Gọi từ `ex_assign` (gán `=`, `+=`, … trước khi mở rộng compound), từ
    `ex_unary` cho `++`/`--`. Chỉ áp dụng cho LHS là `IdentRef`; ghi qua
    member/index để H10.4 (slot theo scope) xử lý.
  - `check_ref_binding(vi, line, col)`: gọi từ `st_decl` cho **mọi** khai báo
    reference. Initializer phải là place — `IdentRef`, `This`, `Index`,
    `Member`, deref `*`, hoặc biểu thức đã có type reference/pointer. Nếu không,
    báo `binding a reference to a temporary value (dangling reference)` tại
    điểm khai báo; đây là chỗ chặn cả s9 (bind temp) lẫn s8 (dùng sau đó).
  - `checkStore` giữ nguyên bypass `unsafe` **có chủ ý**: runtime self-host
    buộc `&<local>` vào out-parameter trong `unsafe`
    (`mir/interpreter.vyn`: `lenptr.p = &dec_len;`), nên siết nó sẽ từ chối
    chính mã nguồn compiler. Ngoại lệ này được khoá bằng fixture.
- **Fixture** (`selfhost/corpus/mir/lifetime/`):
  - `h10_H19_assign_while_borrowed.vyn` — borrow mutable và shared; 2 lỗi
    (`x` mutably, `y` immutably borrowed), exit 1.
  - `h10_H19_write_forms.vyn` — `a++`, `b--`, `c += 2`, tham số `p` bị borrow
    rồi gán; 4 lỗi, exit 1.
  - `h10_H19_ref_to_temp.vyn` — `int32& r = 1` và `int32& r = a + b`; 2 lỗi;
    các dạng place (`T& a = x`, `T& b = get(x)`, deref) vẫn qua.
  - `h10_H19_use_after_destroy.vyn` — `Res& r = Res(1)` với destructor; lỗi ở
    binding, exit 1 (use-after-destroy bị chặn tại nguồn).
  - `h10_H19_unsafe_escape.vyn` — hai borrow mutable + ghi trong `unsafe` vẫn
    được chấp nhận (exit 0), khoá ngoại lệ có chủ ý.
- **Golden**: 5 fixture mới × 10 mode; corpus.txt +5; provenance
  `expected:H10.3`. `hir/type/66_ref_rvalue.vyn` đổi hành vi (trước đây `--hir`
  exit 0, `-c` báo "not assignable"; nay lỗi `binding a reference to a
  temporary` ở MIR), provenance `expected:H10.3`; comment của fixture ghi rõ
  quy tắc mới. Không fixture nào khác đổi.
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, F2 + self-link
  identical SHA `9AAE83B0D6CCF3C5D506EE8549A7AAFF56EA8F30E958BCA4C0508A8113717703`
  (27 141 120 B), golden **12476 checks / 0 failures** (1063 fixture).
  `check_repro.ps1` → **PASS** (83 artifacts: 42 object, 38 `.vym`, 3 exe;
  stage1 SHA-256 `9AAE83B0…717703`).
- **Ghi chú**: `unsafe` vẫn là escape hatch cho borrow/alias (giữ nguyên hành
  vi cũ), đây là ngoại lệ có chủ ý — xem H10.17. Các lỗ hổng còn lại của
  family H19: ghi qua member/index của biến đang borrow, và use-after-destroy
  qua raw pointer trong `unsafe` (cố ý cho phép).

### H10.4 - Slot theo scope, zero-init, GEP `T**`

- **Bug**: **C1** — slot biến local khoá theo **tên**, không theo scope: hai
  local cùng tên ở scope khác nhau dùng chung một `alloca`, last-wins (ví dụ
  `MInst x` ngoài + `long x` trong block: đọc `x.kind` ra giá trị của `long`).
  **C18** — struct local chưa khởi tạo phải được zero-init tại điểm khai báo
  (port đã đúng; mục này chỉ khoá hồi quy bằng fixture IR). **H29** — store qua
  `T**` emit GEP `i8` không scale (`llvmElemType`), lệch với đường đọc
  (`llvmType`), nên `p[i] = x` ghi sai ô; các mảng `char**` của `Linker`
  (`mods_`, `extra_`, `cpph_`, `ch_`) phải đi vòng bằng `__vyn_memcpy`.
- **Sửa**:
  - `mir/mir_builder.vyn`: `declare` trả **binding id** duy nhất cho từng khai
    báo (địa chỉ tăng dần; tham số id âm `-(j+2)`), ghi vào `alloca.b` và
    `expr.b` của `IdentRef`/`This`. Pool lịch sử `hn_*` giữ mọi khai báo của
    function để `lookup_binding` còn phân giải được các destructor call mà HIR
    đặt sau khi scope đã đóng (`break` ra khỏi loop body) — fallback này chỉ
    dùng khi scope/parameter không còn tên đó.
  - `mir/mir_builder.vyn` `clone_expr`: với kind 6/7, `b` là binding id chứ
    không phải index biểu thức con, nên copy nguyên giá trị (nếu clone như
    child sẽ hỏng lookup).
  - `codegen/emitter.vyn`: bảng biến có thêm `vbid_`; `find_var_bid` /
    `is_ref_var_bid` thay cho tra theo tên trong `lower_ident`,
    `lower_lvalue`, address-of, array base và lowering `alloca`; prologue
    dùng `-(i+2)` cho tham số (`this` cũng là tham số như MIR).
  - `codegen/emitter.vyn` `lower_index_addr`: cả hai đường dùng
    `llvmType(e.type)`; xoá toàn bộ workaround `__vyn_memcpy` trong
    `codegen/codegen.vyn` (`add_module_object`, `add_extra`, `add_cpp_header`,
    `add_c_header`, mảng `hobj`) và `app/pipeline.vyn`.
  - `bootstrap/vyn-stage0.exe`: dựng lại seed (fix của compiler phải có ngay
    generation đầu): bootstrap từ seed cũ tới khi stage 1 == stage 2, rồi lấy
    stage 1 làm seed; `vyn-stage0.sha256` và `README.md` cập nhật.
- **Fixture**: `selfhost/corpus/codegen/h10_C1_slot_shadow.vyn` (shadow
  struct/long/parameter; exit 0), `h10_C18_zero_init_decl.vyn` (zero-init ở
  điểm khai báo + trong loop; exit 0), `h10_H29_pointer_store.vyn`
  (`pp[1] = p`, in `9`; exit 0).
- **Golden**: thêm 3 fixture (13+13+11 record; `corpus.txt` +3). Đổi hành vi ở
  7 fixture cũ do slot numbering/binding đúng: `229_range_for_ref`,
  `232_range_for_struct_range`, `233_range_for_struct_elem` (trước crash
  `-1073741819`, nay exit `60` — kết quả đúng), `248_std_unique_ptr`,
  `249_std_vector`, `hir/name/02_shadow` (đúng mục đích C1),
  `mir/cfg/02_local_shadowed`; thêm `h10_H17_nested_return` (slot `__ret` tách
  theo scope). Tất cả provenance `expected:H10.4`.
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap PASS, F2 + self-link
  identical SHA `7FCFDE62EE757156C40D4A85A34CB928E82B1823B604989844B2B6380BE827FD`
  (27 159 552 B; trùng seed mới), golden **12518 checks / 0 failures**
  (1066 fixture). `check_repro.ps1` → **PASS** (83 artifact; stage1 SHA-256
  `7FCFDE62…27FD`).
- **Ghi chú**: đây là mục H10 đầu tiên phải **đổi seed** — C1/H29 nằm trong
  chính compiler, nên seed cũ sinh ra stage 1 khác stage 2. C18 vốn đã đúng
  (zero-init tại điểm khai báo); fixture chỉ khoá lại. Fallback lịch sử khai
  báo chỉ áp dụng cho destructor call do HIR tổng hợp; mọi biểu thức từ source
  đều mang binding id chính xác. `233` từ crash thành chạy đúng là hệ quả trực
  tiếp của C1 (range-for dùng cùng tên `p` ở nhiều scope).

### H10.5 - `new` đa tham số, một bảng string, pre-collect trong `new`/`delete`

- **Bug**: **C3** — `new T(args)` chỉ store `args[0]` rồi store với kiểu `T`;
  với struct đó là IR không hợp lệ (`store %struct.P 1`), nên `137_new_struct`,
  `143_new_multiarg`, `152_new_struct_i8` bị linker từ chối. **C5** — pre-pass
  và segment format dùng hai map key khác nhau nên `io::print("hi")` sinh hai
  `@.str.N` giống hệt nhau. **C16** — `collect_expr` không đi vào arg của
  `new`/operand của `delete`, nên string literal trong `new` arg bị lower thành
  `null` và io runtime có thể thiếu. **C17** — declare `@__vyn_alloc`/
  `@__vyn_free` phải chỉ xuất hiện một lần cho cả module.
- **Sửa**:
  - `codegen/emitter.vyn` `lower_new`: với struct, `store zeroinitializer` rồi
    store từng field qua GEP (đúng thứ tự arg, cast như init-list); scalar/enum
    giữ một store. Số arg nhiều hơn field bị bỏ qua.
  - `codegen/emitter.vyn`: bỏ `pm_*`/`make_prefixed_key`; chỉ còn bảng
    `sm_*` khoá theo **raw bytes** (`intern_cstring`) dùng chung cho pre-pass,
    format segment và panic message. `lower_string` tra bảng này (idempotent,
    intern tại chỗ nếu pre-pass bỏ sót), nên không còn trả `null`.
  - `codegen/emitter.vyn` `collect_expr`: kind 15 duyệt mọi arg của `new`,
    kind 16 duyệt operand của `delete` (C16).
  - C17: giữ dedup một cặp declare/module và khoá bằng fixture IR.
  - `bootstrap/vyn-stage0.exe`: dựng lại seed từ chính bản đã sửa (stage 1 ==
    stage 2), vì C5/C16 đổi IR mà seed cũ sinh ra cho chính compiler;
    `vyn-stage0.sha256` và `README.md` cập nhật.
- **Fixture**: `h10_C3_new_struct_args` (`new P(7, 9)`, in `16`),
  `h10_C5_string_dedup` (hai `print("hi")` dùng chung `@.str.0`, in `hihi`),
  `h10_C16_new_arg_string` (`new int32(strlen("hi") + 3)`, in `5`),
  `h10_C17_alloc_decl_once` (nhiều `new`/`delete` trong hai hàm, một cặp
  declare). Tất cả đều link/run được với runtime.
- **Golden**: thêm 4 fixture (đủ 10 mode). Đổi hành vi ở 12 fixture cũ:
  `137_new_struct`, `143_new_multiarg`, `152_new_struct_i8` (IR hợp lệ; `-c`
  và link/run từ fail thành pass), `17_print_str`, `18_println_mix`,
  `21_eprint`, `22_string_escape`, `248_std_unique_ptr`,
  `hir/name/11_builtins`, `interp/15_io_format`, `interp/24_exit`,
  `mir/cfg/04_call_builtin` (bảng string thống nhất nên `@.str.N` đổi số/giảm
  số global). Provenance `expected:H10.5`; `exceptions.txt` không đổi.
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap PASS, F2 + self-link
  identical SHA `5AAD7AC5526A043DB3E9B0AFF1713C63D27F69614FAEC6082534E92A11E8E4BA`
  (27 159 552 B; trùng seed mới), golden **12580 checks / 0 failures**
  (1070 fixture). `check_repro.ps1` → **PASS** (stage1 SHA-256 `5AAD7AC5…E4BA`).
- **Ghi chú**: C3 sửa luôn 3 trong 7 fixture của **C7** (IR tự từ chối):
  `137/143/152` nay compile/link/run bình thường; `103_print_ref`,
  `104_print_ref_float`, `186_vyn_print_explicit`, `190_vyn_print_decl_order`
  vẫn để H10.6. C17 vốn đã đúng (một cặp declare cho cả module) nên chỉ thêm
  fixture khoá. Việc chạy full `update_golden` có thể xoá các dòng
  `exceptions.txt` của H27 nếu chạy `-Fixture "*"`; ở đây cập nhật theo từng
  fixture để giữ nguyên phạm vi H27.

### H10.6 - IR/ABI: reference arg, IR tự từ chối, `nullptr`, mangling

- **Bug**: **C2** - `io::print(x)` với `x` là `T&`: `lower_expr` đã load
  referent nhưng phần mở rộng vẫn dùng `llvmType(at)` nên in `sext ptr` /
  `fpext ptr` (IR không hợp lệ, `-c` từ chối). **C7** - 7 fixture mà oracle từ
  chối IR của chính nó; H10.5 đã sửa `137/143/152`, còn `103/104` (C2) và
  `186/190` (`vyn::print_*` explicit in `vyn__print_*` trong khi declare là
  `vyn_print_*`). `249_std_vector` cũng dính C2 dù không có trong danh sách
  `H63_NOTES.md` §7. **C8** - `nullptr` (không `_t`) rơi vào base lạ nên
  `llvm_type` trả `i8`; `auto a = nullptr` cấp slot số nguyên. **C10** -
  `msvcMangleType` không có nhánh array nên `int32_t[4]` mangle theo element
  (`H`), đụng overload scalar. **C11** - call không có MIR entry dùng mangle
  cố định `?<name>@@YHX@Z`; không declare nào khớp nên `-c` báo "use of
  undefined value".
- **Sửa** (chỉ `codegen/emitter.vyn`; `objdrive.vyn` không đổi):
  - `lower_io_arg`: `drop = 1` khi `at.is_ref`; nhánh float và integer dùng
    `llvm_type(at, drop)` (kiểu referent) vì `lower_expr` đã load giá trị
    (nhánh char/bool vốn không dùng `llvm_type`). IR còn `sext i32` /
    `fpext float`.
  - `llvm_type`: `nullptr` → `ptr` (như `nullptr_t`).
  - `emit_mangle_type`: array → `PAV` (array param decay thành pointer ở call
    site); đặt **sau** `is_ref`/`ptr_depth` để `T(&)[N]` vẫn là `AAV`.
  - `emit_builtin_symbol`: `::` → **một** `_` (bỏ `:` thứ hai), nên
    `vyn::print_int` → `vyn_print_int`, khớp declare/runtime.
  - `emit_unresolved_symbol(MExpr)`: mangle theo **signature call site**
    (`@Y` + kiểu trả về + từng arg; `X` cho void/không arg). Thêm
    `emit_unresolved_decl`: phát `declare` khớp (array arg → `ptr`, còn lại
    `llvm_type(a.type, 1)`). `emit()` quét `mu->exprs` sau các declare bodyless
    và trước function definitions, bỏ qua callee đặc biệt (virtual, `move`,
    `io::*`, `vyn::*`).
  - `std/rt.vyn`: thêm 8 hàm `vyn_print_int|float|str|char` và
    `vyn_println_*` (dùng lại `__vyn_fmt_*`/`__vyn_write_*`; tham số string là
    `uint64` như `__vyn_write_str`), để `rt.obj` định nghĩa đúng các symbol mà
    emitter declare cho `vyn::print_*` explicit. `lib/vynrt.c` là runtime C cũ,
    không còn tham gia bootstrap; runtime sống là `std/rt.vyn`.
- **Fixture**: `h10_C2_print_ref` (`int32&`/`float64&` vào `io::println`, in
  `7`/`1.5`), `h10_C8_nullptr_literal` (`alloca ptr` + `store ptr null`),
  `h10_C10_array_mangle` (`?first_int32_t_@@YHPAV@Z` thay vì `YHH`),
  `h10_C11_unresolved_decl` (`declare i32 @"?Box@@YHH@Z"(i32)` + call khớp).
- **Golden**: thêm 4 fixture (đủ 10 mode). Đổi hành vi 11 fixture cũ:
  `103_print_ref`, `104_print_ref_float`, `249_std_vector` (`-c` + link/run
  fail → pass; `249` in `20 24`), `186_vyn_print_explicit`,
  `190_vyn_print_decl_order`, `191_vyn_print_enum`, `185_vyn_print_types`
  (`-c` đã pass từ trước; link/run fail vì thiếu `vyn_print_*` → nay pass:
  `186` in `423.5hiA7…`, `190` in `1x`, `191` in `2`/`1`, `185` in
  `1`,`13.14`,`A`,`s`,`5`,`1`), `hir/template/01_deduce_array` (`PAV`),
  `hir/template/05_specid_call_without_constructor`,
  `05_struct_template_wins_over_function_template` (declare + call khớp),
  `hir/type/06_lit_nullptr` (`ptr`). Provenance `expected:H10.6`;
  `exceptions.txt` không đổi.
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap PASS, F2 + self-link
  identical SHA `2E2298C772E20330F5B9EB15D9431935E2E602519B2563BEA4FA486ECC1F8C42`
  (27 166 208 B), golden **12 644 checks / 0 failures** (1 074 fixture). Seed
  giữ nguyên `5AAD7AC5…E4BA`: stage 1 == stage 2 chứng minh IR mà compiler sinh
  cho chính nó không đổi (C2/C7/C8/C10/C11 chỉ đụng construct không xuất hiện
  trong `selfhost/**`), nên không cần dựng lại seed như H10.4/H10.5. Exe
  self-link đổi SHA so với H10.5 (27 165 696 → 27 166 208 B) chỉ vì `rt.obj`
  lớn hơn 8 hàm mới, không phải vì codegen đổi. `check_repro.ps1` → **PASS**
  (83 artifact: 42 object, 38 `.vym`, 3 exe; stage 1 SHA-256 `2E2298C7…8C42`).
- **Ghi chú**: symbol `vyn_print_*` nay khớp đúng `declare` (một `_`) và 8 hàm
  cùng tên đã được thêm vào runtime sống `std/rt.vyn`, nên `185/186/190/191`
  link/run được và in đúng output. `lib/vynrt.c` là runtime C cũ, không còn
  tham gia bootstrap; `std/rt.vyn` là nguồn của `rt.obj`. Tham số string của
  builtin là `uint64` (như `__vyn_write_str`) vì subset từ chối raw pointer
  parameter ngoài `unsafe`. `rt.obj` mới là 9 909 B (SHA `28539B39…66C1`,
  stage 0 và stage 1 dựng giống hệt), nên `manifest.txt` cập nhật
  `runtime_sha256`/`runtime_size` - từ đây `check_golden` không còn warning
  "runtime differs" (baseline cũ 8 711 B là runtime C thời oracle).

### H10.7 — Literal/format IR: em dash, `-0.0`, octal escape, label rỗng, struct

- **Bug**:
  - **C20** — `decodeBody`/`readOctalEscape` bắt đầu đọc từ chữ số **sau** chữ
    số mà `switch` đã tiêu thụ, nên `"\101"` ra byte `0x01` và `"\1"` ra
    `0x00` (thay vì `'A'` và `0x01`).
  - **C13** — `continue` nằm trong `switch` lấy context loop của switch
    (`incr == -1`, `cond == -1`) rồi `jump_to(-1)`; emitter in ra
    `br label %` với nhãn rỗng, làm IR không hợp lệ (`llvm-as` từ chối).
  - **C6** — `emit_struct_defs` in **mọi** struct (kể cả struct không được
    dùng), in struct rỗng thành `{  }` (hai dấu cách) và luôn thêm một dòng
    trống sau khối.
  - **C14** — literal `-0.0` giữ dấu và in `-0.000000` trong IR, trong khi
    ngôn ngữ coi `+0.0` và `-0.0` bằng nhau.
  - **H22** — em dash U+2014 bị đồn là mojibake. Kiểm tra byte thô cho thấy
    port **đã** truyền nguyên UTF-8 (`E2 80 94`) ở cả diagnostic lẫn
    `@.str.N`; mojibake trước đây đến từ lớp capture của PowerShell (`2>`),
    không phải từ compiler. H10.7 khoá hành vi đúng bằng fixture.
- **Sửa**:
  - `codegen/emitter.vyn` `decode_body` (C20): khởi tạo `v = e - '0'`,
    `cnt = 1` rồi mới đọc tối đa hai chữ số bát phân tiếp theo.
  - `mir/mir_builder.vyn` `st_continue` + `loop_continue_target` (C13): bỏ
    qua context switch (`sw_base >= 0`) và nhắm block tăng/điều kiện của
    loop thật gần nhất; không có loop thì không emit jump. Emitter thêm
    guard bỏ branch/arm/default có target âm (phòng thủ, không còn xảy ra).
  - `codegen/emitter.vyn` `emit_struct_defs` (C6): chỉ in struct được dùng;
    `mark_used_structs` quét type trong pool expr/inst, tham số, return và
    đóng closure qua field (giữ cả struct chỉ xuất hiện qua con trỏ/tham
    chiếu vì member access cần layout; struct polymorphic giữ vì vtable là
    global). Struct rỗng in `{}`, không còn dòng trống thừa.
  - `codegen/emitter.vyn` `emit_double_lit` (C14): bỏ phép dò dấu bằng
    `1.0 / v`; `-0.0` in thành `0.000000`.
- **Fixture** (`selfhost/corpus/codegen/`):
  - `h10_C20_octal_escape.vyn` — `"\101"`/`"\1"`; link stdout
    `AAB\r\n\x01\r\n` (8 B), exit 0.
  - `h10_H22_em_dash.vyn` — em dash thật trong source; IR
    `c"A\E2\80\94B\00"`, stdout `A\xE2\x80\x94B\r\n`.
  - `h10_C14_negative_zero.vyn` — `neg(0.0)` constexpr thành `-0.0`; IR
    `store double 0.000000`, runtime `z == 0.0`.
  - `h10_C13_switch_continue.vyn` — `continue` trong switch; IR không còn
    `br label %` rỗng, chạy cho exit 5.
  - `h10_C6_unused_struct.vyn` — struct `Unused` không được in, `Empty` in
    `{}`; chạy cho exit 7.
- **Golden**: 5 fixture mới × 10 mode; corpus.txt +5 (1079 fixture, 269
  link). 20 fixture cũ đổi record: `22_string_escape` (octal), `34_struct_multi`
  (`{}`), 8 `hir/constexpr` (`05,06,08,11,12,13,14_sizeof*`, `58_negative_zero`),
  4 `hir/template` (`04_template_in_method`, `05_base_dropped`,
  `05_specid_call_without_constructor`, `05_struct_template_wins_over_function_template`),
  `hir/template/h10_C11_unresolved_decl`, `hir/type/60_inherit_field`,
  `mir/cfg/03_sizeof_alignof_types`, `mir/cfg/07_deep_nesting` (nay `-c`
  exit 0), `parser/aggregate/12_base`, `parser/aggregate/14_field_init`.
  Provenance `expected:H10.7` cho cả 25 fixture. Không fixture nào khác đổi.
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, F2 + self-link
  identical SHA `B809B62811BC900B0F0C61003E4CFF0B45CEC32D7821B93E7620BEA3D2ACC1F1`
  (27 169 792 B), golden **12714 checks / 0 failures** (1079 fixture).
  `check_repro.ps1` → **PASS** (83 artifacts: 42 object, 38 `.vym`, 3 exe;
  stage1 SHA-256 `B809B628…D2ACC1F1`).
- **Ghi chú**: C14 chọn chuẩn hoá `-0.0` → `0.000000` (giá trị runtime vẫn
  là `-0.0`); `llvm-as` chấp nhận cả `-0.000000` nên đây là thay đổi canonical
  hoá, không phải sửa lỗi IR. C13 sửa ở nguồn MIR (jump target) và giữ guard ở
  emitter để không bao giờ in nhãn rỗng. `07_deep_nesting.vyn` trước đây được
  ghi nhận là fixture `-c` **thất bại** (exit 1) đúng theo bug; nay nó qua và
  object được lưu — đây là thay đổi hành vi có chủ ý của H10.7.

### H10.8 - Runtime `fmt_float`, buffer, `_gcvt`

- **Bug**:
  - **R1** — `__vyn_fmt_float` giữ `_gcvt(v, 15)` từ H9.1 nên bỏ chữ số sau
    dấu chấm: `2.0` in thành `2.`, `100.0` thành `100.`, và dạng mũ thành
    `1.e+020` / `1.e-005`.
  - **R2** — oracle trả con trỏ vào **static buffer dùng chung**; port H9.1
    đã cấp buffer mới mỗi lần gọi nhưng chưa có fixture khoá hành vi (và
    subset không có biến file-scope/`static` local để tái hiện buffer chung).
  - **R3** — `_gcvt` được giữ vì `snprintf("%g", double)` hỏng ABI varargs
    double dưới LLJIT trên Windows x64; bản vá R1 không được đổi các chữ số
    khác của `_gcvt`.
- **Sửa**:
  - `std/rt.vyn` `__vyn_fmt_float`: sau `_gcvt`, tìm dấu `.` cuối cùng; nếu
    nó đứng ngay trước NUL hoặc `e`/`E` thì chèn `0` (dời phần đuôi sang
    phải). Buffer 64 B an toàn vì `_gcvt(..., 15)` dài tối đa ~24 ký tự.
    Mọi byte khác giữ nguyên; `__vyn_fmt_int` và cách cấp buffer mới không
    đổi.
  - Cập nhật comment đầu `std/rt.vyn`: R2 là deviation cố ý (buffer riêng
    mỗi lần gọi), R1/R3 là bản vá quanh `_gcvt`.
- **Fixture** (`selfhost/corpus/codegen/`):
  - `h10_R1_float_format.vyn` — in `2.0`, `0.0`, `1.0`, `100.0`, `2.5`,
    `1.0/3.0`, `1e20`, `1e-5`; link stdout `66 B`, exit 0.
  - `h10_R2_format_stress.vyn` — format int+float 64 vòng và một call 4
    argument; link stdout `559 B`, exit 0.
- **Golden**: 2 fixture mới × 10 mode; corpus 1079 → 1081 fixture, link
  269 → 271. Record link đổi: `95_float_array` và
  `101_struct_array_float` (`0.` → `0.0`), `247_std_math` (`3.` → `3.0`).
  Provenance `expected:H10.8` cho 5 fixture. `manifest.txt` cập nhật
  `runtime_sha256`/`runtime_size` (`2DAC59FB…C73B5D65`, `10 191 B`) vì đây
  là lần đầu runtime đổi kể từ H9.1.
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, F2 + self-link
  identical SHA
  `B3E9126586CA1DE5F47B312DFD10DF19639D3D2073D4F733944D876DA9F5AEE8`
  (27 170 304 B), golden **12742 checks / 0 failures** (1081 fixture).
  `check_repro.ps1` → **PASS** (83 artifacts: 42 object, 38 `.vym`, 3 exe;
  stage1 SHA-256 `B3E91265.A9F5AEE8`).
- **Ghi chú**: `_gcvt` vẫn in exponent 3 chữ số (`1.0e+020`,
  `1.0e-005`) — giữ đúng quirk của oracle, chỉ vá dấu chấm treo. R2 không
  thể thành scratch buffer/arena cố định trong `std/rt.vyn` vì subset không
  có biến file-scope/`static` local, nên chấp nhận **B** (xem
  `ORACLE_BUGS.md`). `--run` vẫn dùng formatter `%g` 6 chữ số của
  interpreter (không đổi); runtime được kiểm qua link/run.

### H10.9 - Lifetime IR: call, `__ret`, return/NRVO, `move`

- **Bug**:
  - **H14** — mọi call bị gán `Unknown` vô điều kiện, kể cả `peek(x)` có
    `lifetime<$a>` trả `const int32& $a` (MIR in `call : const int32_t&`
    không kèm `[lt: a]`) và call trả giá trị thường.
  - **H15** — temp `__ret` lấy type của **biểu thức return** thay vì return
    type: `fn widen(int32)->int64 { return a; }` khai báo `int32_t __ret`.
  - **H16** — `return <local>` chỉ so **base** type, nên local `int32` trả từ
    hàm `int64` vẫn bị coi là cùng kiểu (không sinh `__ret`), và NRVO nhận
    nhầm khi chỉ khác base.
  - **H28** — `move(x)` luôn `None` vì oracle đọc lifetime từ argument **sau**
    khi `std::move` nó vào `call.args` (con trỏ đã null).
- **Sửa**:
  - `selfhost/hir/hir.vyn`: thêm `HExpr.retlt` (lifetime trả về của callee).
  - `selfhost/hir/hir_builder.vyn`: `fn_retlt(hf)` trả `return_lifetime` hoặc
    `""`; gán `retlt` ở **mọi** đường tạo call (method, method qua biến, free
    function, extern, template, `build_call_simple`); `build_return` khai báo
    `__ret` (và ident thay thế) bằng `rt` thay vì `ve.type`; NRVO
    (`mark_returned_local`) và `plain_local` dùng `same_type(ve.type, rt)`
    thay vì so `base` (vẫn loại `is_ref`).
  - `selfhost/mir/mir_builder.vyn` `ex_call`: bỏ gán `Unknown` vô điều kiện;
    virtual → `Unknown`; pointer **hoặc reference** → `Named` nếu callee có
    `lt_ret`, ngược lại `Unknown`; giá trị thường → `None`. `move(x)` copy
    `lt`/`ltname` của operand sau khi mark moved-out.
- **Fixture** (`selfhost/corpus/codegen/`):
  - `h10_H14_call_lifetime.vyn` — `peek` trả `const int32& $a` → `[lt: a]`,
    `five()` → không lifetime, `__vyn_alloc` (pointer không khai báo) →
    `Unknown`; chạy trả 0.
  - `h10_H15_ret_type.vyn` — `widen` trả `int64` nên `__ret` là `int64`;
    dtor `Guard` chạy; chạy trả 0.
  - `h10_H16_return_local.vyn` — `keep()` NRVO (không temp, bỏ dtor) và
    `narrow()` trả `const int32` từ hàm `int32` (có temp, dtor chạy).
  - `h10_H28_move_lifetime.vyn` — `move(r)` giữ `[lt: a]`; chạy trả 0.
- **Golden**: 4 fixture mới × 10 mode; corpus 1081 → 1085, link 271 → 275.
  Full re-baseline là bắt buộc vì H14 đổi MIR của gần như mọi call:
  `dump/mir.txt` 264 record đổi, `dump/hir.txt` 5 (H15/H16 và exit code),
  `dump/{ast,llvm}.txt`, `compile/*`, `link/*` thêm 4 record. Phụ: port không
  còn crash `0xC0000005` trên `156/157/160` (`--hir`/`--mir` exit 0), nên
  `golden/exceptions.txt` chỉ còn header và 3 fixture đó được đóng băng
  output. Provenance `expected:H10.9` cho 276 record.
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, F2 + self-link
  identical SHA
  `D9D63C74162CA5354990CBAEE97F086E278A7A1083FBF4E180081EE61CA63912`
  (27 180 544 B), golden **12798 checks / 0 failures** (1085 fixture).
  `check_repro.ps1` → **PASS** (83 artifacts: 42 object, 38 `.vym`, 3 exe;
  stage1 cùng SHA `D9D63C74…682B69E`).
- **Ghi chú**: điều kiện pointer **hoặc reference** (không chỉ `ptr_depth`)
  là cần thiết vì subset trả raw pointer bằng reference; nếu chỉ xét
  `ptr_depth` thì `80c/80d` mất diagnostic "returned reference has unknown
  lifetime" (regression H5.2). H28 in `[lt: ...]` cho `move` là **deviation
  cố ý** so với oracle (xem `ORACLE_BUGS.md`).

### H10.10 - HIR/dump + quirk còn lại

- **ID**: H20, H21, H23, H24, H25, C9, C12, C15.
- **Code**:
  - `selfhost/parsing/ast.vyn`: `emit()` in `lifetimes:` (native list),
    `return lifetime:` và `[lt:a]` của param (cùng format HIR dump); nhánh
    `sizeof` in `sizeof(expr)` + operand khi `flag=1`.
  - `selfhost/parsing/parser.vyn`: nhận `sizeof(<expression>)` (kind 18,
    `flag=1`, operand ở `a`) thay vì lỗi "sizeof(expression) is not
    supported".
  - `selfhost/hir/hir_builder.vyn`: `sizeof(expr)` fold `type_size` từ type
    của operand (build operand nhưng không đánh giá); `is_switch_integral`
    nhận enum.
  - `selfhost/codegen/emitter.vyn`: `find_call_target` phân loại float bằng
    `is_float_base` (type thật) thay `is_fp_ir`; non-lvalue bound vào ref
    param được materialize (`arg_is_lvalue`/`materialize_arg`); `emit()`
    dừng vòng definition ngay sau function lỗi và `lower_block` dừng sau
    instruction lỗi; `consteval` được emit như function thường.
  - `selfhost/hir/hir.vyn`: cập nhật comment `is_consteval` (flag vẫn giữ
    trong MIR nhưng không còn dùng để skip).
- **Fixture** (`selfhost/corpus/codegen/`):
  - `h10_H20_ast_lifetime.vyn` - `--ast` in native lifetime/return/param;
    chạy trả 0.
  - `h10_H21_legacy_ret_wins.vyn` - legacy `[[vyn::lt_ret(a)]]` thắng
    native `$b`; HIR `return lifetime: a`; chạy trả 0.
  - `h10_H23_consteval_emit.vyn` - `consteval sq` có call không fold
    (`runtime_value()`) nên cần definition; chạy trả 0.
  - `h10_H24_move_overload.vyn` - `move` do người dùng định nghĩa là call
    thật; chạy trả 0.
  - `h10_H25_sizeof_expr_enum_switch.vyn` - `sizeof(p)`/`sizeof(p.a)` và
    `switch` trên `enum class`; chạy trả 0.
  - `h10_C9_fp_overload.vyn` - `pick(1.5)` chọn overload `float64` thay vì
    fallback `int32`; chạy trả 0.
  - `h10_C12_emit_stops.vyn` - lỗi not-assignable ở `bad()`, không emit
    `after()`; exit 1.
  - `h10_C15_ref_bind_temp.vyn` - literal bind vào `const T&` được
    materialize (trước đây rơi vào not-assignable); chạy trả 0.
- **Golden**: 8 fixture mới × 10 mode; corpus 1085 → 1093, link 275 → 283.
  Re-baseline toàn bộ vì H20 đổi `dump/ast.txt` của mọi fixture có lifetime;
  C9 đổi `llvm`/`compile` của fixture overload float; H23 đổi `llvm`/`compile`
  của `30_consteval_call`; C15 đổi `hir/template/01_deduce_const_ref` từ lỗi
  sang object/link/run thành công. Provenance `expected:H10.10` cho
  47 record.
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, F2 + self-link
  identical SHA `A8BB3DA9AF04BE4A6B45D32CD84DB7213D8A05AA8DC1EA63C8AA9CA35CB90595`
  (27 186 176 B), golden **12908 checks / 0 failures** (1093 fixture).
  `check_repro.ps1` → **PASS** (83 artifacts: 42 object, 38 `.vym`, 3 exe;
  stage1 cùng SHA `A8BB3DA9…CB90595`).
- **Ghi chú**: `is_fp_ir` vẫn dùng cho cast (`emit_cast`); chỉ overload
  resolution đổi. `materialize_arg` đặt temp ở entry block
  (`cap_phase_=3`) như nhánh struct-call của `lower_lvalue`. C12/C15 chỉ
  quan sát được qua exit/stderr vì IR không in khi lỗi.

### H10.11 - Lexer/parser template surface (P1-P5, P7)

- **ID**: P1, P2, P3, P4, P5, P7.
- **Code**:
  - `selfhost/parsing/parser.vyn`:
    - **P1**: `close_template_args()` tách `>>` **ảo** (`gt_split_`):
      `peek(0)`/`at(">")` thấy `>` còn `next()` tiêu thụ nửa còn lại,
      không rewrite token. `peek/next` xử lý `gt_split_`; 4 điểm parse
      speculative (template-id call, fold, range-for) lưu/khôi phục
      `gt_split_` cùng `pos_`, nên `--lex`/`--tokens` không đổi.
    - **P2**: `is_value_arg_start()`/`parse_template_value_arg()` nhận
      value argument (integer/float/string/char/bool/nullptr/số âm), giữ
      text thô của argument trong `AType.base`; `parse_template_args()`
      dùng cả hai nhánh; nhánh template-id call nhận danh sách rỗng
      (`f<>()`), khi đó HIR rơi về deduction như oracle.
    - **P3**: `parse_struct_members()` nhận `template <...> T name(...)`
      và gắn `tpl_params`/`tpl_n` vào `AFunction` của method; tên tham số
      template được pop sau khai báo.
    - **P4**: `parse_struct()` giữ argument của `template <> struct S<...>`
      (`AStruct.spec_args/spec_n`); `parse_function()`/`parse_fn_trailing()`
      nhận `<...>` sau tên hàm (`template <> int32 f<int32>(...)`).
    - **P5/P7**: không sửa logic (policy `_t` bị loại bỏ và chain C-style
      mutually exclusive đã đúng từ H8.2); thêm fixture khoá hành vi.
  - `selfhost/parsing/ast.vyn`: `AStruct.spec_args`/`spec_n`.
  - `selfhost/hir/hir_builder.vyn`: khởi tạo `spec_args/spec_n` ở các
    `AStruct` dựng tay; bỏ qua method có `tpl_n > 0` khi dựng struct
    thường (instantiate member template để pass T6/T7).
- **Fixture** (`selfhost/corpus/codegen/`):
  - `h10_P1_nested_template_id.vyn` - `Wrap<Box<int32>>` qua `>>`; chạy
    trả 7.
  - `h10_P2_value_template_arg.vyn` - `fixed<3>()` + `id<>(7)`; chạy trả 0.
  - `h10_P3_member_function_template.vyn` - method template trong struct;
    chạy trả 0 (method không gọi).
  - `h10_P4_explicit_specialization.vyn` - `template <>` cho struct và
    function; `pick(41)` chọn overload chuyên biệt; chạy trả 0.
  - `h10_P5_removed_t.vyn` - `int32_t` báo "is removed"; exit 1.
  - `h10_P7_cstyle_chain_exclusive.vyn` - `int long` báo "expected
    function name" (không cộng dồn type); exit 1.
  - `hir/template/e_empty_template_argument_list.vyn` - vẫn là fixture lỗi,
    nhưng lý do đổi: `<>` giờ parse được, chẩn đoán còn lại là
    `cannot deduce template arguments for 'id'`.
- **Golden**: 6 fixture mới × 10 mode; corpus 1093 → 1099, link
  283 → 289. Fixture cũ duy nhất đổi record là
  `e_empty_template_argument_list` (nội dung mới, vì P2). Provenance
  `expected:H10.11` cho 7 record (mỗi fixture 1 dòng manifest).
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, F2 + self-link
  identical SHA `6D7DAD7EB575E7293306535E2345924D06753DC0CFA78BF25AE93C14D21C4841`
  (27194368 B), golden 12988 checks / 0 failures (1099 fixture).
  `check_repro.ps1` → PASS (83 artifact: 42 object, 38 `.vym`,
  3 executable).
- **Ghi chú**: value argument chỉ giữ text để mangle; binding non-type
  parameter là T13 (H10.14). Member-template instantiation để T6/T7.
  Argument của explicit struct specialization được giữ nhưng HIR hiện
  vẫn instantiate generic (pass T xử lý); explicit function
  specialization hoạt động như overload thường. `>>` ảo không đổi token
  stream nên golden `--lex`/`--tokens`/`.vym` của mọi fixture cũ giữ
  nguyên.

### H10.12 - Template substitution pass 1 (T1, T2, T5, T6, T11)

- **ID**: T1, T2, T5, T6, T11.
- **Code** (`selfhost/hir/hir_builder.vyn`):
  - **T1/T11**: `instantiate_template` lưu `gmap_base_`, đặt bằng `mbase`
    trong lúc dựng body rồi khôi phục. `resolve_alias` nhờ đó thay `T` ở
    khai báo local và return trong **function template** giống hệt nhánh
    struct-template. `map_n_` vẫn được reset như cũ sau khi build.
  - **T2**: nhánh template-id call đã thay argument tường minh bằng
    `substitute_type(..., gmap_base_)`; khi body của function template
    chạy với mapping active, `id<T>(x)` trong `outer<T>` được thay thành
    `id<int32_t>(x)` (trước đây `gmap_base_` rỗng nên thành `id<T>`).
  - **T5**: `substitute_type` **cộng** const/ref/pointer của usage site vào
    type cụ thể thay vì ghi đè, nên `T` suy ra là `char const*` giữ nguyên
    `char const*` (trước đây thành `char`).
  - **T6**: `deduce_template_args` chuẩn hoá `int` (type HIR của integer
    literal) thành `int32_t`, nên `f(1)` và `f<int32>(1)` cùng một
    specialization `f<int32_t>`.
  - **Hệ quả T1 (deduction)**: khi call nằm trong body của một function
    template khác, `deduce_template_args` tạm gỡ `gmap_base_` (`-1`) rồi
    khôi phục. Nếu không, `resolve_alias` thay tên tham số của template
    **bên trong** (`T`) bằng type cụ thể của template ngoài, làm mất tham
    số và báo `cannot deduce template arguments` (`04_nested_instantiation`,
    `04_recursive`).
- **Fixture**:
  - Mới (`selfhost/corpus/hir/template/`):
    - `h10_T1_local_T.vyn` - `twice<int32>` có `T y = x` + return `y`.
    - `h10_T2_nested_explicit_arg.vyn` - `relay<T>` gọi `id<T>(x)`.
    - `h10_T5_qualifier_substitution.vyn` - `keep("hello")` giữ `char const*`.
    - `h10_T6_deduce_int32.vyn` - `id(7)` và `id<int32>(7)` dùng chung
      specialization.
  - Cập nhật nội dung (giữ tên cũ, không rename):
    - `01_deduce_literal.vyn` → `identity<int32_t>` thay vì `int`.
    - `01_deduce_string.vyn` → `keep("hello")` hợp lệ, giữ `char const*`.
    - `e_local_type_param_not_substituted.vyn` → giờ **thành công** (T1).
    - `e_template_calls_template.vyn` → giờ **thành công** (T2).
    - `02_explicit_overrides_deduction.vyn` - hai call cùng specialization.
    - `05_local_type_param.vyn` - comment phản ánh T11 (struct vẫn đúng).
    - `e_deduce_conflict.vyn` - đổi tham số thứ hai sang `int64` để vẫn
      kiểm tra xung đột sau khi literal thành `int32_t`.
  - Golden thay đổi dây chuyền do T6 (literal → `int32_t`), nội dung không
    đổi: `01_deduce_const_ref`, `01_deduce_two_params`,
    `03_mixed_pack_deduced`, `05_duplicate_template_name_implicit_call`,
    `e_default_argument_lost`, `216_variadic_fixed_pack`,
    `h10_C15_ref_bind_temp`, `h10_P2_value_template_arg`,
    `33_template_named_move`, `53_template_param_moved` (`T y = x` nay được
    thay nên lộ đúng lỗi moved-out).
- **Golden**: 4 fixture mới × 10 mode; corpus 1099 → **1103**, link
  289 (không đổi). 21 fixture có provenance `expected:H10.12`
  (`corpus.txt` không thêm `243_import_cpp.vyn`/`244_import_c.vyn`).
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, F2 + self-link
  identical SHA `A31C2CFBA95EEB28EEE4EC3AF286C3AD9DCD28AF9DFCCB17C0BCDB1C8EA5FB0D`
  (27194880 B), golden 13032 checks / 0 failures (1103 fixture).
  `check_repro.ps1` → PASS (83 artifact: 42 object, 38 `.vym`, 3 executable).
- **Ghi chú**: đây là bug oracle **có chủ đích** được sửa trong H10 (hai
  fixture `e_*` mang tên "lỗi" nhưng nay là fixture thành công; tên giữ
  nguyên vì `corpus.txt` không cho rename). `01_deduce_pointer`,
  `01_const_param`, `e_argument_type_mismatch` (p15) vẫn giữ hành vi cũ.

### H10.13 - Template layout/args pass 2 (T3, T4, T7, T8, T9)

- **ID**: T3, T4, T7, T8, T9.
- **Code** (`selfhost/hir/hir_builder.vyn`):
  - **T3**: nhánh `sizeof`/`alignof` (`build_expr` kind 18/19) gọi
    `resolve_template_struct_type` trên type sau `resolve_alias`, nên
    `sizeof(Pair<int64>)` là 16 thay vì fallback 4. `sizeof(T)` trong
    function template cũng thấy type cụ thể vì mapping đã active (H10.12).
  - **T4**: `instantiate_struct_template` thay base name bằng mapping rồi
    `push_base` vào base table của parser; `rec.bstart/nbases` trỏ vào đó.
    `layout_spec` xếp base subobject trước field (size/align, poly lan từ
    base), và phần export sang `u.structs`/`u.bnames` cũng chép base, nên
    `find_field`, `derives_from` và emitter thấy `Derived<int32_t>` như
    một struct kế thừa bình thường.
  - **T7**: `instantiate_template`/`instantiate_struct_template` từ chối
    `n > tpl_n` khi template không variadic bằng
    `too many template arguments for 'X'`; nhánh call báo lỗi một lần rồi
    trả dummy type, không kèm `failed to instantiate template`.
  - **T8**: `register_template` giữ **mọi** khai báo thay vì last-wins.
    `find_template_explicit_call` chọn theo số template argument tường
    minh rồi tới arity của call; `find_template_call` chọn theo arity cho
    implicit call. Nhờ vậy hai function template cùng tên là overload set.
  - **T9**: return type, từng parameter và từng phần tử pack sau
    `substitute_type` đều qua `resolve_template_struct_type`, nên
    `Box<T>` thành `Box<int32_t>` trong signature của specialization.
- **Fixture**:
  - Mới (`selfhost/corpus/hir/template/`):
    - `h10_T3_sizeof_template_id.vyn` - `sizeof`/`alignof` của
      `Pair<int32>`/`Pair<int64>` và `sizeof(T)` trong template.
    - `h10_T4_base_class.vyn` - `Derived<T> : Base`: field/method kế thừa,
      gọi `Base::base_value`, bind `Derived<int32_t>` vào `Base&`.
    - `h10_T7_extra_template_args.vyn` - `id<int32, int64>(1)` báo
      `too many template arguments for 'id'`.
    - `h10_T8_template_overload.vyn` - hai `first` template, call 1 và 2
      argument chọn đúng cái.
    - `h10_T9_param_template_id.vyn` - `unwrap(Box<T>)` resolve
      `Box<int32_t>` và gọi được.
  - Cập nhật nội dung (giữ tên cũ):
    - `05_sizeof_template_id.vyn` - nay resolve specialization (4 vẫn đúng
      vì `Box<int32>` 4 byte) và specialization được instantiate.
    - `05_base_dropped.vyn`, `05_base_field_lost.vyn`,
      `05_base_ctor_not_inherited.vyn` - base list được giữ; field kế thừa
      tìm thấy, layout specialization có thêm base subobject.
    - `02_too_many_args.vyn`, `05_explicit_too_many_args.vyn` - nay là lỗi
      `too many template arguments`.
    - `04_same_name_templates.vyn` - hai template cùng tên là overload set,
      call một argument chọn template một tham số và **thành công**.
- **Golden**: 5 fixture mới × 10 mode; corpus 1103 → **1108**, link
  289 (không đổi). 12 fixture có provenance `expected:H10.13` (5 mới + 7
  cập nhật).
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, F2 + self-link
  identical SHA `500FDEE496E88C70B85F9900CE5D72167EB5EC14A5AAA45E90A9D11C071D445D`
  (27215360 B), golden 13087 checks / 0 failures (1108 fixture).
  `check_repro.ps1` → PASS (83 artifact: 42 object, 38 `.vym`, 3 executable).
- **Ghi chú**: T4 chỉ áp dụng cho base **class** của struct template;
  constructor của base vẫn không được kế thừa (giữ hành vi cũ, xem
  `05_base_ctor_not_inherited`). T8 chỉ gộp **function** template; struct
  template trùng tên vẫn last-wins (`05_template_redefinition`).

### H10.14 - Template pack/concept/non-type pass 3 (T10, T12, T13)

- **ID**: T10, T12, T13.
- **Code** (`selfhost/hir/hir_builder.vyn`):
  - **T10**: pack expansion trong call (`f(args...)`) được build lại
    pattern cho **từng** phần tử pack với `fold_pack_name_` trỏ tới tên
    pack và `fold_elem_name_` trỏ tới `__argsN`, thay vì build pattern
    một lần khi pack chưa bind (dẫn tới `undeclared identifier 'args'`).
    Call `sum<int32, int32>(3, 4)` gọi `add2(__args0, __args1)`.
  - **T12**: `check_constraint` báo `unknown concept 'X'` và trả false khi
    tên concept không tồn tại, thay vì coi là thỏa im lặng; nhánh call
    cộng thêm `failed to instantiate template 'X'`.
  - **T13**: bảng binding `nt_name_`/`nt_text_`/`nt_type_`/`nt_val_` giữ
    (tên, text hằng, kiểu khai báo, giá trị). `build_ident` phát literal
    `int`/`bool` từ text khi gặp tham số non-type, nên `N` dùng được
    trong body. Cả `instantiate_template` và `instantiate_struct_template`
    bind tham số non-type từ argument tường minh và lưu/khôi phục
    `nt_n_` qua `ntbase`. Argument không phải hằng (ví dụ một type) bị
    từ chối bằng `template argument for non-type parameter 'N' must be a
    constant`.
- **Fixture**:
  - Mới (`selfhost/corpus/hir/template/`):
    - `h10_T10_pack_call_expansion.vyn` - `add2(args...)` trong
      `sum<Args...>` truyền `__args0`, `__args1`.
    - `h10_T12_unknown_concept.vyn` - concept `Missing` không tồn tại ⇒
      hai lỗi `unknown concept` + `failed to instantiate`.
    - `h10_T13_nontype_param.vyn` - `fixed<3>()` và `Arr<7>::get()` trả
      hằng số đã bind trong cả function lẫn struct template.
    - `e_nontype_type_arg.vyn` - `fixed<int32>()` ⇒ argument type không
      phải hằng.
  - Cập nhật nội dung (giữ tên cũ):
    - `03_pack_call_expansion.vyn` - `pass<int32>(1)` gọi `take(__args0)`
      và **thành công** (trước là `undeclared identifier 'args'`).
    - `06_unknown_concept.vyn` - `UnknownConcept` nay là lỗi thay vì
      được coi là thỏa.
    - `05_nontype_param.vyn` - `Box<5>::get()` trả `N`, tức 5, thay vì
      lỗi `undeclared identifier 'N'`.
- **Golden**: 4 fixture mới × 10 mode = 40 record; corpus 1108 → **1112**;
  link 289 (không đổi). 7 fixture có provenance `expected:H10.14` (4 mới
  + 3 cập nhật).
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, F2 + self-link
  identical SHA `01B3918D6C6C7EC85A60DB4B43A0971BB709AD24FC137BB0BD44D853EA1EE260`
  (27222016 B), golden 13131 checks / 0 failures (1112 fixture).
  `check_repro.ps1` → PASS (83 artifact: 42 object, 38 `.vym`, 3 executable).
- **Ghi chú**: non-type param vẫn **không** được suy luận
  (`e_nontype_param_deduce` giữ `cannot deduce template arguments for
  'val'`); chỉ argument tường minh dạng literal `int`/`bool` mới bind.
  T10 chỉ sửa call-arg expansion; fold `(f(args), ...)` vốn đã chạy.

### H10.15 - `.vym` escape (M1, M2)

- **ID**: M1, M2.
- **Code** (`selfhost/parsing/module_io.vyn`):
  - **M1**: `func()` ghi return type bằng `type(f.ret)` thay vì
    `type_raw(f.ret)`, tức return type của free function được escape như
    mọi type token khác. Trước fix, `long long` được ghi raw
    (`func big long long 0 ...`) nên reader cắt token tại dấu cách: ret
    thành `long`, `nparams` đọc phải `long`, toàn bộ cờ lệch và function
    không dùng được qua import.
  - **M2**: `type_raw()`/`type_x(t, esc_base)` bị bỏ; `type()` escape tên
    gốc trực tiếp. Escape tên gốc không còn là "quirk oracle" mà là **quy
    ước format bắt buộc**: `.vym` phân tách token bằng space, nên type
    C-style có dấu cách (`long long`) phải thành `long\slong`. Reader đã
    `unesc` return type (`read_func`/`read_method`) từ trước nên không đổi.
- **Fixture** (`selfhost/corpus/parser/module/`):
  - Mới: `17_export_long_long.vyn` - module `h36_iface3` export struct
    `Wide` (field `long long`, method trả `long long`) và free function
    `widen(long long) -> long long` dưới `#pragma vyn cnumber`. Golden
    `-c` chứa `.vym` với `func widen long\slong 1 long\slong:x 0 0 0 0`
    và `struct Wide 1 long\slong:v ...`.
- **Golden**: 1 fixture mới × 10 mode = 10 record; corpus 1112 → **1113**;
  link 289 (không đổi). Provenance `expected:H10.15`.
- **Gate**: `build.ps1 -SelfLink -Golden` → bootstrap OK, F2 + self-link
  identical SHA `C81A2F8D65ACF00250F31AFBD7360531FF26AF97A0FDF51F8EA4F8105EE3BE79`
  (27221504 B), golden 13142 checks / 0 failures (1113 fixture).
  `check_repro.ps1` → PASS (83 artifact: 42 object, 38 `.vym`, 3 executable).
- **Ghi chú**: chỉ `codegen.vyn` dùng `long long` trong các module export,
  và nó không export free function trả `long long`, nên `.vym` của compiler
  không đổi byte; bug M1 chỉ lộ ra với interface người dùng như fixture
  mới. Import thử `h36_iface3::widen(1)` và `Wide::get()` đều biên dịch
  được sau fix (trước fix `widen` bị `undeclared identifier`).

### H10.16 - Interpreter CFG self-edge (I1)

- **Bug**: **I1** - oracle `execBlock` (`interpreter.cpp:162-171`) đặt
  `curInst = 0` khi một cạnh CFG trỏ về **chính block đang chạy**, rồi vòng
  lặp `++curInst` làm block chạy lại từ **instruction thứ hai**: instruction
  đầu bị bỏ qua (block `[jump self]` một instruction "rơi" khỏi cuối block
  → implicit return). Port bug-compat ở `set_frame_edge` (`mir/interpreter.vyn`
  ≈L1633, `inst_index = 1`) và runner resume ở `u->insts[first].next`.
- **Sửa** (`mir/interpreter.vyn`): nhánh `marker >= 0` của `run_function` đặt
  `inst = first` thay vì `u->insts[first].next` → block chạy lại từ instruction
  đầu; `set_frame_edge` giữ marker (nay nghĩa là "cạnh về block đang chạy")
  và comment đổi theo. Không thêm cap/timeout: self-jump đúng nghĩa là vòng
  lặp vô hạn (H53_NOTES §14.4).
- **Fixture**:
  - `selfhost/corpus/interp/h10_I1_selfedge.vyn` - `nextcase here` về chính
    clause → block `[i = i + 1; x = 10 / (i - 2); jump self; jump exit]`;
    `main` không chọn clause 1 nên `--run` vẫn kết thúc. Fixture khoá shape và
    chứng minh fix không đổi đường chạy thường: mọi `.vyn` sinh self-edge chỉ
    có `nextcase`/jump vô điều kiện về chính block, mà dạng đó lặp vô hạn
    dưới **cả hai** semantics, nên khác biệt trước/sau không quan sát được từ
    source.
  - `selfhost/mir/selfedgeprobe.vyn` - probe dựng tay MIR mà frontend **không**
    sinh được (`[i = i + 1; condbranch (i < 3) -> self; exit]`), chạy
    `InterpreterModel.call_by_name` và đòi `main` trả 3. Bằng chứng hành vi:
    stage1 **trước** fix treo (self-edge nhảy tới `condbranch`, `i` đứng ở 1),
    stage1 **sau** fix in `PASS ... returned 3`, exit 0. Lệnh build/run ở đầu
    file probe.
- **Golden**: 1 fixture mới × 10 mode = **12 record**
  (`dump/{lex,tokens,ast,hir,mir,llvm}`, `compile/{c,o}.txt`,
  `compile/{objects,preproc}.tsv`, `interp/{stdout,stderr}.txt`); `corpus.txt`
  +1 (1113 → **1114**); provenance `expected:H10.16`; `~0 -0` - không record
  cũ nào đổi. Record `interp/*` của fixture lặp đúng khuôn 23 fixture cũ: harness
  chạy driver từ thư mục tạm nên `--run` báo `cannot open file` (exit 2) - baseline
  đóng băng vậy từ H9.3; hành vi thật chứng minh bằng probe và bằng `--run` chạy
  từ repo root (`loop_clause(2)=0`, exit 0).
- **Gate**: `build.ps1 -SelfLink -Golden` trên cây của commit → bootstrap OK,
  F2 + self-link identical SHA
  `B021C1A404C23BD73EC9DAE61F8A2C3ECE0C524CC76196BC1D205DDB9A796263`
  (27 220 992 B), golden **13155 checks / 0 failures** (1114 fixture).
  `check_repro.ps1` → PASS (83 artifact: 42 object, 38 `.vym`, 3 executable).
- **Ghi chú**: cây này dựng lại `main` trên **H10.15** (bản trước đặt H10.16
  trên H10.3 nên thiếu H10.4–H10.15); fix độc lập với các mục đó, nên không
  record cũ nào đổi. Seed `vyn-stage0.exe` giữ nguyên bản H10.4: interpreter
  nằm trong compiler nên stage 1 đã mang fix, seed chỉ cần biên dịch được cây
  hiện tại.

### H10.17 - Audit bug loại B và `exceptions.txt`

- **Bug**: không có triệu chứng mới - rà lại hai tuyên bố "port không tái hiện"
  (**B-P5**, **B-R2**) và ngoại lệ golden **H27** trong `exceptions.txt` trước
  khi chốt H10.18.
- **Sửa** (chỉ tài liệu: `ORACLE_BUGS.md`, `LIFETIME_NOTES.md`,
  `golden/exceptions.txt`; không đổi code, không đổi golden):
  - **H27**: `exceptions.txt` chỉ còn header từ H10.9; audit chạy lại
    `--hir`/`--mir` trên `156_struct_partial_init`, `157_struct_empty_init`,
    `160_struct_designated_init` → exit 0, record khớp (`@@ ... 179 0`,
    provenance `expected:H10.9`). Header ghi lại mốc này; ghi chú "Ngoại lệ
    H9.3" ở §4 `ORACLE_BUGS.md` (từng nói gate bỏ so byte cho ba fixture) sửa
    lại cho đúng.
  - **B-P5**: tuyên bố cũ "port parse đúng" là **sai** - `parser.vyn` nhánh
    `lifetime<...> template` gọi `expect("<")` rồi `parse_template_params()`
    đòi `<` lần nữa (`parser.vyn:5377-5384`), tức **cố ý** tái hiện
    double-`<`. Snippet `lifetime<$a> template<typename T> fn` in đúng ba
    chẩn đoán `2:10`, `2:20`,
    `5:1` như `LIFETIME_NOTES.md` §8.4 → B-P5 là loại **A**, chuyển sang bảng
    §1.1 của `ORACLE_BUGS.md`; corpus vẫn **cấm** dạng này.
  - **B-R2**: xác nhận là loại **B** có chủ ý - `std/rt.vyn`
    (`__vyn_fmt_int`/`__vyn_fmt_float`) `malloc` 32/64 B mỗi lần gọi (không có
    static buffer), emitter truyền thẳng kết quả cho `_write` nên corpus không
    giữ hai kết quả; `h10_R2_format_stress` (64 vòng format + print 4 arg) vẫn
    xanh. Giữ nguyên: rò rỉ ~32/64 B mỗi lần format, đổi lại output đúng và
    độc lập.
- **Fixture**: không thêm - dạng B-P5 bị cấm vào corpus (`LIFETIME_NOTES.md`
  §8.4), H27 đã có `156/157/160` là fixture thường.
- **Golden**: không đổi byte nào (`fixtures=1114`, `interp_fixtures=24`).
- **Gate**: `build.ps1 -SelfLink -Golden` trên cây của commit → bootstrap +
  self-link identical SHA
  `C5EBF6E3DBB57F272469C3AA5DEC05343796AF023C0C96AB3CF922094162E91E`
  (27 220 992 B), golden **13155 checks / 0 failures** (1114 fixture).
- **Ghi chú**: phạm vi audit đúng ba mục của PLAN - **B-C3**/**B-C19** không
  rà lại (B-C3 đã có fixture `h10_B-C3_addr_of_struct` chạy trong gate).
  `exceptions.txt` giữ header để mô tả format cho record crash tương lai.

### H10.18 - Audit cuối

- **Bug**: không có triệu chứng mới - mục chốt: rà toàn bộ ID trong
  `ORACLE_BUGS.md` theo **Tiêu chí thoát H10** của `PLAN.md`, chạy
  `check_repro.ps1`, cập nhật README/PLAN/notes.
- **Sửa** (chỉ tài liệu + gate, không đổi code):
  - **ID**: 73 dòng ID, **57 mục loại A** đều có `H10.x` (H29: `H9.x`) ở cột
    Port; M2/P5 là *accepted* có lý do ngay trong dòng, còn lại có fixture hồi
    quy + record golden (`expected:H10.x`); 8 dòng không tham chiếu
    đúng là B-C19 và G1–G15 (loại B/D). 5 mục loại B `accepted` có lý do
    (R2 ở H10.8, B-C3 ở H10.1, B-R2 ở H10.17, C19/B-C19 không tái hiện); H27
    (C) đóng ở H10.9; **M3** xác nhận đã sửa ở H9.4 bằng `--self-link` - mỗi
    gate chạy `[4/4] stage 1 links stage 2 by itself` + `EXE self-link
    identical`; G1–G15 vẫn ngoài scope 0.6.0.
  - **Fixture/golden**: 62 fixture thêm trong H10 (từ `56677e4`) → **62/62**
    có `provenance=...|expected:H10.x`, lý do `H10.1`–`H10.16` (H10.2/H10.8 bị
    H10.9 re-baseline phủ; H10.17 không đổi golden); mọi `H10.x` được
    `ORACLE_BUGS.md` nhắc đều có mục ở file này.
  - **Workaround**: `__vyn_memcpy` không còn ở 5 chỗ codegen
    (`add_module_object`, `add_extra`, `add_cpp_header`, `add_c_header`,
    `hobj`) và `pipeline.vyn` (H29/H10.4), tức không còn workaround bug-compat
    trong mã self-host.
  - **Repro**: `check_repro.ps1` → **REPRO PASS**, 83 artifact (42 object,
    38 `.vym`, 3 executable) byte-identical; SHA
    `4F33E5C200E9A72B00E1355FEC3DC1FC72A99A32447668A6EAABBF6EFF938DDA`
    (stamp `7512a5fa1dd3`; trùng SHA gate dưới đây vì cả hai build ở cùng HEAD).
  - **CI**: dogfood `main` xanh (H10.16 run `46146113178` success; H10.17
    đang chạy khi audit).
  - **Docs**: README cập nhật 1052 → 1114 fixture + bullet bug-compat; PLAN
    thêm dòng **Chốt H10**; `ORACLE_BUGS.md` thêm §9 (bảng audit + kiểm chứng
    tự động); `.github/workflows/selfhost-dogfood.yml` sửa 1052 → 1114;
    `selfhost/dogfood.ps1` thêm banner H9.9 (harness lịch sử, CI không còn gọi).
- **Fixture**: không thêm (audit).
- **Golden**: không đổi byte nào (`fixtures=1114`, `interp_fixtures=24`).
- **Gate**: `build.ps1 -SelfLink -Golden` trên cây của commit → bootstrap +
  self-link SHA
  `4F33E5C200E9A72B00E1355FEC3DC1FC72A99A32447668A6EAABBF6EFF938DDA`
  (27 220 992 B), golden **13155 checks / 0
  failures** (1114 fixture).
- **Ghi chú**: H10 đóng — **0 mục loại A còn mở**. `0.6.0` **chưa** tag ở bước
  này: `-Version` và `buildinfo.vyn` khi đó vẫn `0.5.0`, và bump version là thay
  đổi binary (seed + gate lại) nên để bước riêng khi user yêu cầu.
- **Đóng dấu (2026-12-07, bước `I0`)**: user chốt bump + tag. `buildinfo.vyn:19`,
  default `-Version` (`build.ps1:52`) và hai comment (`:23`, `:40`) sang `0.6.0`;
  ví dụ `bootstrap/README.md:49` và banner `--version` theo đó. Đo lại trên cây
  mới bằng đúng lệnh trên: `BOOTSTRAP PASS`, golden **13815 checks / 0 failures**
  (1167 fixture, 314 link), stage1 == stage2 == self-link
  `AA4DCB24AA1A651E659C76F510E8726FB0707BF359AD943C90822CB7EBCAF7DD`
  (27 271 168 B); `check_repro.ps1` → **REPRO PASS** (83 artifact: 42 object,
  38 `.vym`, 3 exe; stage1 SHA-256 `6C4F188C8E04157267AD8A847B63A24F15AE6BF40369DF91B78EBA304E54F054`,
  khác bản trước vì `--version` baked-in đổi).

## 2. Trạng thái
| Mục | ID | Nội dung | Trạng thái |
|---|---|---|---|
| H10.0 | - | `selfhost/update_golden.ps1` (golden hậu-oracle, provenance) | ✅ |
| H10.1 | B-C3, C19 | `&<local struct>` + record local qua call | ✅ |
| H10.2 | H17, H18, C4, H26 | RAII/dtor: emit 2 lần, `return`, break/continue, aggregate init | ✅ |
| H10.3 | H19 | Borrow-checker lỏng (soundness) | ✅ |
| H10.4 | C1, C18, H29 | Slot theo scope, zero-init đúng điểm, GEP `T**`, xoá workaround memcpy | ✅ |
| H10.5 | C3, C5, C16, C17 | `new`/`delete` + global string trùng | ✅ |
| H10.6 | C2, C7, C8, C10, C11 | IR/ABI: ref arg, IR self-reject, `nullptr`, mangling | ✅ |
| H10.7 | H22, C14, C20, C13, C6 | Literal/format IR (em dash, `-0.0`, octal, label rỗng) | ✅ |
| H10.8 | R1, R2, R3 | Runtime `fmt_float`, buffer dùng chung, `_gcvt` | ✅ |
| H10.9 | H14, H15, H16, H28 | Lifetime IR: call result, `__ret`, return/NRVO, `move` | ✅ |
| H10.10 | H20, H21, H23, H24, H25, C9, C12, C15 | HIR/dump + quirk còn lại | ✅ |
| H10.11 | P1, P2, P3, P4, P7, P5 | Lexer/parser: `>>`, value arg, member template, specialization | ✅ |
| H10.12 | T1, T2, T5, T6, T11 | Template pass 1 | ✅ |
| H10.13 | T3, T4, T7, T8, T9 | Template pass 2 | ✅ |
| H10.14 | T10, T12, T13 | Template pass 3 (pack/concept/non-type) | ✅ |
| H10.15 | M1, M2 | `.vym` escape | ✅ |
| H10.16 | I1 | Interpreter CFG self-edge | ✅ |
| H10.17 | H27, B-P5, B-R2 | Audit bug không tái hiện / ngoại lệ | ✅ |
| H10.18 | - | Audit cuối + `check_repro.ps1` + tag `0.6.0` (user chốt 2026-12-07) | ✅ |
