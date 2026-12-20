# Oracle C++ — bug/quirk phải giữ khi port sang bản Vyn

> **Mục đích.** Bản self-host (`selfhost/**`) được port để **byte-identical** với
> oracle C++ (`src/**`), kể cả khi oracle làm sai. Tài liệu này liệt kê toàn bộ
> bug/quirk đã biết của oracle mà bản Vyn **cố ý tái hiện** (bug-compat), cùng
> các bug oracle mà bản Vyn **không** tái hiện, các input **cấm** dùng trong
> corpus, và các **gap** chưa port.
>
> **Vì sao giữ bug.** Sửa lẻ một bug-compat khi còn gate so với oracle sẽ làm
> gate đỏ mà không chứng minh được gì. Vì vậy mọi bug dưới đây được giữ nguyên
> cho tới khi **không còn gate nào so với oracle** (sau H9.3 golden + H9.5
> bootstrap), rồi mới sửa ở **H10**.
>
> **Trạng thái:** bản nháp 2026-11-18. Nguồn: các `*_NOTES.md` của từng tầng
> (xem cột *Bằng chứng*), đối chiếu trực tiếp `src/**` và `selfhost/**`.

---

## 0. Quy ước

| Ký hiệu | Nghĩa |
|---|---|
| **A** | Bug-compat — bản Vyn **cố ý** tái hiện bug của oracle. |
| **B** | Bản Vyn **không** tái hiện (làm đúng hoặc báo lỗi sạch). |
| **C** | Input **cấm** dùng trong corpus (làm oracle crash). |
| **D** | **Gap** — oracle có, bản Vyn chưa port (không phải bug). |

- **Oracle location**: đường dẫn trong `src/**`. Sau H9.9 thư mục này bị xoá;
  mọi tham chiếu ở đây trỏ tới tag **`0.5-baseline`** (H0.2).
- **Port location**: file trong `selfhost/**` đang giữ hành vi đó. Số dòng là
  ước lượng tại 2026-11-18, dùng tên hàm làm mốc chính.
- **Fix H10**: mục sẽ sửa sau self-host. Mọi fix **phải** cập nhật
  `selfhost/golden/` (H9.3) cùng lúc, nếu không gate golden sẽ đỏ.
- Bug ở `lib/vynrt.c` (runtime C) cũng thuộc phạm vi: file này chỉ bị port sang
  Vyn ở H9.1, nên bug của nó được giữ tới lúc đó.

---

## 1. Bảng tổng hợp theo tầng

### 1.1 Parser / Lexer

| ID | Loại | Triệu chứng | Oracle location | Port location | Bằng chứng |
|---|---|---|---|---|---|
| **P1** | A | `>>` là **một** token, nên template-id lồng nhau (`A<B<C>>`) không parse được | `src/parsing/lexer.cpp:115` | **H10.11**: `parser.vyn` tách `>>` **ảo** khi đóng template-argument list (`gt_split_`), nên `A<B<C>>` parse được mà token stream/`--lex` không đổi | `TEMPLATE_NOTES.md` §10.3; `H10_NOTES.md` H10.11; `h10_P1_nested_template_id` |
| **P2** | A | Template argument **phải là type**; value argument và `f<>()` là parse error | `src/parsing/parser.cpp` (`parseTemplateArgs`) | **H10.11**: `parser.vyn` nhận value argument (literal/bool/`nullptr`/số âm, giữ text trong `AType.base`) và danh sách rỗng `<>` (call `f<>()` rơi về deduction) | `TEMPLATE_NOTES.md` §10.3; `H10_NOTES.md` H10.11; `h10_P2_value_template_arg` |
| **P3** | A | Member function template không được coi là member của struct → parse error | `src/parsing/parser.cpp` (`parseStruct`) | **H10.11**: `parse_struct_members` nhận `template <...> T name(...)` và gắn `tpl_params` vào `AFunction`; HIR tạm bỏ qua method có `tpl_n > 0` (instantiation để T6/T7) | `TEMPLATE_NOTES.md` §10.3; `H10_NOTES.md` H10.11; `h10_P3_member_function_template` |
| **P4** | A | `template <> ...` (explicit specialization) không được parse | `src/parsing/parser.cpp` | **H10.11**: `parse_struct` giữ argument của `template <> struct S<...>` (`AStruct.spec_args/spec_n`); `parse_function`/`parse_fn_trailing` nhận `f<...>` sau tên và đăng ký như overload thường | `TEMPLATE_NOTES.md` §10.3; `H10_NOTES.md` H10.11; `h10_P4_explicit_specialization` |
| **P5** | A | Type C-style (`char`, `double`, `long long`, …) chỉ dùng được dưới `#pragma vyn cnumber`; hậu tố `_t` (`int32_t`) là dạng deprecated nhưng parser vẫn normalize (không phải bug, nhưng corpus phải giữ đúng quy ước) | `src/parsing/parser.cpp`, `src/parsing/preprocessor.cpp` | **H10.11**: giữ nguyên policy — `_t` là **lỗi loại bỏ** (`_t-suffixed type 'int32_t' is removed — use 'int32' instead`), không normalize; fixture khoá chẩn đoán | `PLAN.md` H5.1 (L720-722), `DEPRECATION_TRACKING.md` entry 2; `H10_NOTES.md` H10.11; `h10_P5_removed_t` |
| **P7** | A | Chain type C-style (`int long`) là **mutually exclusive** (`else if`), không cộng dồn keyword; chỉ vào chain khi base còn rỗng | `src/parsing/parser.cpp` | **H10.11**: hành vi đã đúng từ H8.2 (`parse_type` chỉ vào chain khi `base` rỗng); thêm fixture hồi quy, không sửa logic | `H82_NOTES.md` §2 (`pp/define_obj`); `H10_NOTES.md` H10.11; `h10_P7_cstyle_chain_exclusive` |
| **B-P5** | A | `lifetime<$a> template<...> fn` consume `<` **hai lần** → parse error (`expected '<' to start template parameter list`, `expected template parameter name`) | `src/parsing/parser.cpp:789` + `:1649` | **H10.17 audit**: `parser.vyn:5377-5384` (nhánh `lifetime<...> template`) gọi `expect("<")` rồi `parse_template_params()` đòi `<` lần nữa - **cố ý** tái hiện double-`<` để chẩn đoán khớp oracle | `LIFETIME_NOTES.md` §8.4; snippet `lifetime<$a> template<typename T> fn` in đúng 3 lỗi `2:10`/`2:20`/`5:1`; corpus **cấm** dạng này |

### 1.2 HIR — template / semantic

B1–B13 là bug template của oracle, port **tái hiện nguyên văn**. Chi tiết đầy
đủ (vị trí + fixture) ở `selfhost/hir/TEMPLATE_NOTES.md` §10.2.

> Đánh số **T1–T13** (không dùng `H` để tránh trùng với milestone **H10** —
> mục sửa bug sau self-host).

| ID | Oracle bug | Oracle location | Port location | Bằng chứng |
|---|---|---|---|---|
| **T1** (B1) | Khai báo local kiểu `T` trong function template **không** được thay thế | `hir_builder.cpp:503-505` (`currentTypeMapping_` rỗng cho function template) | **H10.12**: `instantiate_template` giữ `gmap_base_` trong lúc build body, nên `resolve_alias` thay `T` ở local/return y như struct template | `TEMPLATE_NOTES.md` §3 (C10), `H10_NOTES.md` H10.12, `h10_T1_local_T` |
| **T2** (B2) | Template gọi template khác với argument tường minh **không** thay thế argument | cùng gốc T1 | **H10.12**: explicit arg ở call site được thay bằng mapping đang active, `id<T>(x)` → `id<int32_t>` | `TEMPLATE_NOTES.md` §3 (C11), `H10_NOTES.md` H10.12, `h10_T2_nested_explicit_arg` |
| **T3** (B3) | `sizeof`/`alignof` của template-id trả **4** (fallback) thay vì layout thật | `hir_builder.cpp:480` (`typeSize` fallback) | **H10.13**: `build_expr` kind 18/19 gọi `resolve_template_struct_type` trước `type_size`/`type_align` | `TEMPLATE_NOTES.md` §10.2 (B3), `H10_NOTES.md` H10.13, `h10_T3_sizeof_template_id` |
| **T4** (B4) | Struct-template specialization **mất base class** | `hir_builder.cpp:5442-5448` | **H10.13**: `instantiate_struct_template` thay và chép base vào `rec.bstart/nbases`; `layout_spec` xếp base subobject (size/align/poly) và export vào `u.bnames` | `TEMPLATE_NOTES.md` §10.2 (B4), `H10_NOTES.md` H10.13, `h10_T4_base_class` |
| **T5** (B5) | `const`/pointer qualifier của type cụ thể bị mất khi thay vào tham số `T` | `substituteType` | **H10.12**: `substitute_type` cộng qualifier của usage site vào type cụ thể (giữ const/pointer) thay vì ghi đè | `TEMPLATE_NOTES.md` §5, `H10_NOTES.md` H10.12, `h10_T5_qualifier_substitution` |
| **T6** (B6) | `T` suy ra từ integer literal là `int`, không phải `int32_t` | `intType()` = `"int"` | **H10.12**: `deduce_template_args` chuẩn hoá `int` (type của literal) thành `int32_t`, nên specialization là `f<int32_t>` | `TEMPLATE_NOTES.md` §3 (C03), `H10_NOTES.md` H10.12, `h10_T6_deduce_int32` |
| **T7** (B7) | Template argument thừa được chấp nhận im lặng; tên mangled chứa chúng | `instantiateTemplate` map `min(#params,#args)` | **H10.13**: function/struct template từ chối `n > tpl_n` (không variadic) bằng `too many template arguments for 'X'` | `TEMPLATE_NOTES.md` §10.2 (B7), `H10_NOTES.md` H10.13, `h10_T7_extra_template_args` |
| **T8** (B8) | Hai template cùng tên: cái sau **thay** cái trước (không overload) | `templates_` key theo tên | **H10.13**: `register_template` giữ mọi khai báo; `find_template_explicit_call`/`find_template_call` chọn theo số argument tường minh và arity của call | `TEMPLATE_NOTES.md` §10.2 (B8), `H10_NOTES.md` H10.13, `h10_T8_template_overload` |
| **T9** (B9) | `Box<T>` là **kiểu tham số** không bao giờ resolve → mọi call mismatch | `instantiateTemplate` không gọi `resolveTemplateStructType` trên param | **H10.13**: return/param/pack type sau khi thay đều qua `resolve_template_struct_type` | `TEMPLATE_NOTES.md` §10.2 (B9), `H10_NOTES.md` H10.13, `h10_T9_param_template_id` |
| **T10** (B10) | Pack expansion trong call (`f(args...)`) hỏng | pack name không phải scope name | **H10.14**: pattern được build lại cho từng phần tử pack với `fold_pack_name_`/`fold_elem_name_`, nên `f(args...)` truyền `__args0`, `__args1`, ... | `TEMPLATE_NOTES.md` §10.2 (B10), `H10_NOTES.md` H10.14, `h10_T10_pack_call_expansion` |
| **T11** (B11) | `currentTypeMapping_` được set khi instantiate **struct** nhưng không khi **function** | `hir_builder.cpp:5460` vs `:4995` | **H10.12**: function-template instantiation set `gmap_base_` giống struct; nhánh struct không đổi | `TEMPLATE_NOTES.md` §3 (C11 vs p76), `H10_NOTES.md` H10.12, `05_struct_calls_template` |
| **T12** (B12) | Concept name không tồn tại được coi là **thỏa** im lặng | `hir_builder.cpp:4838-4841` | **H10.14**: `check_constraint` báo `unknown concept 'X'` rồi trả false (kèm `failed to instantiate template`) | `TEMPLATE_NOTES.md` §10.2 (B12), `H10_NOTES.md` H10.14, `h10_T12_unknown_concept` |
| **T13** (B13) | Non-type template parameter **không** bao giờ được bind | `instantiateTemplate` chỉ map param `isTypename` | **H10.14**: bảng binding `nt_*` giữ (name, text, type); `build_ident` phát literal từ text; argument không phải hằng ⇒ `template argument for non-type parameter 'N' must be a constant` | `TEMPLATE_NOTES.md` §10.2 (B13), `H10_NOTES.md` H10.14, `h10_T13_nontype_param`, `e_nontype_type_arg` |

### 1.3 HIR — lifetime / borrow / dump

| ID | Loại | Triệu chứng | Oracle location | Port location | Bằng chứng |
|---|---|---|---|---|---|
| **H14** | A | Lifetime của **mọi** call result bị ép `Unknown` (dòng gán `Unknown` đè lên `Named`) | `src/mir/mir_builder.cpp:595-603` | **H10.9**: `ex_call` chỉ ép `Unknown` cho call **virtual**; pointer-return lấy `lt_ret` của callee → `Named`, không khai báo → `Unknown`, non-pointer → `None`. HIR call mang `HExpr.retlt` (từ `fn_retlt`) | `LIFETIME_NOTES.md` §8.1, `H10_NOTES.md` H10.9, `h10_H14_call_lifetime` |
| **H15** | A | Type của temp `__ret` là type của **biểu thức**, không phải return type (`fn widen(int32)->int64` → `decl int32_t __ret`) | `hir_builder.cpp` (`buildReturn`) | **H10.9**: `build_return` khai báo `__ret` (và `d.type`/ident thay thế) bằng `rt` — return type — thay vì `ve.type` | `LIFETIME_NOTES.md` §8.2, `H10_NOTES.md` H10.9, `h10_H15_ret_type` |
| **H16** | A | `return <local>` chỉ so **base type** (không so đủ type) → widening `int32→int64` sinh `__ret`; NRVO cũng so base nên local **không** được đánh dấu transferred | `hir_builder.cpp:1757-1765` | **H10.9**: cả NRVO (`mark_returned_local`) và `plain_local` dùng `same_type(ve.type, rt)` (vẫn loại `is_ref`) | `LIFETIME_NOTES.md` §8.3, `H10_NOTES.md` H10.9, `h10_H16_return_local` |
| **H17** | A | Destructor của **outer scope** bị emit **hai lần**: `emitDtorCalls()` đi hết các scope tới `dtorBaseline_`, nhưng chỉ `dtorStacks_.back()` bị clear | `hir_builder.cpp:1836-1839` | `hir_builder.vyn`: **H10.2** bỏ clear, `build_compound` không emit dtor cuối block khi câu lệnh cuối là terminator | `LIFETIME_NOTES.md` §8.5, `H10_NOTES.md` H10.2, `h10_H17_nested_return` |
| **H18** | A | `return` **đầu tiên** trong một scope clear danh sách dtor của scope đó → `return` **thứ hai** cùng scope không có dtor **và** không có temp `__ret` | `hir_builder.cpp` (`buildReturn`, `dtorStacks_.back().clear()`) | `hir_builder.vyn` `build_return`: **H10.2** giữ danh sách dtor (lexical), mỗi `return` tự emit + tạo `__ret` | `LIFETIME_NOTES.md` §8.6, `H10_NOTES.md` H10.2, `h10_H18_two_returns` |
| **H19** | A | Borrow-checker có lỗ hổng: ghi qua biến đang borrow, dùng sau destroy, bind ref vào temp **không** bị báo; `checkStore` gần như không tới được ngoài `unsafe`; `unsafe` tắt **mọi** check | `hir_builder.cpp` (borrow/lifetime) | `mir/mir_builder.vyn`: **H10.3** thêm `check_assign_borrow` (gán/`++`/`--`/compound khi đang borrow) và `check_ref_binding` (ref buộc vào temp); gọi từ `ex_assign`, `ex_unary`, `st_decl`; `checkStore` giữ nguyên bypass `unsafe` | `LIFETIME_NOTES.md` §8.7, `H10_NOTES.md` H10.3, `h10_H19_assign_while_borrowed`, `h10_H19_write_forms`, `h10_H19_ref_to_temp`, `h10_H19_use_after_destroy`, `h10_H19_unsafe_escape` |
| **H20** | A | `--ast` dump **mất thông tin**: in `fn.attrs`/`param.attrs` nhưng **không** in `declaredLifetimes`, `returnLifetime`, `param.lifetime` → native `$a` vô hình | `src/app/main.cpp:331-356` (`dumpAst`) | **H10.10**: `selfhost/parsing/ast.vyn` `emit()` in `lifetimes:`/`return lifetime:` của function và `[lt:a]` của param (cùng format với HIR dump); legacy vẫn là attribute | `LIFETIME_NOTES.md` §8.8; `H10_NOTES.md` H10.10; `h10_H20_ast_lifetime` |
| **H21** | A | Legacy `[[vyn::lt_ret(x)]]` **thắng** native `$a`, dù comment trong code nói ngược lại. Tái hiện **code**, không tái hiện comment | `hir_builder.cpp:244` | **H10.10**: giữ nguyên precedence (legacy thắng native); thêm fixture hồi quy vì code đã đúng | `LIFETIME_NOTES.md` §8.9, §4.2; `H10_NOTES.md` H10.10; `h10_H21_legacy_ret_wins` |
| **H22** | A | Em dash (U+2014) trong output là **mojibake**: viết em dash thật vào `.vyn`, toolchain tái hiện đúng byte của oracle | `src/**` (encode output) | `selfhost/codegen/emitter.vyn` (decode/escape): **H10.7** giữ raw UTF-8 ở cả diagnostic lẫn `@.str.N` (`\E2\80\94`); fixture `h10_H22_em_dash` kiểm tra stdout qua link/run | `LIFETIME_NOTES.md` §8.10, §3.4, §6; `H10_NOTES.md` H10.7 |
| **H23** | A | `consteval` **không** có runtime representation → bị bỏ qua ở cả vòng declare lẫn definition | `codegen.cpp:2674`, `:2695` | **H10.10**: `emitter.vyn` emit `consteval` như function thường (declare + definition); call không fold có định nghĩa thay vì undefined symbol. `is_consteval` vẫn giữ trong MIR | `H82_NOTES.md` §2; `H10_NOTES.md` H10.10; `h10_H23_consteval_emit` |
| **H24** | A | `move(x)` chỉ là pass-through khi callee **không** có MIR entry; overload `move` do người dùng định nghĩa vẫn là call thật | `codegen.cpp:1539` | **H10.10**: hành vi đã đúng từ H8.2; thêm fixture hồi quy (`move` overload là call thật) | `H82_NOTES.md` §2; `H10_NOTES.md` H10.10; `h10_H24_move_overload` |
| **H25** | A | `sizeof(<biểu thức>)` và `switch` trên `enum` bị oracle **từ chối** (không phải parse error mà là lỗi tầng sau) | `src/hir/**` | **H10.10**: `parser.vyn` nhận `sizeof(expr)` (kind 18, `flag=1`, giữ operand ở `a`); `hir_builder.vyn` fold size từ type của operand và `is_switch_integral` nhận enum | `PLAN.md` H5.1 (L720-721); `H10_NOTES.md` H10.10; `h10_H25_sizeof_expr_enum_switch` |
| **H26** | A | `T x = {...}` (aggregate init) **bypass** constructor nhưng **vẫn** record destructor | `hir_builder.cpp` (`buildVarDecl`) | `hir_builder.vyn` `build_decl`: **H10.2** nhận đúng init-list (kind 19) và không `record_dtor_var` khi aggregate đã bypass ctor | `H62_NOTES.md` (RAII, L2516), `H10_NOTES.md` H10.2, `h10_H26_agg_ctor_dtor` |
| **H27** | C | `--hir`/`--mir` **crash** `0xC0000005` (`exit -1073741819`) trên init-list có phần tử `<zero-init>` do HIR builder sinh ra: oracle lưu `nullptr` trong `elements` rồi `dumpHirExpr`/`buildExpr` dereference | `src/app/main.cpp` (`dumpHirExpr` InitList), `src/mir/mir_builder.cpp` (`buildExpr` InitList) | `selfhost/hir/hir.vyn`, `selfhost/mir/mir.vyn` (in `<zero-init>` / bỏ qua, **không** crash). **H10.9** full re-baseline đã đóng băng output port cho 3 fixture này, nên `exceptions.txt` chỉ còn header; **H10.17 audit**: chạy lại cả ba, `--hir`/`--mir` exit 0 và record khớp byte | `h10_H14_call_lifetime` (H10.9); `156_struct_partial_init`, `157_struct_empty_init`, `160_struct_designated_init` exit 0 trong `dump/hir.txt`/`dump/mir.txt` |
| **H28** | A | `move(x)` giữ lifetime `None`: `out->lifetime = arg->lifetime` chạy **sau** `call.args.push_back(std::move(arg))`, nên `if (arg)` false và call không có `[lt: ...]` trong `--mir` | `src/mir/mir_builder.cpp:578-583` | **H10.9**: `ex_call` copy `lt`/`ltname` của operand sau khi mark moved-out (thay vì luôn `None`) | `H10_NOTES.md` H10.9, `h10_H28_move_lifetime`, `codegen/245_move_pointer`, `hir/move/54_lifetime_param_moved` |
| **H29** | A | Ghi qua **phần tử con trỏ** (`p[i] = x` với `p` là `T**`) emit GEP **không scale**: `getelementptr i8, ptr %p, iN k` (dùng `llvmElemType`) trong khi đọc `p[i]` emit `getelementptr ptr` (dùng `llvmType`) → offset `k` thay vì `k*8`. **Sai bộ nhớ ở machine-code**, không lộ ra trong dump IR so sánh được | `codegen.cpp:1046-1063` (`lowerLValue` Index, `llvmElemType` tại `:255-260`); đọc đúng ở `:1742-1765` | **H10.4**: `selfhost/codegen/emitter.vyn` `lower_index_addr` dùng `llvmType(e.type)` cho cả hai đường; workaround `__vyn_memcpy` đã xoá khỏi `selfhost/codegen/codegen.vyn` (`add_module_object`/`add_extra`/`add_cpp_header`/`add_c_header`/`hobj`) và `selfhost/app/pipeline.vyn` | `H9_NOTES.md` §H9.4; `H10_NOTES.md` H10.4; `h10_H29_pointer_store` |

### 1.4 Codegen / IR

| ID | Loại | Triệu chứng | Oracle location | Port location | Bằng chứng |
|---|---|---|---|---|---|
| **C1** | A | Slot biến local khoá theo **tên** (không có scope): hai local cùng tên ở scope khác nhau dùng chung một `alloca`, **last-wins** | `codegen.cpp:2503-2526` | **H10.4**: `selfhost/mir/mir_builder.vyn` gán **binding id** cho từng khai báo (tham số id âm) và ghi vào `alloca.b`/`expr.b`; `selfhost/codegen/emitter.vyn` tra slot theo id (fallback theo lịch sử khai báo cho dtor do HIR tạo sau khi scope đã đóng) | `MIR_NOTES.md` §11.6; `H10_NOTES.md` H10.4; `h10_C1_slot_shadow` |
| **C2** | A | `sext ptr` / `fpext ptr` cho **reference argument** (`io::print(x)` với `x` là `T&`) — IR không hợp lệ nhưng được emit | `codegen.cpp` (`lowerCall` ref args) | **H10.6**: `emitter.vyn` `lower_io_arg` dùng kiểu **referent** (`llvm_type(at, 1)`) vì `lower_expr` đã load giá trị; chỉ còn `sext i32`/`fpext float`. `103_print_ref`, `104_print_ref_float`, `249_std_vector` nay link/run được | `H62_NOTES.md`; `H10_NOTES.md` H10.6; `h10_C2_print_ref` |
| **C3** | A | `new T(args)` chỉ **store `args[0]`** (bỏ các arg còn lại) rồi coi là `T` | `codegen.cpp` (`lowerExpr` New) | **H10.5**: `emitter.vyn` `lower_new` zero-init cả struct rồi store **từng field** (đúng thứ tự args, có cast); scalar vẫn store một giá trị. `137_new_struct`, `143_new_multiarg`, `152_new_struct_i8` từ chỗ linker từ chối IR nay chạy đúng | `H62_NOTES.md`; `H10_NOTES.md` H10.5; `h10_C3_new_struct_args` |
| **C4** | A | `break`/`continue`/`nextcase` viết trong `if` lồng **không** chạy dtor của loop body — chỉ dtor của scope **trong cùng** | `hir_builder.cpp` (`dtorStacks_.back()`) | `hir_builder.vyn` `wrap_scope_dtors`: **H10.2** theo dõi `jscope_`/`nscope_` và destroy mọi scope tới đích của jump | `H62_NOTES.md`, `H10_NOTES.md` H10.2, `h10_C4_break_nested` |
| **C5** | A | **Global trùng lặp**: `io::print("hi")` sinh **hai** `@.str.N` (`@.str.0` từ pre-pass, `@.str.1` từ segment) vì hai map key khác nhau (`"1:"+bytes` vs raw bytes) | `codegen.cpp` (`stringList_`, `collectExpr` vs `internCString`) | **H10.5**: `emitter.vyn` chỉ còn **một** bảng intern khoá theo raw bytes (`intern_cstring`), dùng chung cho pre-pass, segment format và panic message; `@.str.N` không còn trùng | `H62_NOTES.md` §20; `H10_NOTES.md` H10.5; `h10_C5_string_dedup` |
| **C6** | A | Quirk format IR: empty struct in `{  }` (hai dấu cách), có dòng trống, struct **không dùng** vẫn được in | `codegen.cpp` (struct/global emission) | `emitter.vyn` `emit_struct_defs`: **H10.7** in `{}` cho struct rỗng và chỉ in struct được type trong thân hàm/chữ ký dùng tới (đóng closure qua field); fixture `h10_C6_unused_struct` | `H62_NOTES.md` §28.5, `H10_NOTES.md` H10.7 |
| **C7** | A | 7 fixture mà `vyn -c` **từ chối IR do chính nó sinh ra**; port phải fail với stderr **byte-identical** | `codegen.cpp` (LLVM parse/verify) | `selfhost/codegen/objdrive.vyn`. **H10.5** sửa 3 fixture (`137_new_struct`, `143_new_multiarg`, `152_new_struct_i8`) bằng C3; **H10.6** sửa 4 fixture còn lại: `103_print_ref`, `104_print_ref_float` bằng C2, `186_vyn_print_explicit`, `190_vyn_print_decl_order` bằng symbol `vyn_print_*` (một `_`, khớp declare thay vì `vyn__print_*`) + 8 hàm `vyn_print_*` trong `std/rt.vyn` — cả 7 nay `-c` + link/run thành công | `H63_NOTES.md` §7; `H10_NOTES.md` H10.5/H10.6 |
| **C8** | A | `nullptr` literal (không có `_t`) rơi vào nhánh base lạ → **`i8`**, không phải `ptr` (`auto a = nullptr` cấp `i8`) | `codegen.cpp:227`, `:239` | **H10.6**: `emitter.vyn` `llvm_type` trả `ptr` cho cả `nullptr` lẫn `nullptr_t`; `auto a = nullptr` nay là `alloca ptr` + `store ptr null` | `H82_NOTES.md` §2; `H10_NOTES.md` H10.6; `h10_C8_nullptr_literal` |
| **C9** | A | `is_fp_ir` xét theo **spelling base**, không theo type thật | `codegen.cpp` (`isFpIr`) | **H10.10**: `find_call_target` phân loại float bằng `is_float_base(at.base)`/`is_float_base(pt.base)` (type thật) thay vì `is_fp_ir` | `H82_NOTES.md` §2; `H10_NOTES.md` H10.10; `h10_C9_fp_overload` |
| **C10** | A | `msvcMangleType` **không có nhánh array** → array mangle như element type (`int32_t[4]` → `H`) | `codegen.cpp` (`msvcMangleType`) | **H10.6**: `emitter.vyn` `emit_mangle_type` mangle array như **pointer** (`PAV`), khớp array-to-pointer decay ở call site; `int32_t[4]` không còn đụng `H` của scalar | `H82_NOTES.md` §2; `H10_NOTES.md` H10.6; `hir/template/01_deduce_array`, `h10_C10_array_mangle` |
| **C11** | A | Symbol chưa resolve dùng mangling fallback `?<name>@@YHX@Z` | `codegen.cpp` (`msvcMangleFunction`) | **H10.6**: `emitter.vyn` `emit_unresolved_symbol` mangle theo **signature tại call site** (kiểu trả về + từng arg) và `emit()` phát thêm `declare` khớp; `?<name>@@YHX@Z` không còn xuất hiện, IR hợp lệ | `H82_NOTES.md` §2; `H10_NOTES.md` H10.6; `hir/template/05_specid_call_without_constructor`, `h10_C11_unresolved_decl` |
| **C12** | A | `emit()` **tiếp tục** sau lỗi (không dừng module) | `codegen.cpp` (`emit`) | **H10.10**: `emitter.vyn` dừng vòng definition ngay sau function lỗi (`failed_ != 0` → return 1) và dừng block sau instruction lỗi | `H82_NOTES.md` §2; `H10_NOTES.md` H10.10; `h10_C12_emit_stops` |
| **C13** | A | Có trường hợp emit `br label %` với **label rỗng** | `codegen.cpp` | `emitter.vyn` + `mir_builder.vyn`: **H10.7** `continue` trong switch nhắm loop ngoài (`loop_continue_target`), emitter bỏ nhánh có target âm; fixture `h10_C13_switch_continue` | `H82_NOTES.md` §2, `H10_NOTES.md` H10.7 |
| **C14** | A | `-0.0` **giữ dấu** (`std::to_string(-0.0)` = `"-0.000000"`; `-0.0 < 0.0` là false nên phải tự dò dấu) | `codegen.cpp` (float literal) | `emitter.vyn` `emit_double_lit`: **H10.7** chuẩn hoá `-0.0` thành `0.000000`; fixture `h10_C14_negative_zero` | `H82_NOTES.md` §2, `H10_NOTES.md` H10.7 |
| **C15** | A | Biểu thức **không assignable** rơi xuống `lowerLValue` → in `expression is not assignable [nodeIdx=… type.base=… isRef=…]` rồi lower thành literal `null` (D1-debug fallthrough) | `codegen.cpp:1106-1116` | **H10.10**: `emitter.vyn` materialize non-lvalue bound vào ref param (`arg_is_lvalue`/`materialize_arg`) thay vì fallthrough; `lower_lvalue` vẫn báo lỗi cho lvalue thật sai và block dừng sau lỗi | `H62_NOTES.md`; `H10_NOTES.md` H10.10; `h10_C15_ref_bind_temp` |
| **C16** | A | `collectExpr` **không** recurse vào argument của `new` và operand của `delete` → string literal/`io::print` bên trong không được pre-collect, global intern muộn, io runtime không emit | `codegen.cpp` (`collectExpr` New/Delete) | **H10.5**: `emitter.vyn` `collect_expr` kind 15 duyệt mọi arg, kind 16 duyệt operand; literal trong `new` arg có global + io runtime đúng | `H62_NOTES.md`; `H10_NOTES.md` H10.5; `h10_C16_new_arg_string` |
| **C17** | A | `@__vyn_alloc`/`@__vyn_free` được suppress trùng: chỉ emit một lần dù nhiều `new`/`delete` | `codegen.cpp` (declare emission) | **H10.5**: giữ dedup (một cặp `declare` cho cả module, kể cả nhiều hàm); khoá bằng fixture IR `h10_C17_alloc_decl_once` | `H62_NOTES.md`; `H10_NOTES.md` H10.5 |
| **C18** | A | Struct local chưa khởi tạo được **zero-init** tại điểm khai báo (không phải ở entry) | `codegen.cpp` (`alloca` hoist) | `emitter.vyn` ≈L4556; **H10.4** khoá bằng fixture IR `h10_C18_zero_init_decl` | `H62_NOTES.md`; `H10_NOTES.md` H10.4 |
| **C19** | B | Record local **còn sống** khi gọi hàm trả record theo giá trị bị codegen làm hỏng khung stack (`setDataLayout("")`) | `codegen.cpp:2763` | `selfhost/codegen/codegen.vyn`: module layout lấy từ TargetMachine **trước** `emit_to_file` (không tái hiện); fixture `h10_C19_record_across_call` (H10.1) | `MIR_NOTES.md` §11.6, `H10_NOTES.md` H10.1 |
| **C20** | A | Octal escape trong string literal: `"\101"` → byte `0x01`, `"\1"` → `0x00` (bộ đọc bắt đầu từ chữ số mà `switch` đã tiêu thụ) | `codegen.cpp` (`readOctalEscape`) | `emitter.vyn` `decode_body`: **H10.7** đọc đủ tối đa 3 chữ số kể cả chữ số đầu (`"\101"` → `A`, `"\1"` → `0x01`); fixture `h10_C20_octal_escape` | `H62_NOTES.md` §19, `H10_NOTES.md` H10.7 |

### 1.5 Runtime (`lib/vynrt.c` — port sang Vyn ở H9.1)

| ID | Loại | Triệu chứng | Oracle location | Port location | Bằng chứng |
|---|---|---|---|---|---|
| **R1** | A | `__vyn_fmt_float` dùng `_gcvt(v, 15)` nên `2.0` in thành `"2."` (mất chữ số thập phân) | `lib/vynrt.c:71-82` | `std/rt.vyn` `__vyn_fmt_float`: **H10.8** chèn `0` sau dấu chấm treo (`2.` → `2.0`, `1.e+020` → `1.0e+020`), giữ nguyên phần còn lại của `_gcvt`; fixture `h10_R1_float_format` (link/run) | `MIR_NOTES.md` §11.8, `H10_NOTES.md` H10.8 |
| **R2** | A → **B** | `__vyn_fmt_int`/`__vyn_fmt_float` trả con trỏ tới **static buffer dùng chung**, bị ghi đè ở lần gọi kế tiếp | `lib/vynrt.c:61-63`, `:65-69` | `std/rt.vyn`: **H10.8** giữ cách cấp **buffer mới** mỗi lần gọi (hai kết quả độc lập); stress fixture `h10_R2_format_stress` format 64 vòng + nhiều arg; xem §3 `B-R2` | `lib/vynrt.c` comment, `H10_NOTES.md` H10.8 |
| **R3** | ghi chú | `_gcvt` được chọn vì `snprintf("%g", dbl)` hỏng ABI varargs double dưới LLJIT trên Windows x64. Khi port sang Vyn phải giữ **cùng output byte** | `lib/vynrt.c:74-77` | `std/rt.vyn` `__vyn_fmt_float`: **H10.8** giữ `_gcvt` (non-variadic, tránh bug ABI) và chỉ vá dấu chấm; byte của mọi chữ số khác không đổi | `lib/vynrt.c` comment, `H10_NOTES.md` H10.8 |

### 1.6 Interpreter

| ID | Loại | Triệu chứng | Oracle location | Port location | Bằng chứng |
|---|---|---|---|---|---|
| **I1** | A | CFG **self-edge**: `execInst` reset `curInst = 0`, rồi `execBlock` `++` → lần chạy lại bắt đầu ở **instruction thứ hai** của block, không phải đầu | `interpreter.cpp:162-171` | `selfhost/mir/interpreter.vyn` `run_function`: **H10.16** chạy lại block từ instruction đầu (`inst = first`); `set_frame_edge` ≈L1633 giữ marker `inst_index = 1` | `H10_NOTES.md` H10.16, `selfhost/mir/selfedgeprobe.vyn`, `h10_I1_selfedge` |

### 1.7 Module I/O, driver, linker

| ID | Loại | Triệu chứng | Oracle location | Port location | Bằng chứng |
|---|---|---|---|---|---|
| **M1** | A | `.vym`: return type của **free function** ghi **không escape**, trong khi `type()` escape cả tên gốc → `long long` thành `long\slong` | `module_io.cpp:132` | **H10.15**: `func()` dùng `type(f.ret)` như mọi type khác (bỏ `type_raw`); reader vẫn `unesc(rets)` nên đọc lại đúng. Trước fix, dòng `func widen long long 1 ...` bị `cur.tok()` cắt tại space → ret `long`, `nparams` = 0, các cờ lệch | `H81_NOTES.md` §6, `H10_NOTES.md` H10.15, `17_export_long_long` |
| **M2** | A (đã đóng) | `serializeType` escape **cả chuỗi type** (kể cả tên gốc), nên type C-style có dấu cách bị escape (`long\slong`) | `module_io.cpp` (`escape(serializeType(...))`) | **Đã đóng ở O5-D3 (2026-12-20; hết hạn O3).** Oracle `serializeType` không còn: `selfhost/parsing/module_io.vyn` `type()` escape tên gốc ở **mọi** vị trí (field/param/method/return/tpl arg) và reader `unesc` tương ứng, vì format `.vym` phân tách token bằng space; M1 (return type free function) đã sửa ở H10.15 nên format đồng nhất. Không phải bug-compat — mục **biến mất** chứ không phải "sửa". Kiểm chứng: `17_export_long_long.vyn` golden xanh (11 check, 0 failures) với driver stage 1 `C17C742B…`; `O_NOTES.md` §O5 | `H73_NOTES.md` §2, `H10_NOTES.md` H10.15, `17_export_long_long` |
| **M3** | D | `Linker::link_text` **không** passthrough `-l`/`-L`/`-Wl,` → không thể tự link chính compiler | `codegen.cpp:2830-2860` | `selfhost/codegen/codegen.vyn` `Linker` (`set_self_link`/`collect_self_link`, H9.4) | `PLAN.md` H9.4 — **đã sửa** bằng cờ `--self-link`, không phải bug-compat |

### 1.8 Olympia — bug phát hiện trong đợt trả nợ (chưa sửa)

| ID | Loại | Triệu chứng | Nơi | Trạng thái / bằng chứng |
|---|---|---|---|---|
| **O5-D1** | bug (pre-existing) | Driver stage 1 crash `-1073741819` khi `-c` trên `selfhost/codegen/cgdrive.vyn` **sau** khi đã ghi `.obj` (~15 KB, không có `error:`); teardown crash, không phải lỗi biên dịch | `selfhost/mir/mir_builder.vyn:694` (cấp `mu.fns`), `selfhost/mir/mir.vyn` (`MFunction`) | **Đã sửa (2026-12-20)** — commit `22d2645` (stride), `b735375` (comment). Nguyên nhân gốc: `MFunction` thực tế **168 byte** (mười lăm field 8 byte + `AType` 48 byte; `is_consteval` thêm từ H8.2), nhưng `MirBuilder.setup` cấp `this.mu.fns` với stride **160**. Với `cgdrive.vyn` (~1 200 hàm, `fn_cap` 1 215), các `fns[i]` cuối ghi quá đệm sang chunk kế tiếp của arena, xoá header chunk chứa `pm_lt_`/`pm_ltn_` (`next_`/`cap_`/`used_` = 0); `release() -> mb_.release() -> arena_.free_all()` đi theo `next_` rác → crash. Kiểm chứng với driver stage 1 dựng lại: `cgdrive.vyn -c` exit 0, `.obj` 15 374 B SHA256 `8CAF67A61110E53FFA6BAF5305E42361C5AB68A37E4B6BD99A5477C4C0BCB984`; `o5_borrow.ps1` R-ref 44/45, **0 teardown-crash**; `audit_unsafe.ps1 -Corpus selfhost` báo `files=31 failed=0 crashed=0`; golden 1 188 fixture / 14 052 check / 0 lỗi, bootstrap stage1==stage2 `827B1639…`, `check_repro.ps1` REPRO PASS (stage 1 `D199E7FA…`), `o0_audit.ps1 -Check` OK. Ghi chi tiết ở `O_NOTES.md` §O5 |
| **O5-D2** | bug (pre-existing) | Parser từ chối `std/start.vyn`: `export extern "C" int32 main()` tại `:21:8` → `expected a declaration after 'export'` | `selfhost/parsing/parser.vyn` (`parse_export`), `selfhost/codegen/emitter.vyn` (`emit_fn_symbol`/`emit_entry_point`) | **Đã sửa (2026-12-20)** — commit `aa375ac` (parser), `2a772e6` (emitter), `3e6911b` (fixture), `847922a` (golden), `d745784` (gate). `parse_export` có nhánh `extern "C"` dùng `parse_extern_c` và đánh dấu mọi hàm mới là export; emitter giữ tên C (kể cả `main`) và không sinh wrapper khi `main` là `extern "C"`. Kiểm chứng: `std/start.vyn -c` exit 0 (`.obj` 569 B, `.vym` 55 B); `o5_borrow.ps1` R-ref **45/45**, 0 refused; `audit_unsafe.ps1 -Corpus std` `files=14 failed=0 crashed=0`; golden 1 189 fixture / 14 063 check / 0 lỗi; `check_repro.ps1` REPRO PASS (stage 1 `544EEA4F…`); `o0_audit.ps1 -Check` OK; coverage 56.33 %. Ghi chi tiết ở `O_NOTES.md` §O5 |
| **O5-D3** | giới hạn (pre-existing) | Parser không nhận overload method theo `const`: `T& get()` + `const T& get() const` bị coi là trùng/ambiguous (`parse_method_tail()` ăn `const` sau danh sách tham số nhưng `this` không có cờ const); method trả `const T&` không thể `return this.get();` | `selfhost/parsing/parser.vyn`, `selfhost/parsing/module_io.vyn`, `selfhost/hir/hir_builder.vyn`, `selfhost/mir/mir_builder.vyn`, `selfhost/codegen/emitter.vyn` | **Đã sửa (2026-12-20)**. Parser lưu cờ `const` của method trong side-table `mconst_` song song `mpool_` (`AFunction` không thêm field; `push_method` trả index), `parse_method_tail()` đặt cờ khi gặp `const` sau danh sách tham số; `module_io` ghi/đọc suffix `#c` (`ModMethod` 128 byte, `from_parser` dùng `method_const_at`, `pipeline.merge_unit` chép cờ). HIR đặt `this` thành `const S&`, `rank_overload` xếp hạng receiver (+100 khớp const, +90 method const trên receiver mutable, từ chối method non-const cho receiver const kể cả khi chỉ có một overload) và `build_member` truyền `is_const` cho kiểu kết quả; `build_method_signature`/body dùng cờ từ `method_const_at`. Emitter mangle `this` const thành `ABV` (mutable `AAV`). MIR `ex_call` lấy lifetime kết quả từ receiver nên `return this.get();` qua được lifetime check. Tiện thể sửa stride `HFunction` 168→176, `HExpr` 152→160 (lệch từ I1d-10/H10.9). `std/{unique_ptr,vector,slice,hash_map}.vyn` chuyển sang overload cùng tên (`get`, `operator*`, `operator[]` + bản `const`). Fixture mới `o5d3_const_overload.vyn`; `o5_borrow.ps1` kiểm mangle `AAV`/`ABV`, chặn ghi field trong method const và từ chối receiver const gọi method non-const; ghi ở `spec/ownership.md` §3.3.2/§7.6, `docs/Ownership/Borrowing_and_Lifetimes.md` §5, `O_NOTES.md` §O5 |

---

## 2. Ghi chú chi tiết cho các mục phức tạp

### 2.1 H17/H18 — destructor của oracle

Oracle giữ **hai** cấu trúc song song:

- `dtorStacks_` — stack các scope, mỗi scope là danh sách local cần huỷ;
- `dtorBaseline_` — độ sâu scope của **thân hàm**.

`emitDtorCalls()` đi từ scope trong cùng ra tới `dtorBaseline_`, emit `call
'<T>::~T'` cho từng local, rồi **chỉ clear `dtorStacks_.back()`**. Hệ quả:

1. **H17**: dtor của outer scope nằm trong compound của `return` **và** lại được
   emit lần nữa khi thoát hàm. Trong dump HIR, `call 'Res::~Res'` xuất hiện
   **hai lần** (`ret/r06_nested_scope`).
2. **H18**: `buildReturn()` clear danh sách dtor của **scope trong cùng**. Một
   `return` **thứ hai** trong cùng scope thấy danh sách rỗng → không dtor, không
   `__ret` (`ret/r07_same_scope_two_returns`, `ret/r21_temp_then_early_return`).

Interpreter chỉ chạy dtor **một lần** (return short-circuit), nhưng HIR chứa
call trùng và native codegen có thể double-free. **Tái hiện code, không tái
hiện ý định.** Port: `hir_builder.vyn` `emit_dtor_calls`/`build_return`/
`wrap_scope_dtors`.

### 2.2 C1/C19 — slot biến local và record sống qua call

Hai bug codegen **liên quan** nhưng **khác nhau**:

- **C1 (slot theo tên, last-wins)** — `codegen.cpp:2503-2526` phát một `alloca`
  cho mỗi local với tên `%<name>.<n>` và lưu vào `vars_[<name>]`. Hai local
  cùng tên ở scope khác nhau **dùng chung** slot, cái sau thắng:

  ```vyn
  MInst x;  x.kind = 4;
  { long x = 5; x = x + 1; }
  io::println("kind={}", x.kind);   // oracle in 6, không phải 4
  ```

  Port tái hiện (bảng biến theo tên).

- **C19 (record local sống qua call)** — một record local **còn sống** khi gọi
  hàm trả record theo giá trị bị codegen làm hỏng khung stack, do
  `setDataLayout("")` (`codegen.cpp:2763`). Đây là bug **machine-code**, không
  lộ ra ở IR dump. Port **không** cần tái hiện vì corpus H5.1 không có mẫu;
  nhưng **không được** viết code self-host theo pattern này. Xem
  `MIR_NOTES.md` §11.6.

### 2.3 C5 — vì sao `io::print("hi")` có hai global

Oracle intern string qua **hai** đường vào **cùng** `stringList_`:

- pre-pass `collectExpr`: key `"1:" + bytes` (có tiền tố width);
- `internCString` cho segment format: key là raw `bytes`.

Key khác nhau ⇒ hai global:

```text
@.str.0 = private unnamed_addr constant [3 x i8] c"hi\00"   ; pre-pass, không dùng
@.str.1 = private unnamed_addr constant [3 x i8] c"hi\00"   ; segment, được dùng
```

Port giữ hai map riêng (`pm_*` key `"1:"+bytes`, `sm_*` key raw bytes), dedup
**trong từng map**. In cùng literal hai lần vẫn chỉ có một `@.str.0` pre-pass và
một `@.str.1` segment.

### 2.4 C7 — fixture oracle từ chối IR của chính nó

Đây là **bug-compat quan trọng nhất** của tầng object: oracle sinh IR không hợp
lệ, rồi `vyn -c` từ chối chính IR đó. Trong H6.2 port phải **fail giống hệt**
(cùng exit code, cùng stderr byte-identical), không được "sửa" IR cho hợp lệ.
**H10.5/H10.6 đã sửa tận gốc**: cả bảng dưới nay `-c` **và** link/run thành
công, golden được ghi lại với provenance `expected:H10.5/H10.6`. Bốn fixture
`vyn::print_*` còn cần 8 hàm `vyn_print_*` trong runtime; H10.6 thêm chúng vào
`std/rt.vyn` (runtime sống, dùng lại `__vyn_fmt_*`/`__vyn_write_*`).

| Fixture | Lý do | Sửa ở |
|---|---|---|
| `103_print_ref` | reference argument → `sext ptr` (C2) | H10.6 |
| `104_print_ref_float` | reference float argument → `fpext ptr` (C2) | H10.6 |
| `137_new_struct` | `new` struct + store `args[0]` (C3) | H10.5 |
| `143_new_multiarg` | `new P(1, 2)` - chỉ `args[0]` được store (C3) | H10.5 |
| `152_new_struct_i8` | `new` với base `i8` (C8) | H10.5 |
| `186_vyn_print_explicit` | `vyn::print_*` explicit → `vyn__print_*` | H10.6 |
| `190_vyn_print_decl_order` | thứ tự declare io runtime + `vyn__print_int` | H10.6 |

`249_std_vector` (không có trong danh sách gốc của `H63_NOTES.md` §7) cùng
nguyên nhân C2 và cũng được H10.6 sửa: `-c` + link/run từ fail thành pass.

Nguồn: `H63_NOTES.md` §7.

### 2.5 M1/M2 — escape trong `.vym`

`module_io.cpp` ghi `escape(serializeType(p.type))` — escape **cả chuỗi type**,
kể cả tên gốc. Type C-style `long long` có dấu cách nên thành `long\slong`.
Nhưng **return type của free function** lại ghi `serializeType(f.returnType)`
**không** escape (`module_io.cpp:132`). Port:

- `type()` → `type_x(t, 1)` (escape tên gốc);
- `type_raw()` → `type_x(t, 0)` cho return type free function.

Bug này chỉ lộ ra ở `codegen.vyn` (module duy nhất dùng `long long`), nên các
module khác khớp trước đó. Nguồn: `H81_NOTES.md` §6.

### 2.6 H29 — ghi qua phần tử `T**` không scale

`lowerLValue` xử lý `M::Index` bằng `llvmElemType(e.type)` (`codegen.cpp:1060`):
`llvmElemType` **bỏ một `pointerDepth`**, nên với `p[i]` mà `p` là `int8**`
(type phần tử `int8*`) nó trả `i8`, và GEP thành
`getelementptr i8, ptr %p, i64 i` — địa chỉ `p + i` byte thay vì `p + 8*i`.
Đường **đọc** (`codegen.cpp:1747`) dùng `llvmType(e.type)` = `ptr` nên scale
đúng 8. Hai đường lệch nhau ⇒ mọi `p[i] = x` ghi vào **sai ô** (thường là ô 0
với `i < 8`, ghi đè con trỏ đầu tiên).

Repro (`--llvm`, cả oracle lẫn port):

```vyn
#pragma vyn cnumber
extern "C" void* __vyn_alloc(unsigned long long n);

fn main() -> int32 {
    unsafe {
        long n = 3;
        int8** p = (int8**) __vyn_alloc(8 * n);
        p[0] = (int8*) 0;
        p[1] = (int8*) 0;
        int8* x = p[1];
    }
    return 0;
}
```

→ `%tmp.5 = getelementptr i8, ptr %tmp.6, i32 0` / `... i32 1` cho store,
nhưng `%tmp.11 = getelementptr ptr, ptr %tmp.12, i32 1` cho load.

Không nằm trong golden vì golden so **text IR** (bug nằm ở nghĩa của IR, không
phải spelling) và corpus H5.1 không có mẫu `p[i] = x` với `T**`. Nhưng **code
self-host phải tránh**: `Linker` giữ `char** mods_`/`extra_` chính là pattern
này, nên `add_module_object`/`add_extra` (`selfhost/codegen/codegen.vyn`
≈L786-812, ≈L830-855) ghi từng phần tử bằng `__vyn_memcpy(..., 8)` thay vì
`this.mods_[i] = p`.

**H10.4 — đã sửa**: `lower_index_addr` dùng `llvmType(e.type)` cho cả hai
đường, nên store qua `T**` scale đúng như load. Toàn bộ workaround
`__vyn_memcpy` ở `add_module_object`, `add_extra`, `add_cpp_header`,
`add_c_header`, mảng `hobj` (`selfhost/codegen/codegen.vyn`) và `pipeline.vyn`
đã bị xoá; các chỗ đó lại ghi trực tiếp `this.mods_[i] = p`. Fixture
`selfhost/corpus/codegen/h10_H29_pointer_store.vyn` (`pp[1] = p`, in `9`);
golden `expected:H10.4`. Vì đây là fix của chính compiler, seed
`selfhost/bootstrap/vyn-stage0.exe` được dựng lại (H10.4) để generation đầu
tiên đã có hành vi đúng — xem `H10_NOTES.md` H10.4.

---

## 3. Bug oracle mà port **không** tái hiện (loại B)

Các mục này **không** nằm trong gate bug-compat: port làm đúng, hoặc báo lỗi
sạch thay vì crash. Khi golden H9.3 được đóng băng, chúng **không** xuất hiện
trong corpus (xem §4).

| ID | Oracle | Port | Lý do |
|---|---|---|---|
| **B-C3** | `&<biến local kiểu struct>` làm oracle **crash** `0xC0000005` | `H10.1`: `hir_builder.vyn` `build_unary` không đòi `operator&` cho operand struct; `emitter.vyn` `lower_unary` hạ `&` về slot của local (nếu không thấy slot vẫn `fail` sạch) | Port sinh địa chỉ đúng, không crash; fixture `h10_B-C3_addr_of_struct` (`H10_NOTES.md` H10.1) |
| **B-C19** | Record local sống qua call → machine code hỏng | Port **không** viết code theo pattern này; không tái hiện | Bug machine-code, không lộ ở IR; corpus H5.1 không có mẫu |
| **B-R2** | `__vyn_fmt_int`/`__vyn_fmt_float` trả con trỏ vào **static buffer dùng chung** (`lib/vynrt.c:61-69`); hai kết quả giữ lại cùng lúc sẽ thấy cùng nội dung | `std/rt.vyn` (H9.1, xác nhận H10.8) `malloc` buffer mới mỗi lần gọi → hai kết quả độc lập, nhưng **mỗi lần format là một lần cấp phát không được free** (codegen sinh ra truyền thẳng kết quả cho `_write`); fixture stress `h10_R2_format_stress` | Vyn subset **không có** biến file-scope/`static` local nên không thể tái hiện buffer dùng chung hay dựng scratch buffer/arena cố định. Khác biệt chỉ lộ khi caller giữ ≥ 2 kết quả, hoặc khi chương trình format trong vòng lặp dài (rò rỉ ~32/64 B mỗi lần). H10.8 chấp nhận **B**: output đúng/độc lập, không có fixture giữ con trỏ; follow-up (nếu cần) là cho codegen tự giữ buffer chứ không thêm static vào runtime |

> **H10.17 audit (2026-11-28).** **B-P5** đã chuyển sang §1.1: port **cố ý**
> tái hiện double-`<` của `lifetime<...> template`, chẩn đoán khớp từng chữ với
> `LIFETIME_NOTES.md` §8.4 nên nó là loại **A**, không phải B. **B-R2** xác
> nhận vẫn là loại B có chủ ý: `std/rt.vyn` (`__vyn_fmt_int`/`__vyn_fmt_float`)
> `malloc` buffer 32/64 B mới mỗi lần gọi, không có static buffer để ghi đè, và
> emitter truyền thẳng kết quả cho `_write` nên corpus không giữ hai kết quả;
> `h10_R2_format_stress` vẫn xanh. Không mục nào khác cần đổi - xem
> `H10_NOTES.md` H10.17.

---

## 4. Input **cấm** dùng trong corpus (loại C)

Các input dưới đây làm **oracle crash** (exit `-1073741819` = `0xC0000005`) →
output rỗng + exit code khác 1, phá differ. **Tuyệt đối không** đưa vào
`selfhost/corpus/**`, kể cả fixture "bug".

| Input | Crash | Ghi chú |
|---|---|---|
| `a + b` với `a`,`b` là struct **không** có `operator+` | Có | cả template lẫn plain đều crash (p64, p68) |
| `obj(args)` với `obj` là struct **không** có `operator()` | Có | p65, p69 |
| `examples/test_b5_expected.vyn` (`expected<T,E>` init-list) | Có | `vyn --hir` crash |
| `&<biến local kiểu struct>` | Có | xem B-C3 |

Nested `constexpr` call trong binary expression **không** crash trong probe
(p66, p84) nhưng **coi là không an toàn**. Nguồn:
`TEMPLATE_NOTES.md` §10.1, `MIR_NOTES.md` §11.7.

> **Ngoại lệ H27 (đã đóng).** `selfhost/corpus/codegen/{156_struct_partial_init,157_struct_empty_init,160_struct_designated_init}.vyn`
> từng chỉ có `--hir`/`--mir` crash ở oracle, nên H9.3 ghi chúng vào
> `selfhost/golden/exceptions.txt`. **H10.9** in lại toàn bộ golden: port in
> `<zero-init>` thay vì deref `nullptr`, output port được đóng băng thành record
> thường (`dump/hir.txt`, `dump/mir.txt`, provenance `expected:H10.9`) và
> `exceptions.txt` **chỉ còn header**. **H10.17 audit** chạy lại cả ba fixture
> (`--hir`/`--mir` exit 0, record khớp byte) nên không cần mục ngoại lệ nào.

> Ghi chú: §8.11 của `LIFETIME_NOTES.md` kết luận **không** tìm được input
> lifetime nào làm crash oracle; mọi input malformed đều cho diagnostic sạch.
> Danh sách trên là các crash **đã biết** ở tầng template/codegen.

---

## 5. Gap chưa port (loại D — không phải bug)

Đây là các tính năng oracle **có** mà bản Vyn **chưa** port; chúng làm dump/MIR
khác oracle nhưng **không** phải bug-compat. Theo dõi ở `MIR_NOTES.md` §6.1
(G1–G15) và các mục H4/H5/H6 của `PLAN.md`.

| ID | Gap | Ảnh hưởng |
|---|---|---|
| **G1** | Virtual dispatch ở tầng HIR (`isVirtual`, `vtableSlot`, `methodName`) | `--hir`/`--mir` in `call` thay vì `virtual_call 'speak' slot=0` |
| **G2** | `new`/`delete` ở HIR | parser port từ chối `new`/`delete` |
| **G3** | `S s(1)` (struct construction) | parser port chưa sinh call ctor |
| **G4** | Dtor injection + `__ret` + NRVO ở HIR | xem H17/H18 (phần đã port) và `MIR_NOTES.md` §6.1 |
| **G5** | Init list `{...}` | parser port từ chối |
| **G6** | `namespace` block | parser port chưa hỗ trợ |
| **G7–G15** | `Stmt.loc`, `Member.isScope`, `Call.target`, function flags, lambda, pack/fold/sizeof-pack, `SizeOf`/`AlignOf`, `NulloptLit`, `Param.defaultValue` | xem bảng đầy đủ `MIR_NOTES.md` §6.1 |

Các gap này thuộc H4/H5/H6, **không** thuộc H10. Chỉ khi port xong mới đưa
chúng vào phạm vi gate.

---

## 6. Quy trình sửa sau self-host (H10)

Điều kiện bắt đầu H10: **không còn gate nào so với oracle C++** —

- H9.3 xong: `selfhost/golden/` đã đóng băng (1052 fixture × 7 mode + 249
  link/run + `manifest.txt`);
- H9.5 xong: bootstrap chỉ dùng binary Vyn (`selfhost/build.ps1`, stage0 →
  stage1 → stage2);
- H9.9 xong: `src/**` đã bị xoá (chỉ còn ở tag `0.5-baseline`).

Quy tắc:

1. **Mỗi bug một mục H10.x** (đánh số tuần tự), tham chiếu ID trong tài liệu
   này (ví dụ `H10.3 = H17 + H18`).
2. **Sửa code + cập nhật golden cùng một commit.** Golden là output **đã đóng
   băng của oracle**, nên fix bug-compat **sẽ** làm golden đỏ; phải ghi lại
   golden mới kèm lý do trong commit message (`H10.x: fix <ID> — <mô tả>`).
3. **Giữ test hồi quy**: mỗi bug có fixture riêng (dùng lại fixture đã ghi ở
   cột *Bằng chứng*) và một fixture "đã sửa" để chứng minh hành vi mới.
4. **Không sửa lẻ** khi còn gate so với oracle (xem đầu tài liệu).
5. **Thứ tự ưu tiên gợi ý** (sửa cái gây hại trước):
   1. Crash/UB: B-C3 (`&struct`), C19 (record qua call), H17 (double dtor).
   2. Sai kết quả chương trình: R1 (`fmt_float`), C3 (`new args[0]`), C1 (slot
      theo tên).
   3. Sai chẩn đoán/IR: C15 (`not assignable`), C5 (global trùng), C8
      (`nullptr`→`i8`).
   4. Chỉ ảnh hưởng dump/quy ước: H14–H22, I1 (H10.16), M1/M2; còn lại H23–H26 xếp
      theo mức ảnh hưởng thực tế.

---

## 7. Bảng tra cứu nhanh theo file port

| File port | ID liên quan |
|---|---|
| `selfhost/parsing/lexer.vyn` | P1 |
| `selfhost/parsing/parser.vyn` | P1–P5, P7, B-P5 |
| `selfhost/parsing/preprocessor.vyn` | P5 |
| `selfhost/parsing/module_io.vyn` | M1, M2 |
| `selfhost/hir/hir_builder.vyn` | T1–T13, H15–H18, H21, H23, H25, H26, C4 |
| `selfhost/mir/mir_builder.vyn` | H14, H19, C13 |
| `selfhost/mir/interpreter.vyn` | I1 |
| `selfhost/codegen/emitter.vyn` | C1–C20, H22, H23, H24, H29 |
| `selfhost/codegen/objdrive.vyn` | C7 |
| `selfhost/codegen/codegen.vyn` | M3, H29 |
| `lib/vynrt.c` (→ `std/rt.vyn` ở H9.1) | R1–R3 |

---

## 8. Liên kết

- [PLAN.md](../PLAN.md) — H8/H9 (loại bỏ bản C++), H10 (fix sau self-host)
- [selfhost/hir/TEMPLATE_NOTES.md](hir/TEMPLATE_NOTES.md) §10.1–10.3 — bug template + input cấm
- [selfhost/hir/LIFETIME_NOTES.md](hir/LIFETIME_NOTES.md) §8.1–8.11 — lifetime/dtor/borrow/dump
- [selfhost/mir/MIR_NOTES.md](mir/MIR_NOTES.md) §6.1, §11.6–11.8 — gap + bug codegen
- [selfhost/codegen/H62_NOTES.md](codegen/H62_NOTES.md) §19–20, §28.5 — escape, global trùng, format IR
- [selfhost/codegen/H63_NOTES.md](codegen/H63_NOTES.md) §7 — 7 fixture oracle từ chối IR
- [selfhost/app/H81_NOTES.md](app/H81_NOTES.md) §6 — `.vym` escape
- [selfhost/app/H82_NOTES.md](app/H82_NOTES.md) §2 — 6 nhóm mismatch stage 2
- [DEPRECATION_TRACKING.md](../DEPRECATION_TRACKING.md) entry 8 — compiler C++ → Vyn

---

## 9. Audit cuối (H10.18, 2026-11-28)

Rà lại toàn bộ ID sau khi H10.0–H10.17 xong, theo **Tiêu chí thoát H10** của
`PLAN.md`.

| Loại | Số mục | Trạng thái cuối |
|---|---|---|
| **A** - bug-compat | 57 | **fixed** hết (H10.18); riêng M2/P5 lúc đó *accepted* — sau Olympia P5 đóng ở O0, M2 chốt ở O5-D3 (xem ghi chú ngay dưới bảng và §10). Mỗi dòng ở §1 có `H10.x` (H29: `H9.x`) hoặc `O5-D3` ở cột Port, kèm fixture hồi quy và record golden (`expected:H10.x` trong `manifest.txt`) |
| **B** - không tái hiện | 5 | **accepted**: R2 (A→B ở H10.8), C19, B-C3 (H10.1 có fixture), B-C19 (không giữ state qua call), B-R2 (H10.17) |
| **C** - input cấm | 1 | H27: oracle crash `--hir`/`--mir`; port xử lý, golden đóng băng ở H10.9, `exceptions.txt` chỉ còn header (H10.17) |
| **D** - gap | 15 + M3 | G1–G15 vẫn ngoài scope 0.6.0; **M3** đã sửa ở H9.4 bằng `--self-link`, không phải bug-compat |
| ghi chú | 1 | R3 (không phải bug) |

> **Cập nhật sau Olympia (2026-12-20).** Bảng trên là ảnh chụp lúc đóng H10
> (2026-11-28). Sau O0–O5, bảng `accepted` ở **§10** đã đóng cả 5 hàng: P5 ở
> O0 (bug-compat cố ý, có fixture), B-C3/B-C19/B-R2 ở O1, **M2** chốt ở O5-D3
> (oracle `serializeType` không còn nên mục biến mất; `17_export_long_long`
> golden xanh). Trạng thái hiện tại: **0 `accepted`, 0 `open`, 0 quá hạn**;
> **§10 là nguồn chuẩn** cho trạng thái `accepted`, còn §1 ghi trạng thái đã
> đóng của từng mục. Không còn mục nào chờ sửa trước khi đóng Olympia.

Kiểm chứng tự động của đợt audit:

- 73 dòng ID trong tài liệu; **57/57 mục loại A** có `H10.x`/`H9.x`; 8 dòng
  không có tham chiếu đúng là B-C19 + G1–G15 (loại B/D, không cần fix).
- **62/62** fixture thêm trong H10 (từ commit `56677e4`) có
  `provenance=<fixture>|expected:H10.x` trong `golden/manifest.txt`; lý do
  `H10.1`–`H10.16`, không có mốc lạ. (Provenance ghi mốc **cuối** đã ghi
  record, nên H10.2/H10.8 bị H10.9 re-baseline phủ, còn H10.17 không đổi
  golden.)
- Mọi `H10.x` được tài liệu này nhắc tới đều có mục trong `H10_NOTES.md`
  (H10.0–H10.18); mọi fixture `.vyn` được `H10_NOTES.md` nhắc đều tồn tại
  (hai ngoại lệ cố ý: `243_import_cpp.vyn`/`244_import_c.vyn` không vào
  `corpus.txt` - H10.7; `zz_h10_tool_test.vyn` là fixture tạm của H10.0).
- Workaround H29: `__vyn_memcpy` không còn ở `add_module_object`, `add_extra`,
  `add_cpp_header`, `add_c_header`, `hobj` của `codegen.vyn` và trong
  `pipeline.vyn`.
- **M3**: mỗi gate `build.ps1 -SelfLink` chạy `[4/4] stage 1 links stage 2 by
  itself` và báo `EXE self-link identical` - xác nhận `--self-link` (H9.4) vẫn
  hoạt động, M3 không phải bug-compat.
- `check_repro.ps1`: **REPRO PASS** - 83 artifact (42 object, 38 `.vym`, 3
  executable) byte-identical giữa hai cây ở độ sâu khác nhau.

Kết luận: **không còn mục loại A nào mở**; H10 đủ điều kiện đóng. Tag `0.6.0`
và bump version là bước riêng, chỉ làm khi user yêu cầu.

---

## 10. `accepted` phải hết hạn (Olympia O0, luật L9)

§9 đóng H10 với đúng **5 mục `accepted`**. Olympia coi `accepted` là một
**khoản nợ có hạn**, không phải một trạng thái vĩnh viễn: mỗi mục dưới đây phải
được **sửa, hoặc chứng minh là không phải bug**, trước mốc ghi ở cột cuối.
Mốc nào trượt thì mục đó chuyển sang `open` và **chặn đóng Olympia**
(`OLYMPIA_PLAN.md` §7).

**Trạng thái 2026-12-20 (sau O5-D3): cả 5/5 hàng đã đóng** — P5 ở O0,
B-C3/B-C19/B-R2 ở O1, M2 chốt ở O5-D3 (muộn hơn mốc O3 nhưng đã ghi lý do:
`serializeType` không còn trong port nên mục biến mất, không phải sửa). Không
còn hàng nào `accepted`, không có hàng nào `open` hay quá hạn.

| ID | Nguồn | Vì sao từng được chấp nhận | Hết hạn ở | Sửa thế nào, hoặc chứng minh không phải bug |
|---|---|---|---|---|
| **M2** | A | `serializeType` của oracle escape cả chuỗi type nên type C-style có dấu cách bị escape | **O3** (đã xong; chốt ở O5-D3, 2026-12-20) | **Đóng — biến mất, không phải nợ.** Oracle `serializeType` không còn; `module_io.vyn` `type()` escape tên gốc ở mọi vị trí và reader `unesc` tương ứng (format `.vym` phân tách token bằng space); M1 đã sửa H10.15 nên return type free function cũng cùng quy tắc. Fixture `17_export_long_long.vyn` golden xanh 11/11 check, 0 failures; ghi ở `O_NOTES.md` §O5. Cả 5 hàng của bảng này đã đóng, không còn `accepted` quá hạn |
| **P5** | A | port **cố ý** tái hiện double-`<` của `lifetime<...>` template để chẩn đoán khớp từng chữ | **O0** (đã xong) | **Không phải nợ.** Đây là bug-compat có chủ ý và có fixture `provenance=expected:H10.x`; mục này được **đóng hẳn** ở O0, giữ nguyên hành vi. Ghi vào `O_NOTES.md` §4 để không ai mở lại |
| **B-C3** | B | `&<local struct>` làm oracle crash; port sinh địa chỉ đúng | **O1** (đã xong) | **Đóng ở O1.** Arena của O1 chỉ thuộc `selfhost/`/`std/` (dữ liệu của trình biên dịch), không đổi cấp phát local của chương trình được biên dịch; local struct vẫn nằm trên stack. Fixture cổng `h10_B-C3_addr_of_struct` xanh 14/14 check trong `check_golden.ps1` (commit `2c1ac2a`, 2026-12-19) |
| **B-C19** | B | Record local sống qua call làm hỏng machine code; port không viết theo pattern đó | **O1** (đã xong) | **Đóng ở O1.** Arena không làm record local sống lâu hơn: codegen vẫn cấp local bằng `alloca` trên stack, arena chỉ chứa pool/buffer nội bộ của compiler. Fixture cổng `h10_C19_record_across_call` xanh 14/14 check trong `check_golden.ps1` (commit `2c1ac2a`, 2026-12-19) |
| **B-R2** | B | `__vyn_fmt_int`/`__vyn_fmt_float` của port `malloc` mỗi lần gọi, không free (~32/64 B mỗi lần format) | **O1** (đã xong) | **Đóng ở O1 — giữ `malloc`, có lý do.** `std/rt.vyn` không có biến file-scope/`static` để dựng một arena runtime dùng chung, và thêm một biến toàn cục hay `__vyn_*` mới sẽ mở ABI mới (vi phạm luật §2.3/ABI của O1). Caller sinh code luôn chuyển kết quả thẳng cho `_write` nên không giữ hai kết quả cùng lúc. Ghi rõ trong `O_NOTES.md` §O1 (§10 `accepted` expiry at O1). Xem lại nếu runtime có state tĩnh (O6a/O6b) |

**Luật áp cho bảng này.**

- Một mục `accepted` **không được** đổi mốc hết hạn mà không ghi lý do vào
  `O_NOTES.md`. Gia hạn im lặng là cách một khoản nợ biến thành vĩnh viễn.
- Mục nào hết hạn mà không sửa và không có lý do → chuyển `open`, và `open`
  chặn đóng Olympia (`OLYMPIA_PLAN.md` §7 điều kiện 1).
- Bảng này **không** phải nơi thêm mục mới. Bug mới phát hiện trong Olympia
  vào §1 như mọi bug khác, rồi mới được cân nhắc `accepted` ở đây.
