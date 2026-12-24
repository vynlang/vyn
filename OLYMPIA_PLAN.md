# Olympia — 0.7.0 (kế hoạch trả nợ sau 0.6.0)

- **Phát hành**: **0.7.0** (2026-12-23) — Olympia. Sau bản này dự án tạm dừng phát triển tính năng và bàn giao **Loki** tiếp tục nghiên cứu an toàn, **Iris** tiếp tục làm ABI; cả hai được dùng phiên bản **0.7.0**.
- **Trạng thái**: ✅ **0.7.0 đã phát hành** — Iris xong · O0 xong · O1 (Prometheus) xong · O2 (Athena) xong · O3 (Themis) xong · O4 (Hermes) xong · O5 (Hephaestus) xong · O6a (Demeter) xong · O6b (Persephone) M1–M4 xong · O6b nghiệm thu xong
- **Cập nhật**: 2026-12-24 (rev 35 — đồng bộ tài liệu với code 0.7.0: đánh dấu O6a xong; đính chính rev 33 — `freeze_golden.sh` chỉ ghi header manifest, không ghi `provenance=`/`updated=`, chỉ `update_golden.sh` ghi provenance, nên `selfhost/golden/linux/manifest.txt` hiện chưa có `provenance=`/`updated=`.)
- **Cập nhật**: 2026-12-23 (rev 34 — **Olympia đặt tên bản phát hành 0.7.0**; kế hoạch ngôn ngữ trong `PLAN.md` dịch 0.7.0→0.7.1, 0.7.1→0.7.2, …; tạm dừng bàn giao Loki/Iris dùng 0.7.0).
- **Cập nhật**: 2026-12-23 (rev 33 — **O6b-M4 (Persephone) xong, O6b nghiệm thu xong**: port Bash `selfhost/freeze_golden.sh`/`selfhost/update_golden.sh` (cùng định dạng record/normalisation/manifest/provenance với bản PowerShell, worker pool tối đa 5, helper Python nhúng; `freeze_golden.sh` mặc định `selfhost/golden/linux/`, nhận `--oracle` stage Linux, `--runtime`/`--vym-dir`/`--linker`/`--parallel`; `update_golden.sh` append-only `corpus.txt`, fixture mới chạy đủ mode, phát hiện nondet link 2 lượt, `--dry-run`/`--modes`/`--max-report`, regex reason giữ nguyên nên `O6.4` nhận còn `O6b.4` bị từ chối); `selfhost/golden/linux/` **1 211 fixture / 14 327 check / 0 lỗi**, `platform=linux`, `interp_fixtures=24`, `link_fixtures=322`, `nondet=0`, không exception, oracle SHA `232CA4EF…` (seed Linux), runtime SHA `89D366E4…` (13 744 B), 20 file / 5 357 087 B (corpus hiện tại có 16 fixture mới hơn baseline Win64); `check_golden.sh` toàn bộ **PASS 1 211/14 327/0**; `build.sh --golden` trong WSL **BOOTSTRAP PASS** (stage1==stage2 `3B4B6427…`, golden parity PASS 1 211/14 327/0); `golden/win64` không đổi **1 195 fixture / 14 143 check / 0 lỗi**, O6a ABI **87/87**, interop **13/13**, `o6b_m1.ps1` **PASS 40/11**, `o6b_m3.ps1` **PASS 62/29/61/3/17+20 dòng**, Windows `rt.obj` `DAFD7D23…` (11 743 B), `o0_audit.ps1 -Check` OK với coverage **57.56 %** (`logical=47824`, `unsafe_lines=20295`, `unverified_lines=1063`, std 45.16 %, selfhost 58.00 %, corpus âm 12/6/6/0), `check_repro.ps1` **REPRO PASS** (91 artifact, stage1/stage2/self-link `DB75A9CA…`, 27 451 392 B); commit `5647729` (freeze), `24426c0` (update), `b498b99` (golden Linux). O6a vẫn đang triển khai; O6b đã đóng.)
- **Cập nhật**: 2026-12-23 (rev 31 — **O6b-M2 (Persephone) xong**: port `std/rt.vyn` sang libc (`write`, `gcvt` chuẩn hoá `.0`/exponent cho khớp Win64, `memmove`/`strchr`/`getchar`, `<unistd.h>`), đường dẫn/đuôi/link flag Linux (`.o`, `/`, `rt.o`, không `.exe`, `access`/`getcwd`/`open`/`dup`/`dup2`/`close`/`mkstemps`/`popen`/`pclose`/`strcmp`, probe `command -v clang++`, `-no-pie`, `-L<libdir>`/`-Wl,-rpath`/`--libs x86`/`--system-libs`, `-lm`), entry point Linux `@__vyn_argc_slot`/`@__vyn_argv_slot` + bỏ `declare` `__p___argc`/`__p___argv` theo đích (không theo host), `__vyn_linux__` chỉ cho đích linux-x64, `build.sh` thêm `-no-pie`; seed Linux `selfhost/bootstrap/linux/vyn-stage0` (1 394 320 B, `7B404C64…`) dựng chéo từ stage 1 Windows rồi link trong WSL; `build.sh --self-link` **BOOTSTRAP PASS** (stage1==stage2==self-link `7B404C64…`); bootstrap Windows `-SelfLink` **PASS** (`D95DF5A5…`, 27 378 688 B); smoke Linux hello/float/`read_line`; `o6b_m1.ps1` **PASS** (constants=40, structs=11, triple `x86_64-unknown-linux-gnu`, ELF ok, mặc định Win64 ok); `golden/win64` **1 195 fixture / 14 143 check / 0 lỗi**; O6a ABI **87/87**, interop **13/13**; Windows `rt.obj` vẫn `DAFD7D23…` (11 743 B) khớp manifest; `o0_audit.ps1 -Check` OK: `unsafe` **1 951** (std 76 / selfhost 1 875), reasoned **128/1 951**, coverage **56.79 %** (`logical=45036`, `unsafe_lines=19459`, `unverified_lines=1063`), corpus âm không đổi; `check_repro.ps1` **REPRO PASS** (91 artifact, SHA `D95DF5A5…`); commit `0ac4870`..`adde242`. M3 Itanium, M4 golden Linux còn chờ.)
- **Cập nhật**: 2026-12-22 (rev 30 — **O6b-M1 (Persephone) xong**: `--platform <win64|linux-x64>` (mặc định `win64`, giữ nguyên `--target`), LP64 `long`=8 (`i64`) và `max_align_t`=16 (`i128`), phát header LLVM data layout + triple `x86_64-unknown-linux-gnu` và object ELF `-c` không link; cổng `o6b_m1.ps1` **PASS** (constants=40, structs=11, ELF ok, mặc định Win64 ok); `golden/win64` giữ **1 195 fixture / 14 143 check / 0 lỗi**, O6a ABI **87/87**, interop **13/13**; `o0_audit.ps1 -Check` OK, `unsafe` **1 951** (std 76 / selfhost 1 875), reasoned **128/1 951**, coverage **56.81 %** (`logical=44723`, `unsafe_lines=19316`, `unverified_lines=1017`); `check_repro.ps1` **REPRO PASS** (91 artifact, SHA `247B62BE...`); commit `22458ae`..`445dc3b`. M2 runtime/driver/seed Linux, M3 Itanium, M4 golden Linux còn chờ.)
- **Cập nhật**: 2026-12-22 (rev 29 — **mở O6b-M1 (Persephone)**: ghi nhận thoả thuận chia O6b thành bốn mốc: M1 chọn đích + layout LP64 + phát IR Linux (triple `x86_64-unknown-linux-gnu`, data layout LLVM TargetMachine, `long`=8, `max_align_t`=16, `long` 8/8, `max_align_t` 16/16 S1 32 offset 0/8/16/24, Inner 16/8, Outer 32/8), cổng `o6b_m1.ps1` so với `clang++ -target x86_64-unknown-linux-gnu`, không link và không đụng `golden/win64`; M2 runtime/driver Linux + seed ELF, M3 Itanium mangling/vtable/RTTI/layout base, M4 port Bash `update/freeze_golden` + `golden/linux/`. Cờ mới selfhost-only `--platform <win64|linux-x64>` (mặc định `win64`) giữ nguyên `--target <itanium|msvc>`, usage và dump cũ.  — **O6a member-template call xong**: `build_call` nhánh method gọi được cả dạng tường minh `c.take<int32>(1)` lẫn suy luận `c.take(1)` khi không có method thường trùng tên; `find_member_template_owner` tìm trong struct rồi base (khai báo ở derived che base), ưu tiên khớp đúng số template-arg/arity, ghi owner + const qua `method_const_at`; `instantiate_fn_template` dùng chung với template tự do, thêm `this` ẩn (`Owner&`, const nếu template const) đầu danh sách tham số, giữ offset pack sau `this`, ép non-extern và copy `is_private`/`is_protected`; specialization vẫn resolve qua `resolve_overload` nên luật const-receiver từ chối template non-const trên `const` object (`no matching overload for argument types`); mangling giữ bản đóng băng (`?take_int32_t_@Counter@@YHAAVH@Z`), `noexcept`/kế thừa (`der.take(1)` → `Base::take<int32_t>`) hoạt động như method thường; fixture `277_noexcept.vyn` gọi `c.take<int32>(1)` và fixture mới `278_member_template_call.vyn` (tường minh + suy luận, `int32`/`int64`, const/const-ref, `noexcept`, kế thừa, nhiều symbol); golden `expected:O6a` thêm 13 record + đổi 8 record (2 dòng TSV), thêm `278` vào `corpus.txt`, không re-bless; golden **1 195 fixture / 14 143 check / 0 lỗi**, ABI gate **PASS 87/87**, interop gate **PASS 13/13**, bootstrap stage1==stage2 `C0D280ED…` (27 374 592 B), `check_repro.ps1` REPRO PASS (91 artifact), `o0_audit.ps1 -Check` OK: `unsafe` **1 951** (std 76 / selfhost 1 875), reasoned **128/1 951**, coverage **56.79 %** (`logical=44630`, `unsafe_lines=19286`, `unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**; commit `3ee4eb4`, `a7f8450`, `e3db6e8`, `597729d`, `32415fd`; còn 8 kiểu `std/`). Rev 27 — **O6a chốt hình dạng nghiệm thu C++ interop**: cổng `selfhost/o6a_interop.ps1` + fixture `selfhost/abi/o6a_interop_vyn.vyn` / `o6a_interop_cpp.cpp` / `o6a_interop_expected.txt` (biên dịch C++ bằng `clang++ -target x86_64-pc-windows-msvc -std=c++17`) chứng minh `.cpp` gọi trực tiếp export `extern "C"` của Vyn không shim C, mirror khai layout `vector<int32>` 32 B (`data_`/`len_`/`cap_`/`arena_.head_`) và đọc field Vyn ghi, gọi hàm ảo qua vtable MSVC Vyn phát (base + override, không nêu symbol method) — **PASS lines=13 mismatches=0**; mangle free/member C++ trực tiếp (`?free_add@@YAHHH@Z` vs `?free_add@o6a_interop_probe@@YHHH@Z`, `?get@Counter@@QEBAHXZ` vs `?get@Counter@@YHABV@Z`) và layout `std::vector` 24 B **hoãn lại** (bảo toàn mangling đóng băng + chờ Iris chốt `std/`); golden **1 194 fixture / 14 129 check / 0 lỗi**, `o0_audit.ps1 -Check` OK (coverage **56.75 %**) không đổi; còn 8 kiểu `std/`). Rev 26 — **O6a `noexcept` xong**: parser/AST (`AFunction.is_noexcept`, 272 B), HIR (`HFunction` 184 B), MIR (`MFunction` 176 B), module `.vym` marker `#n`/`#c#n` (`ModFunc` 120 B, `ModMethod` 136 B), dump marker ` noexcept` / `[noexcept]`, flag lan qua pipeline; mangling giữ nguyên (clang MSVC không thêm hậu tố noexcept); fixture mới `277_noexcept.vyn` + `19_export_noexcept.vyn` (link/run exit 0, `.vym` đúng marker); golden **1 194 fixture / 14 129 check / 0 lỗi**; ABI gate **PASS 87/87**; bootstrap stage1==stage2 `9D140D32…` (27 351 552 B); `check_repro.ps1` REPRO PASS (91 artifact); `o0_audit.ps1 -Check` OK: `unsafe` **1 944** (std 76 / selfhost 1 868), reasoned **128/1 944**, coverage **56.75 %** (`logical=44447`, `unsafe_lines=19224`, `unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**; còn C++ interop/8 kiểu `std/`). Rev 25 — **O6a `#pragma pack` xong**: preprocessor/parser/AST/`.vym`/HIR/MIR/emitter phát marker `pragma_pack_<n>`, lưu `pack` chỉ khi khác mặc định (`#p<n>`), layout MSVC explicit padding + `phys_elem_index`; ABI gate **PASS 87/87**; fixture mới `276_pragma_pack.vyn` (thêm `#pragma vyn cnumber`, `PAfterPop` 12/4 theo clang; link/chạy exit 0); golden **1 192 fixture / 14 104 check / 0 lỗi**; bootstrap stage1==stage2 `145767A0…` (27 342 848 B); `check_repro.ps1` REPRO PASS (91 artifact); `o0_audit.ps1 -Check` OK: `unsafe` **1 943** (std 76 / selfhost 1 867), reasoned **128/1 943**, coverage **56.74 %** (`logical=44353`, `unsafe_lines=19187`, `unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**; còn `noexcept`/C++ interop/8 kiểu `std/`). Rev 24 — **O6a mangle spec trong chữ ký hàm xong**: `emit_mangle_type` gọi `vt_emit_spec_value` phát `U<cm>` cho specialization truyền/trả theo giá trị (`?take@@YHU?$Box@H@@@Z`, lồng `U?$Wrap@U?$Box@H@@@@`), plain struct giữ `H`, con trỏ/ref và tên scope giữ nguyên; fixture mới `275_spec_sig_mangle.vyn`; re-bless chọn lọc 10 fixture `expected:O6a` (chỉ `dump/llvm.txt` + `compile/objects.tsv`: 214, 212, 249, o4_expected_api, o4_expected_discard, 05_param_type_order, 05_param_type, 05_pass_specialization, 05_return_type, h10_T9_param_template_id); golden **1 191 fixture / 14 090 check / 0 lỗi**; bootstrap stage1==stage2 `54165D45…` (27 324 416 B); `check_repro.ps1` REPRO PASS (91 artifact); `o0_audit.ps1 -Check` OK: `unsafe` **1 921** (std 76 / selfhost 1 845), reasoned **128/1 921**, coverage **56.64 %** (`logical=43852`, `unsafe_lines=19016`, `unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**; còn `noexcept`/`#pragma pack`/C++ interop/8 kiểu `std/`). Rev 23 — **O6a vtable/RTTI/comdat/thunk MSVC xong**: emitter `f0b4b78` sinh tên lớp MSVC đầy đủ (`A@@`/`N::A`/`?$D@H@@`), vtable `??_7<cm>6B@`/`??_7<cm>6B<rootcm>@` (alias GEP +1, backing `comdat($"vt")`), COL `??_R4…` + RTTI TD/CHD/R2/BCD `??_R0`/`??_R3`/`??_R2`/`??_R1…` (`comdat(any)`, RVA qua `@__ImageBase`), external `??_7type_info@@6B@`, nhóm vtable riêng cho từng base, virtual dispatch + thunk `__vyn_thunk_<id>`, thu hẹp `unsafe`; re-bless 18 fixture đa hình `expected:O6a` (`01a4b56`; 236 pure-virtual giờ link/chạy, 239 thêm `C::fb`); rebaseline audit `fa2dd7a`; ABI gate **PASS 45/45**; golden **1 190 fixture / 14 076 check / 0 lỗi**; bootstrap stage1==stage2 `F884DC80…` (27 324 416 B); `check_repro.ps1` REPRO PASS (91 artifact); `o0_audit.ps1 -Check` OK: `unsafe` **1 920** (std 76 / selfhost 1 844), reasoned **128/1 920**, coverage **56.64 %** (`logical=43831`, `unsafe_lines=19004`, `unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**; notes `8481411`; còn `noexcept`/`#pragma pack`/mangle spec trong chữ ký hàm/C++ interop/8 kiểu `std/`). Rev 22 — **O6a layout ABI (LLP64 + MSVC) xong, vtable còn làm**: migration `long`→`int32`/`int64` (`187010a`) + re-bless `249` (`c530a95`); LLP64 `long`=4/4, `max_align_t`=8/8 (`8a54cf5`); layout struct MSVC với base lồng nhau, primary base đa hình ở offset 0, base poly khác rồi base không poly rồi field riêng; sửa `Emitter.setup` copy `bnames`/`bn_n`/`bn_cap` (`8a54cf5`/`a02073c`); cập nhật fixture 257/258/260/268 (`e0ab85f`); re-bless chọn lọc 34 fixture `expected:O6a` (`e7d67b2`); ABI gate **PASS 45/45**; golden **1 190 fixture / 14 074 check / 0 lỗi**; bootstrap stage1==stage2 `B97ABBDA…` (27 285 504 B); `check_repro.ps1` REPRO PASS (91 artifact); `o0_audit.ps1 -Check` OK: `unsafe` **1 823** (std 76 / selfhost 1 747), reasoned **128/1 823**, coverage **56.57 %** (`unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**; notes `954505f`; còn vtable MSVC (COL/`??_7...@@6B@`/per-base/thunk/`noexcept`/`#pragma pack`/mangle spec/8 kiểu `std/`). Rev 21 — **mở O6a Demeter, M1 xong**: chốt precondition — `spec/types.md` §2.2 `long` = 4 byte (LLP64/Win64) · 8 byte (LP64/Linux x64), ánh xạ `int32`/`int64` (`6594028`); `spec/deferred.md` §2.3 quyết định O6a = MSVC/LLP64 Win64, O6b = Itanium/LP64 Linux, một ABI mỗi binary, `max_align_t` 8/16, không hai ABI trong một binary (`12d4339`); fixture ABI `selfhost/abi/o6a_abi_layout.vyn` + reference C++ `o6a_abi_ref.cpp` + golden `expected.txt` 45 dòng (`clang++ -target x86_64-pc-windows-msvc -std=c++17`; `3e7f573`); cổng `selfhost/o6a_abi.ps1` (`ba65e32`) — baseline Vyn O5: **FAILED 18/45** dự kiến (`long` 8/8, `max_align_t` 16/16, S1 32 & offset 0/8/16/24, Inner 16/8, Outer 32/8, C 24 & vptr count 1; S2/S3/P khớp); codegen O6a chưa sửa; O6b vẫn chặn. Rev 20 — **thêm reason comment O4/O5**: `eac698c` thêm 84 dòng `// O4:`/`// O5:` trực tiếp trên các khối `unsafe` thêm/đổi ở O4–O5 (9 file: `pipeline` 1, `hir_builder` 14, `mir_builder` 55, `module_io` 1, `parser` 5, `std/hash_map` 2, `std/slice` 1, `std/unique_ptr` 4, `std/vector` 1) → khối có lý do **44 → 128 / 1 801**; `unsafe` vẫn **1 801**, coverage **56.33 %** (không đổi), R-false-accept **6/12 = 50.0 %**, `o0_audit.ps1 -Check` OK). Rev 19 — **audit độc lập xong**: 2 subagent độc lập Codex + Antigravity (không viết O0–O5, chỉ đọc repo, scratch riêng) chạy lại đủ 6 việc §6.1 → **PASS 6/6** cả hai: 57/57 mục loại A đóng, **0 `accepted`/0 `open`/0 quá hạn**, R-false-accept **6/12 = 50.0 %** (rejected-wrong 0), coverage **56.33 %** (`unverified_lines=1017`), **1 801** khối (selfhost 1 725 / std 76) / **44** có lý do, golden **1 190 fixture / 14 074 check / 0 lỗi** (10/10 mode), stage1==stage2 27 267 584 B + `check_repro.ps1` REPRO PASS 91 artifact; §6.5 ghi finding (44/1 801 có lý do, O3–O5 0 comment; 6/12 negative accepted; M2 muộn; doc drift đã sửa `5d61b3c`/`cea81f1`/`4adaad5`; SHA đổi theo git stamp `C17C742B…`/`9C380C3D…`/`BDE20FAF…`); chữ ký ✅ 2 auditor độc lập. Rev 18 — **chốt M2 + ghi nhận audit độc lập**: `ORACLE_BUGS.md` §10 đóng nốt M2 (hết hạn O3; oracle `serializeType` không còn, `module_io.vyn` escape/unescape base name mọi vị trí, `17_export_long_long.vyn` golden xanh 11/11 check) → **0 `accepted`, 0 `open`, 0 quá hạn**; thêm §6.5 tách bằng chứng đo (6 việc §6.1 xanh trên `2bddbe1`, stage1 `C17C742B…`) khỏi chữ ký độc lập — **⏳ chờ chữ ký người ngoài O0–O5**; O6a chưa mở cho tới khi có chữ ký hoặc bạn chủ động bỏ qua). Rev 17 — **O5-D3 xong**: overload method theo trailing `const` (`T& get()` + `const T& get() const`), `this` mang cờ const, `return this.get();` qua lifetime check; `std/` chuyển sang overload cùng tên (`get`, `operator*`, `operator[]`) thay `cget`/`cref`/`at`; side-table `mconst_` song song `mpool_`, `ModMethod` 128 B (`is_const`), `HFunction` 176 / `HExpr` 160, mangle `ABV`; fixture mới `o5d3_const_overload.vyn` + 248/249 + re-bless 7 fixture; R-false-accept **6/12 = 50.0 %** (không đổi); R-ref **45/45**; `unsafe` **1 801** (std 76 / selfhost 1 725); coverage **56.33 %** (std 46.82 %, selfhost 56.70 %, `unverified_lines=1017`); `--audit-unsafe` corpus=447 (files=1206 failed=433, A=426, B1=31, B2=0, C2=4), selfhost=5734 (files=31 failed=0, A=5620, B1=96, B2=0, C2=30), std=206; golden **1 190 fixture / 14 074 check / 0 lỗi** (10/10 mode), bootstrap stage1==stage2 `C17C742B…`, `check_repro.ps1` REPRO PASS (91 artifact, stage1 `C17C742B…`), `o5_borrow.ps1` PASS (fixtures=4, borrow accounting files=40/134/42), `o0_audit.ps1 -Check` OK; L11 std 107/15=7.133 ≤ selfhost 2106/19=110.842; ABI không đổi (`rt.obj` `DAFD7D23…`); `o4_provenance.ps1` PASS). Rev 16 — **O5 Hephaestus xong**: NLL-lite last-use + reborrow (`lu_*`/`su_*`/`rr_*` side-table, không thêm field pool); `std/` accessor `T&`/`const T&` (`unique_ptr`: `get`/`cget`/`operator*`/`cref`/`has_value`; `vector`/`slice`: `operator[]`/`at`; `hash_map`: `get`/`cget`/`operator[]`/`at`/`find_slot`; giữ `T*` chỉ ở 4 hàm biên FFI `release`/`cstr`/`arena_alloc`/`arena_alloc_array`); `ModuleWriter`/`Reader` serialize `is_const`/`is_ref`/`ptr_depth`; 4 fixture O5 + 248/249 re-bless `expected:O5`; R-false-accept **6/12 = 50.0 %** (không đổi); R-ref **45/45** (0 refused; O5-D1 teardown-crash `cgdrive.vyn` đã sửa `22d2645`/`b735375`, O5-D2 `export extern "C"` `aa375ac`/`2a772e6`/`3e6911b`/`847922a`/`d745784`); `unsafe` **1 794** (std 76 / selfhost 1 718); coverage **56.33 %** (std 46.82 %, selfhost 56.70 %, `unverified_lines=1017`); `--audit-unsafe` corpus=495 (A=473, B1=32, B2=0, C2=4), selfhost=5727 (A=5599, B1=110, B2=0, C2=30), std=206; golden **1 189 fixture / 14 063 check / 0 lỗi** (10/10 mode), `check_repro.ps1` REPRO PASS (91 artifact, stage1 `544EEA4F…`), `o5_borrow.ps1` PASS, `o0_audit.ps1 -Check` OK; L11 std 107/15=7.133 ≤ selfhost 2102/17=123.647, std T* allowlist còn 4 hàm; ABI không đổi (`rt.obj` `DAFD7D23…`); `o4_provenance.ps1` PASS). Rev 15 — **O4 Hermes xong**: `discard e;` (keyword, AST kind 19, HIR kind 16, MIR `st_discard`) + lint must-use `expected<T,E>` phía HIR (`unused expected value; use 'discard' to ignore it`); provenance side-table arena (whitelist ident→ident §7.6) + `--audit-provenance` chỉ hiển thị; `std/expected.vyn` thêm `has()`/`value_or()`/`map()` (template tự do, splice từ source khi import `.vym`); R-false-accept **6/12 = 50.0 %** (không đổi); R-ref **44/45**; `unsafe` **1 740** (std 68 / selfhost 1 672); coverage **56.16 %** (std 46.10 %, selfhost 56.54 %, `unverified_lines=1017`); `--audit-unsafe` sites corpus=479 (A=457, B1=32, B2=0), selfhost=5622 (A=5494, B1=110, B2=0), std=206; 1185 fixture golden xanh 10/10 mode, `check_repro.ps1` REPRO PASS; ABI không đổi (`rt.obj` `DAFD7D23…`); `o4_provenance.ps1` PASS). Rev 14 — **O3 Themis xong**: `unverified { }` chạy thật (`in_unverified()`/`unverified_depth_`, AST kind 18, HIR kind 15, MIR `st_unverified`); `unsafe` = **A + C2** — 5 guard early-return B1/B2 gỡ, `check_store` (I4) và C1 giữ nguyên; quyết định **không** early-return sau O2 ghi ở `O_NOTES.md` §O3; corpus âm: `n7`/`n10` bị từ chối → **R-false-accept 6/12 = 50.0 %**; R-ref **44/45** (không đổi); `unsafe` **1 723** (std 68 / selfhost 1 655, 44 khối có lý do); coverage **56.03 %** (std 45.52 %, selfhost 56.43 %, `unverified_lines=1017`); `--audit-unsafe` sites corpus=479 (B1=32, B2=0 — B1 chỉ trong `unverified`), selfhost=5570 (B1=110, B2=0), std=206 (B1=0); 1181 fixture golden xanh 10/10 mode, `check_repro.ps1` REPRO PASS; ABI không đổi (`rt.obj` `DAFD7D23…`). Rev 13 (2026-12-19) — **O2 Athena xong**: `BorrowState.has_mutable` → `mutable_depth` (đối xứng `shared_count`: `+= 1` khi cấp, `-= 1` khi release, không xuống âm), `release_borrows_in_scope` tìm innermost→outermost như `check_borrow`/`check_assign_borrow`; trace `borrow:` chỉ in dưới `--audit-unsafe`; 2 fixture accounting mới (`expected:O2`), `o2_accounting.ps1` **PASS** (25 file, 68 dòng borrow, 22 dòng scope, không âm/không dư); R-false-accept giữ **7/12 = 58.3 %**; `unsafe` **1 743** (std 68 / selfhost 1 675, 44 khối có lý do); coverage **55.95 %** (std 45.52 %, selfhost 56.34 %); 10/10 mode golden xanh (1 169 fixture, `c` 3 507, `o` 2 338, `run` 48, `link` 930 check — 0 lỗi), `check_repro.ps1` REPRO PASS (91 artifact); `audit_unsafe.ps1` sites=469 (không đổi); ABI không đổi (`rt.obj` `DAFD7D23…` không đổi); §5 điền số O2. Rev 12 (2026-12-19) — **O1 Prometheus xong**: `std/arena.vyn` + migrate `selfhost/` + `std/`; R-false-accept giữ **7/12 = 58.3 %**; RSS hai lượt lệch **0.45 % / 0.34 %** (≤ 5 %); coverage **55.94 %** (không giảm từ 55.24 %); `unsafe` **1 735** (std 68 / selfhost 1 667, 35 khối có lý do); 10/10 mode golden xanh (1 167 fixture), `check_repro.ps1` REPRO PASS; ABI không đổi; B-C3/B-C19/B-R2 đóng trong `ORACLE_BUGS.md` §10; §5 điền số O1; **O1 bao gồm re-freeze `golden/manifest.txt` `runtime_sha256`/`runtime_size`** theo `rt.obj` mới (`DAFD7D23…`, 11 743 B), không còn cảnh báo "runtime differs". Rev 11 (2026-12-18) — **Iris đóng băng bàn giao** ở repo riêng `vynlang/Iris` / `D:\project\vyn-iris` (commit `32d87da`/`ec93c1f`, 2026-12-17, `docs/HANDOFF-FREEZE.md`); §2.3 + §5 ghi nhận. **R-false-accept đã đo**: 7/12 = **58.3 %** bằng `selfhost/o0_negative.ps1 -Driver bin/vyn.exe` (7 `accepted`, 4 `rejected`, 1 `rejected-wrong`); `o0_audit.ps1 -Check` học trạng thái thứ tư `rejected-wrong` và in R-false-accept; §5 điền số O0. Rev 9 (2026-12-12) = **O0 Zeus xong**, baseline **1 734** khối `unsafe`, **0/1 734** có lý do, coverage **55.24 %**)
- **Người tạo**: User + AI
- **Thay thế**: dòng `I*` của [PLAN.md](PLAN.md) — PLAN.md đóng băng tại trạng thái hiện có,
  không xoá; Olympia là dòng kế tiếp cho tới khi đóng nợ xong mới quay lại mở tính năng.
- **Tiền đề**: [OLD_PLAN2.md](OLD_PLAN2.md) (0.5 self-host + 0.6 H10, ✅), [PLAN.md](PLAN.md)
  (0.7.1 + I1…I1d, 🚧 dừng)
- **Mã commit**: `O0`–`O5` (Olympia) và `O6a`/`O6b` (Olympia mở rộng). Tên thần trong commit message để đọc dễ, **mã số là thứ grep được**.

---

## 0. Vì sao đóng 0.7.1 và mở Olympia

Các số dưới đây **đã được O0 đo lại** bằng `pwsh -NoProfile -File selfhost/o0_audit.ps1`
trên `HEAD = f343e6b` (2026-12-12), và chép nguyên từ `selfhost/O_NOTES.md` §O0. Hai con số
của bản nháp cũ đã **sai** và được sửa tại chỗ:

| Số đo | Giá trị | Nguồn |
|---|---|---|
| Khối `unsafe { }` trong `selfhost/` + `std/` (không corpus) | **1 734** | `o0_audit.ps1`, 44 file — *bản nháp ghi 1 737, sai vì đếm cả 3 chỗ nằm trong comment/chuỗi của `parser.vyn`* |
| `__vyn_alloc` + `__vyn_free` — **call site** | **1 012** | `o0_audit.ps1` — *bản nháp ghi 1 039, sai vì đếm cả 27 lần nhắc trong comment/chuỗi* |
| `this.u.<union>` — union không tag | **308** | `o0_audit.ps1` |
| `(void*)` cast | **102** | `o0_audit.ps1` |
| `->` deref | **415** | `o0_audit.ps1` — *bản nháp ghi 529; 529 là số lần xuất hiện `->` kể cả trong chuỗi/comment* |
| `require_unsafe(...)` call site | **16** (chỉ kiểm luật, không cấp năng lực) | `o0_audit.ps1` |
| Chữ ký hàm trả/nhận `T*` | **277** | grep (O0 chưa đo lại — không nằm trong 3 chỉ số nghiệm thu) |
| `unverified` trong compiler | **0** | `o0_audit.ps1` |
| `unsafe fn` | **0** | `o0_audit.ps1` |
| Khối có `// O<n>: <lý do>` (luật L4′) | **0 / 1 734** | `o0_audit.ps1` — mẫu số thật của Olympia |
| **Line coverage ngoài `unsafe`** | **55.24 %** | `o0_audit.ps1` — 18 124 dòng trong `unsafe` / 40 494 dòng logic |
| Commit có sửa `selfhost/` kể từ `0.5-baseline` | **152**, trong đó **60** (~40%) là fix | `git log` |

**Kết luận.** Compiler tự dựng cơ chế bắt `unsafe` (16 điểm `require_unsafe`) rồi dùng
chính nó để thoát `unsafe` 1 734 lần, trong khi cơ chế thay thế (`unverified`) chưa chạy
một dòng nào. Đây là **nợ cấu trúc**, không phải nợ phong cách: ba tính năng thiếu trong
ngôn ngữ và `std/` (arena, tagged union, `T&` thật) đã bị thay bằng `T*` + `unsafe`.

**Vì sao dừng 0.7.1 chứ không mở thêm tính năng.** Nếu mở I3b/I4 theo PLAN.md cũ, mỗi
thay đổi ngữ nghĩa lại phải migrate `selfhost/` ngay trong cùng commit (PLAN.md P9), tức
tái diễn vòng `I1 → I1b → I1c → I1d-1..-11 → 6 commit sửa trích dẫn`. Olympia đảo ngược
thứ tự: **dọn `selfhost/` trước, mở tính năng sau.**

---

## 1. Luật bất biến của dòng Olympia

| # | Luật | Kiểm bằng |
|---|------|-----------|
| **L1** | **Không thêm cú pháp người dùng** trong suốt Olympia. Tagged union, `enum` có payload, `T&` mới — tất cả thuộc 0.8 | review + `git diff spec/` |
| **L2** | **Mỗi chiến dịch một cam kết số.** Không có số đầu ra thì không mở chiến dịch | bảng §3 |
| **L3** | **Đo trước, sửa sau.** Baseline ghi ở O0; không có baseline thì không sửa | `O0` |
| **L4′** | **Mỗi khối `unsafe` phải có lý do.** Dòng comment `// O<n>: <lý do>` ngay trên khối, cùng commit. Khối không có lý do **không được tính** vào cam kết số | `audit_unsafe.ps1 -Explain` |
| **L5** | **Golden-self, không golden-oracle.** Hành vi mới ghi `provenance=expected:O<x>`; record oracle cũ đóng băng vĩnh viễn | `selfhost/golden/manifest.txt` |
| **L6** | **R-ref ≤ 2%.** Số lần compiler từ chối code hợp lệ trên chính `selfhost/` + `std/`; vượt ngưỡng thì sửa **luật**, không sửa **code** | `O0` + mỗi chiến dịch |
| **L7** | **Trật tự `has_mutable` trước `unverified`.** Không đảo — lý do ở dưới | review O2/O3 |
| **L8** | **Audit độc lập là đơn vị nghiệm thu.** Mỗi chiến dịch xong phải qua bộ fixture **không do nó viết**: 57 mục [selfhost/ORACLE_BUGS.md](selfhost/ORACLE_BUGS.md) loại A + corpus âm | §4 mỗi chiến dịch |
| **L9** | **`accepted` phải hết hạn.** Mọi mục `accepted` mang chiến dịch hết hạn (`accepted until O3`). Quá hạn mà vẫn `accepted` → cổng CI đỏ | `selfhost/ORACLE_BUGS.md` |
| **L10** | **`unsafe` là chỉ số định hướng, không phải bằng chứng.** Không chiến dịch nào được nghiệm thu chỉ vì tổng `unsafe` giảm | review cuối mỗi chiến dịch |
| **L11** | **`std/` tuân cùng luật với `selfhost/`.** Không miễn trừ, không "để sau", không hai chuẩn — lý do ở §2.2 | `audit_unsafe.ps1 -Split` |
| **L12** | **Bản đồ ABI đóng băng trước O0.** Tài liệu Iris (ánh xạ ABI Vyn ↔ C++) phải có bản trước khi mở O0; Olympia **chỉ đọc**, không sửa layout class, không sửa mangle, không sửa `max_align_t` — lý do ở §2.3 | `git diff selfhost/codegen/emitter.vyn` + review |

**Vì sao L4′ (chống chơi số).** Cách nhanh nhất để hạ tổng `unsafe` là **gộp khối**:
hai khối liền kề thành một, hoặc bọc `unsafe` quanh cả một hàm. Tổng giảm, nợ không giảm.
Cách khác: **bọc `unsafe` quanh code không cần nó** rồi gộp vào khối đã có. Luật L4′
buộc mỗi khối phải khai **nguyên nhân rời rạc**, nên gộp hai nguyên nhân thành một khối là
**hồi quy**, không phải tiến bộ. Script đếm **số khối có lý do**, không chỉ số khối.

**Vì sao L7.** [spec/ownership.md](spec/ownership.md) §7.3 (dòng 339–355) chọn **không
early-return** trong `unverified` *vì* `has_mutable` là boolean: set `has_mutable = 1` sẽ
đè borrow mutable đang sống ở scope ngoài, release set `= 0` làm borrow ngoài biến mất
khỏi tầm kiểm tra. Nghĩa là chính sách `unverified` hiện tại **được dựng trên bug**.
Làm O3 trước O2 thì O3 phải sửa lại lần hai — đúng loại fan-out cần tránh.
**Sau O2**, O3 đã đo lại và **vẫn chọn không early-return**: `register_borrower` bỏ hẳn
guard nên `return true` sớm sẽ đăng ký `ar_` mà không tăng `bsc_` (accounting âm); lý do
đầy đủ ở `selfhost/O_NOTES.md` §O3.

**Vì sao L8/L9/L10.** Tổng `unsafe` đo **độ phủ của máy kiểm tra**, không đo **code đúng**.
Hai chiến dịch cùng hạ 1 734 → 400 có thể khác nhau một trời một vực: một cái xoá cấp phát
tay bằng arena đúng, một cái bọc cả `main()` trong một khối. Tệ hơn, một arena sai một chỗ
có thể làm compiler **chấp nhận** code hỏng ở nhiều chỗ hơn *trong khi* `unsafe` giảm.
Vì vậy nghiệm thu phải dựa trên **audit độc lập** (L8) và **`accepted` hết hạn** (L9).

---

## 2. Bảng chiến dịch

| Mã | Thần | Nội dung | Cam kết đo được | Định hướng `unsafe` | Cần đổi ngôn ngữ? | Trạng thái |
|---|---|---|---|---|---|---|
| **O0** | **Zeus** | ✅ **xong** — Cổng đo: `o0_audit.ps1` phân loại theo nguyên nhân + đếm khối **có lý do**; chốt baseline; định nghĩa R-ref; dựng **corpus âm độc lập** và **bảng audit `ORACLE_BUGS.md`** | baseline + **R-ref** + **R-false-accept** + **line coverage của phần đã kiểm** | 1 737 | **Không** | 📋 |
| **O1** | **Prometheus** | ✅ **xong** — `std/arena.vyn` + thay `__vyn_alloc`/`__vyn_free` tay bằng arena | **R-false-accept không tăng**; 0 rò rỉ qua 2 lượt corpus lớn; 57 mục `ORACLE_BUGS.md` không mục nào mới đỏ | 1 735 | **Không** | 📋 |
| **O2** | **Athena** | ✅ **xong** — `BorrowState.has_mutable` → `mutable_depth` (đối xứng `shared_count`); `release_borrows_in_scope` innermost→outermost như `check_borrow`/`check_assign_borrow`; trace `borrow:` chỉ dưới `--audit-unsafe`; 2 fixture `expected:O2` + `o2_accounting.ps1` | Fixture accounting xanh (không âm, không dư); **corpus âm**: borrow lồng nhau bị chặn đúng | 1 743 | **Không** | 📋 |
| **O3** | **Themis** | ✅ **xong** — `unverified { }` chạy thật; `unsafe` mất B1/B2 (`unsafe` = A + C2); 12 fixture âm/dương + corpus âm `n7`/`n10` reject; migrate `selfhost/` + `std/` | **Toàn bộ fixture dương cũ vẫn chấp nhận** (R-ref 44/45); **corpus âm**: R-false-accept 6/12 = 50.0 %; `unsafe` = A + C2 (`--audit-unsafe` không còn B1/B2 cho `unsafe`) | 1 723 | **Không** (chỉ đổi ngữ nghĩa `unsafe`) | 📋 |
| **O4** | **Hermes** | ✅ **xong** — `discard e;` + lint must-use `expected<T,E>`; provenance side-table arena + `--audit-provenance`; API `has()`/`value_or()`/`map()`; 4 fixture + `o4_provenance.ps1` | 0 lần drop `expected` ngầm (bị reject); `discard` xuất hiện trong provenance output (`b <- a <- r`, `<expr>`) | 1 740 | **Có** (`discard`) | 📋 |
| **O5** | **Hephaestus** | ✅ **xong** — NLL-lite last-use + reborrow (`lu_*`/`su_*`/`rr_*` side-table); `std/{unique_ptr,vector,slice,hash_map}` accessor `T&`/`const T&` + overload cùng tên theo trailing `const` (`get`, `operator*`, `operator[]`; O5-D3 thay `cget`/`cref`/`at`); `has_value`/`find_slot`; 5 fixture O5 + 248/249 `expected:O5`; `o5_borrow.ps1` | R-ref **45/45** (0 refused); R-false-accept **6/12 = 50.0 %** (không tăng); coverage **56.33 %** (từ 56.16 %); L11 std 7.133 ≤ selfhost 110.842 | 1 801 | **Có** (ngữ nghĩa `T&`) | 📋 |
| **O6a** | **Demeter** | **Olympia mở rộng, Windows** — ABI **MSVC/LLP64**: fixture ABI (`sizeof`/offset `vptr`/thứ tự vtable/ký hiệu), layout `8` kiểu `std/` khớp C++ | `.cpp` gọi được kiểu `std/vector` **không wrapper** trên **Win64**; fixture ABI xanh; **0 fixture** cũ đỏ | không áp | **Có** (RTTI slot, thunk `this`) | 🚧 **đang làm** — §O6a (M1, LLP64 + layout MSVC, vtable/RTTI/thunk, mangle spec, `#pragma pack`, `noexcept`, member-template call xong: ABI gate PASS 87/87, golden 0 lỗi; còn C++ interop/8 kiểu `std/`) |
| **O6b** | **Persephone** | **Olympia mở rộng, Linux** — ABI **Itanium/LP64**: cùng bộ fixture, ngữ nghĩa `long` = 8 byte | `.cpp` gọi được trên **Linux**; fixture ABI xanh; `check_golden` xanh trên golden **keyed theo nền tảng** | không áp | **Có** | ✅ **M1–M4 xong** — đích `--platform linux-x64` + layout LP64 + IR; runtime/driver/link Linux + seed ELF; M3 Itanium (mangle/layout/vtable/RTTI/thunk + interop Linux 20/20); M4 `freeze_golden.sh`/`update_golden.sh` Bash + `selfhost/golden/linux/` 1 211 fixture / 14 327 check / 0 lỗi; `build.sh --golden` PASS; Win64 golden 1 195/14 143/0 không đổi |

> **O6a đã mở** (ba câu hỏi §2.4 đã chốt theo nền tảng, precondition ghi ở `types.md`/`deferred.md`,
> fixture ABI + golden + cổng đã có). **O6b M1–M4 đã xong và nghiệm thu xong** sau O5.5 Hecate: lớp
> nền tảng (golden keyed, chuẩn hoá đường dẫn, harness Bash Linux), runtime/driver/link flags Linux,
> seed ELF, Itanium ABI và golden Linux đều đã có; `build.sh --golden` PASS, golden Win64 không bị
> đụng. Hai nền tảng vẫn là hai chiến dịch riêng.

**Thứ tự là bắt buộc**: **Iris** → O0 → O1 → O2 → O3 → O5 **→ (O6a → O6b, nếu mở)**. **O4 có
thể chạy song song với O2** (`expected` không phụ thuộc `has_mutable`) nhưng **không** được chạy
trước O2 nếu có ý định đụng chính sách `unverified`.

**O6a và O6b đứng sau khi Olympia đóng**, vì cả hai là **mở tính năng**, không phải trả nợ
(§2.4). Chúng có mã riêng và bị chặn riêng: O6a chặn ở câu hỏi data-model, O6b chặn ở **golden
chưa keyed theo nền tảng** (§2.5) — chặn của O6b **không** phải chặn của O6a, nên đừng gộp.

**Iris đứng trước O0** (§2.3, luật L12): nó chỉ là **tài liệu**, không sửa compiler, không
re-bless golden — nhưng nó **đóng băng bản đồ ABI** trước khi Olympia làm xáo trộn layout
`std/`. Làm Olympia trước thì Iris phải mô tả một cái đã trôi, và người đọc không phân biệt
được phần nào là ABI cố ý, phần nào là hệ quả phụ của arena.

### 2.1. Ánh xạ Vyn ↔ Rust (nền của O2 và O5)

| Vyn | Rust | Trường borrow checker | Ghi chú |
|---|---|---|---|
| `T&` | `&mut T` | **`has_mutable`** (đúng ra là `mutable_depth`) | O2 sửa counter cho trường này |
| `const T&` | `&T` | **`shared_count`** | `shared_count` **đã là counter** — bất đối xứng với `has_mutable` là **bug**, không phải thiết kế |
| `T*` | `*mut T` | không theo dõi | chỉ trong `unsafe`; FFI cần |
| `T` (giá trị) | `T` | move state | C++ copy semantics + `move(x)` |

**Vì sao bảng này quan trọng.** Nó cho thấy O2 không phải "thêm khái niệm" mà là **làm
cho hai trường đối xứng**: `shared_count` đã đếm nhiều `const T&` từ đầu, còn `has_mutable`
thì không đếm nhiều `T&`. Sửa `has_mutable` thành counter chính là làm cho §3.1 và §3.2
của spec đúng **như đã viết**.

**Đo được: compiler đã bỏ rơi chính kiểu an toàn nó có sẵn.** Trong `selfhost/` + `std/`:

| Dạng | Số lượng |
|---|---|
| Chữ ký hàm dùng `T*` | **277** |
| Khai báo `T&` thật (regex loại `&&`/bitwise) | **19** |
| `const T&` | **~4** |
| Deref `->` | **415** |

Tức compiler **có** `T&` trong ngôn ngữ, **có** `const T&` trong spec, nhưng chỉ dùng **19** lần
so với **277** lần dùng `T*` + `unsafe`. Đây là nợ **thật** mà O5 trả — và cũng là lý do
O5 phải đứng **sau** O3: `T&` chỉ hữu ích khi `unsafe` không còn tắt B1/B2.

### 2.2. `std/` không được miễn trừ (luật **L11**)

| # | Luật | Kiểm bằng |
|---|------|-----------|
| **L11** | **`std/` tuân cùng luật với `selfhost/`.** Mọi chiến dịch O0–O5 áp lên **cả hai** thư mục; con số trong §3 tính trên `selfhost/` + `std/` gộp, và mỗi chiến dịch phải báo **hai dòng riêng** để không có chỗ trốn | `audit_unsafe.ps1 -Split` |

**Vì sao phải ghi thành luật.** `std/` là chỗ **người dùng học theo**. Nếu `selfhost/` viết
`T&` mà `std/` viết `T*` + `unsafe`, thì trình biên dịch *đúng* còn thư viện *dạy sai* — và
người dùng mới sẽ copy `std/`, không copy `selfhost/`. Một luật chỉ áp cho code nội bộ là
luật sẽ chết khi mở 0.8 (giai đoạn **chỉ thư viện**).

**Hệ quả cụ thể cho O5.** 5 trong 19 khai báo `T&` hiện có nằm ở `std/`
(`unique_ptr` 2, `vector` 1, `slice` 1, `hash_map` 1) — tức `std/` **đã** dùng tham chiếu
thật, chỉ là chưa nhất quán. O5 không được để `std/` tụt lại sau `selfhost/`: accessor của
`vector`, `slice`, `hash_map`, `unique_ptr` phải chuyển cùng đợt, và `std/` là nơi **viết
mẫu** cho `const T&` (hiện chỉ **~4** chỗ dùng trên toàn repo).

### 2.3. Iris — bản đồ ABI đóng băng **trước** O0 (luật **L12**)

> **Trạng thái (cập nhật 2026-12-18):** Iris **đã xong và đóng băng bàn giao** ở repo
> riêng [`vynlang/Iris`](https://github.com/vynlang/Iris) (bản cục bộ `D:\project\vyn-iris`),
> commit `32d87da` / `ec93c1f` (2026-12-17), điểm vào là `docs/HANDOFF-FREEZE.md`:
> `verify.py` 45 khẳng định, 0 dòng sai trên cả hai nền; mọi việc còn lại thuộc `ivyc`.
> Sản phẩm chính: `docs/ABI-MAP.md`, `docs/ABI-SYMBOLS.md`, `docs/ABI-VTABLE.md`,
> `docs/windows/TYPE-MAP.md`, `docs/stdlib/*.md`. Hợp đồng hai chiều giữ nguyên: Olympia ghi
> mọi thay đổi layout `std/` vào `O_NOTES.md` để Iris đọc lại (`docs/UNWRITTEN.md` §4).

**Quyết định: Iris bắt đầu và xong** trước khi O0 mở. Iris là **tài liệu**, không sửa
compiler — nên nó rẻ, không có golden nào phải re-bless, và nó **kéo ABI ra ánh sáng trước**
khi Olympia làm xáo trộn `std/`. Làm ngược lại (Olympia trước, Iris sau) có nghĩa: Olympia
định hình layout `std/` một cách **vô thức**, rồi Iris phải sống chung với cái đã trôi.

**Vì sao phải làm trước, không phải sau.** Hiện repo nói **hai điều ngược nhau**:

| Nguồn | Nói |
|---|---|
| `docs/Interoperability/Cpp_Interoperability.md` (cũ) | *"Vyn's ABI **is** C++"*, *"strictly targets the host C++ ABI"* |
| [spec/deferred.md](spec/deferred.md) §2.3 | *"**Không được ghi là tương thích ABI**"* |
| [spec/vyn07.md](spec/vyn07.md) §ABI | *"Object Vyn **không** tương thích Itanium lẫn MSVC"* |

Nếu Iris soạn bảng ánh xạ trên nền `docs/` cũ, nó sẽ dựa vào một lời hứa **không có thật**.
`docs/` đã được sửa ở rev 6 của kế hoạch này (xem §5) để trỏ về `deferred.md`.

**Đầu vào của Iris phải chốt (đo được, không suy đoán):**

| Hạng mục | Hiện trạng (file:line) | Ghi chú |
|---|---|---|
| Data model | `long` **4 byte trên Win64 (LLP64)**, 8 byte trên Linux (LP64) — `spec/types.md` §2.2 đang ghi sai ("8 byte (x64)") | sửa ở O0 |
| Mangle hàm | **MSVC** (`?f@PB@@YHAAV@Z`), `emitter.vyn:2274` | |
| Mangle vtable | **hình dạng Itanium** `_ZTV<struct>`, `emitter.vyn:5435` | **hai hệ trộn** |
| RTTI slot đầu vtable | **không có** | `dynamic_cast`/`typeid` C++ không chạy |
| Thunk `this` đa kế thừa | **không có** | |
| `max_align_t` | **16** (LLVM x64), MSVC là **8** — `vyn07.md:113` | lệch đã biết, chưa sửa |
| Template specialization | **không mangle được** — `emitter.vyn:2084` rơi `fail` | |

**Sản phẩm của Iris** (đủ để Olympia không phải đoán): bảng `kiểu Vyn → kiểu C++ → ký hiệu
mangle → kích thước ≤ LP64/LLP64`; bảng layout class (`vptr` slot 0, thứ tự base, destructor);
bảng **7 kiểu `std/`** chạm ABI (`vector`, `string`, `hash_map`, `hash_set`, `slice`,
`unique_ptr`, `optional`/`expected`, `rt.__vyn_file`).

**Trần của Iris — nó không được phép quyết layout.** Iris **mô tả** cái Vyn đang có (hoặc
đề xuất cho 7.x); nó **không** đổi `sizeof`, không đổi vị trí `vptr`, không thêm RTTI slot.
Lý do: đó là **thay đổi ABI**, và L1 của Olympia + `deferred.md` §2.3 đều đặt nó ở 7.x.
Nếu Iris đề xuất đổi layout, đề xuất đó ghi vào §7.x backlog, **không** vào Olympia.

**Điều Iris phải cam kết ngược lại:** sau Olympia, layout của 7 kiểu `std/` **có thể đã
đổi** (arena, `T&`) — Olympia ghi mỗi lần đổi vào `O_NOTES.md`, và Iris phải đọc log đó trước
khi phát hành bản cuối. Đây là hợp đồng hai chiều, không phải một chiều.

**`max_align_t` (16 hay 8) và layout class thuộc 7.x** — `deferred.md` §2.3 đã đặt chúng
ở đó. Iris **được đề xuất**, Vyn chỉ **chốt** khi mở 7.x. Olympia không trả lời hai câu này.

### 2.4. O6a/O6b — Demeter & Persephone: ABI tương thích, **mỗi nền tảng một chiến dịch**

**Ý đưa vào đúng, và việc tách theo nền tảng còn đúng hơn ý ban đầu.** Mốc "trao đổi được object
với C++" là mốc có ý nghĩa thật với người dùng Vyn cấp cao hơn "ít `unsafe`": nó kiểm được bằng
máy (gọi `std/vector` từ một file `.cpp`), và nó là lý do tồn tại của cả dòng
`docs/Interoperability/`. Làm ngay sau O5 là đúng thời điểm rẻ nhất: `std/` vừa được viết lại,
chưa có ai dùng, chưa có ABI nào phải giữ.

**Tách hai nền tảng làm tan ba câu hỏi chặn — đây là lợi ích lớn nhất của việc tách.** Ở bản
trước tôi đặt ba câu như thể phải chọn **một** đáp án cho cả dòng Vyn. Sai. Mỗi câu trả lời là
**"theo nền tảng đang build"**:

| # | Câu hỏi cũ | Trả lời sau khi tách | Ai trả lời |
|---|---|---|---|
| 1 | `long` theo LP64 hay LLP64? | **LLP64 ở O6a, LP64 ở O6b** — giống hệt C++ trên chính nền tảng đó | bạn không phải chọn nữa |
| 2 | Itanium hay MSVC? | **MSVC ở O6a, Itanium ở O6b** — một ABI **mỗi build**, không phải hai trong một binary | bạn không phải chọn nữa |
| 3 | `max_align_t` = 16 hay 8? | **8 ở O6a (MSVC), 16 ở O6b (LLVM x64)** | bạn không phải chọn nữa |

**Chỗ tôi sai ở bản trước, ghi lại để không ai trích dẫn nó:** tôi viết *"cả hai ABI là câu trả
lời bất khả thi"*. Điều bất khả thi là **hai ABI trong cùng một binary**. "Một ABI theo nền tảng"
là chính xác cách `clang` và `gcc` hoạt động — chúng không chọn một ABI cho cả đời, chúng target
ABI của host. Tách O6 thành hai chiến dịch chính là làm theo cách chuẩn đó.

**Cái không tan: ba ràng buộc còn nguyên.**

- **Vẫn vi phạm L1** — nó vẫn là **mở tính năng**, không phải trả nợ. `deferred.md` §2.3 ghi
  *"vi phạm cả Itanium lẫn MSVC là **có chủ ý**"*; trả một món nợ cố ý là tính năng mới. Nên
  O6a/O6b vẫn mang nhãn **"Olympia mở rộng"**, đứng **sau** khi Olympia đóng, không phải chiến
  dịch thứ 7–8 bên trong nó.
- **Chi phí, và giờ là gấp đôi.** `selfhost/golden/manifest.txt` có **844 dòng**; mọi record đụng
  struct/class phải re-bless, và **không** re-bless nào là "sửa cho khớp" — mỗi cái là một quyết
  định ABI phải chứng minh. Tách đôi thì bộ fixture ABI phải có **hai bản**, không phải một bản
  dùng chung.
- **Blast radius vẫn đảo chiều.** O1–O5 giảm dần (O1 chạm cấp phát, O5 chạm accessor). O6a/O6b
  chạm **mọi object**.

**Thứ tự: O6a trước.** Lý do không phải "Windows quan trọng hơn" mà là **kiểm chứng được ngay**:
repo hôm nay build và có golden trên Win64, nên O6a có baseline để so từ ngày đầu. O6b thì không
— xem §2.5. Làm O6b trước là làm trên nền chưa có gì để so.

> **Ghi chú tên.** Giữ `O6a`/`O6b` vì mã số là thứ `git log --grep` tìm được (như mọi chiến dịch
> khác). Tên thần chỉ để đọc: **Demeter** cho bản Windows, **Persephone** cho bản Linux — cùng
> một nữ thần mùa màng và con gái nàng, một nửa ở dưới, một nửa ở trên. Nếu bạn thấy rườm rà thì
> đổi O6b thành `Demeter-B`, không ảnh hưởng gì tới kế hoạch.

### 2.5. Vì sao O6b bị chặn: golden **chưa** keyed theo nền tảng

Đây là chỗ tách O6 làm lộ ra vấn đề lớn hơn ABI. Ba bằng chứng đo được trên `HEAD`:

| Bằng chứng | Số liệu | Hệ quả cho Linux |
|---|---|---|
| `selfhost/golden/compile/objects.tsv` lưu **SHA-256 của file object** | **1 167** fixture | COFF ≠ ELF → **mọi** hash khác, không chỉ record ABI |
| `selfhost/golden/dump/llvm.txt` là dump IR | **800 740 B** | chứa `target triple` + data layout → khác ngay dòng đầu |
| đường dẫn `out.obj` / `rt.obj` trong record | **761** lần, separator `\` | Linux sinh `out.o` và `/` → sai cả **đường dẫn lẫn đuôi** |
| từ khoá nền tảng trong `manifest.txt` | **0** | không có chỗ nào để ghi "record này của nền tảng nào" |

Nghĩa là: **chạy `check_golden.ps1` trên Linux hôm nay sẽ đỏ gần như toàn bộ**, và không phải vì
ABI — vì định dạng object và separator. Và vì `manifest.txt` không có khoá nền tảng, hai chiến
dịch O6a/O6b sẽ **re-bless lẫn nhau vô hạn**: Windows ghi `expected:O6a`, Linux ghi
`expected:O6b`, mỗi bên phá record của bên kia ở lần chạy sau.

**Điều kiện tiên quyết của O6b — phải làm trước, và nó lớn hơn O6b:**

1. **Golden keyed theo nền tảng.** `manifest.txt` thêm `platform=win64|linux`, và
   `check_golden.ps1` chỉ so record khớp nền tảng đang chạy. Không có bước này thì O6b **không có
   baseline**, và tệ hơn: nó làm hỏng baseline của O6a.
2. **Đường dẫn chuẩn hoá hai chiều.** `out.obj`/`out.o` phải thành token `<OBJ>` như `rt.obj` đã
   thành `<RT>` — nếu không thì mỗi nền tảng vẫn còn 761 dòng lệch vô nghĩa.
3. **Một harness build được trên Linux.** Hiện `selfhost/*.ps1` là PowerShell và `build.ps1`
   tìm `D:\Cpp\Clang` — **không có** đường build Linux nào trong repo. Đây là việc **port
   harness**, không phải việc ABI.

Vì vậy tôi đề nghị gọi tên đúng bản chất: **O6b = (port Linux) + (ABI Itanium)**, và phần
**port Linux là phần lớn**. Nếu bạn muốn, tách nó thành một hạng mục riêng đứng trước — tên đề
xuất **O5.5 Hecate** (nữ thần ngã ba đường, canh cổng giữa hai thế giới): golden keyed + đường
dẫn chuẩn hoá + harness Linux, **không** đổi dòng codegen nào. Làm xong Hecate thì O6b chỉ còn
đúng phần ABI.

**Trạng thái (2026-12-22, O5.5 Hecate).** Cả ba điều kiện tiên quyết đã có trong mã/harness:
golden keyed theo nền tảng (`selfhost/golden/<platform>/`, `platform=win64`, chọn theo host),
chuẩn hoá đường dẫn (`<OUT>/<RT>/<CLANG>/<OBJ>/<TMPOBJ>/<EXE>`, separator, bỏ `/Brepro`), và
harness Bash Linux (`selfhost/build.sh`, `selfhost/check_golden.sh`). Phần còn chặn Linux
end-to-end là **seed Linux** (`selfhost/bootstrap/linux/vyn-stage0` chưa có), baseline
`selfhost/golden/linux/` (chưa có, còn thiếu port Bash của `update_golden.ps1`/
`freeze_golden.ps1`) và codegen còn đích Windows (`.obj`, linker MSVC) — phần codegen thuộc
O6b.

---

**Không có trong Olympia** (quyết định dứt khoát, ghi ra để không ai mở lại):

- **Tagged union / `enum` có payload** — 308 khối, nhưng là **thay đổi cú pháp**; thuộc 0.8.
  Ghi nhận: O5 xong vẫn còn ~100 khối `this.u.` cho tới 0.8.
- `unverified fn` (spec/ownership.md §7.7 → 0.7.2) — chờ nhu cầu FFI thật.
- Provenance side-table đầy đủ (§7.6) — chỉ land phần `discard` ở O4.
- Toàn bộ `I7`–`I10` của [PLAN.md](PLAN.md) §8.
- **ABI tương thích** — đã đặt tên thành **O6a/O6b** và đặt **sau** Olympia (§2.4/§2.5). Không
  mở trong Olympia, nhưng cũng **không** phải "quên": nó có chỗ riêng, có điều kiện riêng.

---

## 3. Cam kết số và điều kiện dừng

### 3.1. Ba chỉ số đo chất lượng (L10: đây mới là bằng chứng)

| Chỉ số | Định nghĩa | Đo ở | Ngưỡng |
|---|---|---|---|
| **R-ref** | % file hợp lệ trong `selfhost/` + `std/` bị compiler từ chối | O0, mỗi chiến dịch | ≤ **2%** |
| **R-false-accept** | Số file trong **corpus âm** (chắc chắn phải lỗi) mà compiler **chấp nhận** | O0, mỗi chiến dịch | **không tăng** giữa hai lần đo |
| **Line coverage** | % dòng logic trong `selfhost/` + `std/` nằm **ngoài** khối `unsafe`/`unverified` | O0, mỗi chiến dịch | **không giảm** |

**Corpus âm độc lập** (dựng ở O0, đóng băng, do **không ai trong chiến dịch đó viết**): use-after-move,
double-free, borrow văng ra ngoài scope, đọc sai tag của union, out-of-bounds do `sizeof` sai,
`return` con trỏ tới biến local. Mỗi file có đầu `//@ expect: reject` và mã chẩn đoán.

**Bảng audit `ORACLE_BUGS.md`** (dựng ở O0): 57 mục loại A, mỗi mục một fixture hồi quy,
cột trạng thái `fixed` / `accepted until O<x>` / `open`.

### 3.2. Định hướng `unsafe` (không phải cam kết)

| Mốc | `unsafe` **có lý do** trong `selfhost/`+`std/` | Ghi chú |
|---|---|---|
| Baseline (O0) | **1 734** khối (1 673 `selfhost/` + **61** `std/`), **0** khối có lý do `// O<n>:`, coverage **55.24 %** | toàn bộ khối hiện tại không có lý do |
| Sau O1 | kỳ vọng ~900 | chỉ đếm khối có lý do (L4′) |
| Sau O3 | **1 723** (1 655 `selfhost/` + 68 `std/`, **44** khối có lý do) — kỳ vọng cũ ~800 sai | O3 không xoá khối A: block B1-only → `unverified` (selfhost −20 khối `unsafe`), block trộn A+B1 → `unverified { unsafe { … } }` (vẫn còn khối A); phần A còn lại chờ O5 |
| Sau O5 | kỳ vọng ~400 | R1–R9 che phần lớn `->` |

**Đây là định hướng, không phải nghiệm thu.** Trượt định hướng mà ba chỉ số §3.1 xanh →
chiến dịch **vẫn được nghiệm thu** (và ghi lại vì sao dự tính sai). Ngược lại, đạt định
hướng mà R-false-accept tăng → **trượt**, phải làm lại.

### 3.3. Điều kiện dừng cứng

Trượt bất kỳ điều nào thì đóng Olympia và chuyển sang 0.8 (chỉ thư viện), đúng ranh giới
[PLAN.md](PLAN.md) §0:

1. `check_golden.ps1` xanh trên **golden-self** sau từng chiến dịch (không chỉ ở cuối).
2. `check_repro.ps1` xanh ở các mốc O1, O2, O5.
2b. **L11 vi phạm**: `std/` bị bỏ lại sau một chiến dịch (số `unsafe` hoặc `T*` của `std/`
   giảm chậm hơn `selfhost/`) → dừng, không sang chiến dịch tiếp.
3. **R-false-accept tăng** giữa hai lần đo liên tiếp → dừng, sửa arena/luật trước khi đi tiếp.
4. R-ref ≤ 2% trên corpus `selfhost/` + `std/`; vượt thì **sửa luật**, không nới code.
5. Từ O2 trở đi: `--audit-unsafe` báo đúng số depth, không âm, không dư.
6. **Line coverage giảm** → dừng: `unsafe` nhỏ hơn nhưng logic được kiểm ít hơn là **thua**.
7. Tỉ lệ commit fix / commit code trong 4 tuần gần nhất **không tăng**.

---

## 4. Chi tiết từng chiến dịch

### O0 — Zeus: cổng đo, chốt baseline — ✅ **XONG (2026-12-12)**

**Mục.** Cho mọi chiến dịch sau một số so sánh được. Không có O0 thì mỗi commit chỉ là
cảm giác, và luật P1 của PLAN.md (*đo trước khi sửa*) bị vi phạm ngay chiến dịch đầu.

**Lệnh đo duy nhất.**

```powershell
pwsh -NoProfile -File selfhost/o0_audit.ps1 -Check
```

Tĩnh hoàn toàn — không driver, không build, không C#, không native. Thoát 0 khi baseline
giữ và corpus âm nhất quán; thoát 1 kèm dòng sai.

> **Bản nháp của mục này sai ba chỗ, ghi lại để không ai trích dẫn nó.** (1) Tôi đề xuất
> **mở rộng** `audit_unsafe.ps1`, nhưng script đó *bắt buộc* cần `-Driver` và sẽ chết
> trước cả khi tới phần đếm — O0 không build thì nó vô dụng. O0 cần một script **mới**,
> và đó là `o0_audit.ps1`. (2) Tôi đặt năm chỉ số "in ra là xong", nhưng **R-ref và
> R-false-accept cần compiler** — không có driver thì không có số, chỉ có định nghĩa. (3)
> Tôi tưởng đếm `unsafe` là một regex; nó không phải (xem ba điểm sửa ở dưới).

**Đã làm.**

- `selfhost/o0_audit.ps1` (mới, thuần PowerShell 7): đếm khối theo **cú pháp** (lexer bỏ
  comment/chuỗi) chứ không theo regex; phân loại **nguyên nhân** N1–N5 theo nội dung khối;
  đếm khối có `// O<n>: <lý do>`; tính line coverage; tách `selfhost/` vs `std/`; kiểm tính
  nhất quán corpus âm. `-Json`, `-Explain`, `-Top`, `-Coverage`, `-Split`, `-Check`.
- `selfhost/O_NOTES.md` (mới) §O0: baseline + lệnh tái lập + ba điểm sửa + cái gì **chưa** đo.
- `selfhost/corpus/negative/` (mới): **12** fixture + `manifest.txt`. Mỗi fixture một kỳ
  vọng reject và một mã chẩn đoán. Trạng thái **đã đo**, không đoán: `o0_negative.ps1 -Driver
  bin/vyn.exe` → **7 `accepted` / 4 `rejected` / 1 `rejected-wrong`**, tức
  **R-false-accept = 7/12 = 58.3 %**. `o0_negative.ps1` là script của chính corpus (phân biệt
  `rejected-right` với `rejected-wrong`), `o0_audit.ps1 -Check` chỉ kiểm **tính nhất quán**
  của tập.
- `selfhost/ORACLE_BUGS.md` §10 (mới): **5 mục `accepted`** (M2, P5, B-C3, B-C19, B-R2) có
  **hạn** và điều kiện đóng. **P5 đóng hẳn ở O0** — nó là bug-compat cố ý có fixture, không
  phải nợ.

**Ba số của bản nháp đã sai, và O0 sửa chúng.**

| Số nháp | Số thật | Vì sao sai |
|---|---|---|
| 1 737 khối | **1 734** | 3 chỗ `unsafe {` nằm trong comment/chuỗi của `parser.vyn` (`:60`, `:3490`, `:3520`) |
| 1 039 call cấp phát | **1 012** | 27 lần nhắc `__vyn_alloc`/`__vyn_free` nằm trong comment/chuỗi |
| 529 `->` | **415** | cùng lý do: đếm cả `->` trong chuỗi định dạng |

Thêm một lỗi của **chính tôi** trong phiên này: bản đầu của `o0_audit.ps1` đếm **1 607**
khối, vì nó khớp một khối rồi **nhảy qua** khối đó — bỏ sót mọi `unsafe {` lồng bên
trong. Chênh lệch 127 khối chính là phần lồng nhau. Sửa: đếm **mọi lần xuất hiện**, chỉ
dùng brace matching để đo **phạm vi** từng khối.

**Baseline chốt (`HEAD f343e6b`).**

| Chỉ số | Giá trị |
|---|---|
| Khối `unsafe` | **1 734** (`selfhost/` 1 673 + `std/` 61) |
| Khối có lý do (L4′) | **0 / 1 734** |
| Line coverage ngoài `unsafe` | **55.24 %** (`std/` 45.00 %, `selfhost/` 55.60 %) |
| N1 cấp phát tay | 219 khối / **1 012** site |
| N2 union không tag | 126 khối / **308** site |
| N3 cast xoá kiểu | 62 khối / **102** site |
| N4 deref raw | 156 khối / **415** site |
| N5 kiểm luật | 1 khối / **16** site |

**Phát hiện mà kế hoạch không thấy: 5 khối lớn nhất đều là N1.**

| Dòng | Vị trí | Lớp |
|---|---|---|
| 515 | `mir/interpreter.vyn:3510-4024` | N1, N3, N4 |
| 299 | `mir/interpreter.vyn:2834-3132` | N1, N3 |
| 290 | `hir/hir_builder.vyn:398-687` | N1, N2 |
| 279 | `hir/hir_builder.vyn:10102-10380` | N1, N2, N4 |
| 269 | `parsing/module_io.vyn:1042-1310` | **không lớp nào** |

Bốn khối đầu là N1: mỗi khối dựng nguyên một cấu trúc trong một lần. Đó là lý do **O1
xoá được nhiều hơn mọi chiến dịch khác** — nó đánh vào khối **lớn**, không chỉ khối **nhiều**.

Khối thứ năm là chỗ đáng lo: **269 dòng nằm trong `unsafe` mà không có cấp phát, không
union, không cast, không `->`, không `require_unsafe`**. Hoặc khối đó **không cần thiết**
(O3 nên xoá sạch), hoặc bộ phân loại **thiếu một lớp nguyên nhân**. O0 không phân biệt
được — nó ghi lại để O3 phải xem. **1/1 734 khối chưa giải thích được, và đó là con số
trung thực.**

**Còn thiếu, và ai điền.**

| Chỉ số | Vì sao chưa có | Ai điền |
|---|---|---|
| **R-ref** | cần compiler biên dịch `selfhost/` + `std/`, đếm file bị từ chối | chiến dịch build đầu tiên |
| golden xanh ở HEAD | cần build | người build đầu tiên — **vẫn chưa xác nhận** |
| `accepted` hết hạn đúng luật | là luật tài liệu, không phải phép đo | rà ở mỗi lần đóng chiến dịch |

**R-false-accept đã có số ở O0** (bổ sung rev 10): `bin/vyn.exe` chạy được corpus âm
(`o0_negative.ps1 -Driver bin/vyn.exe`) → **7/12 = 58.3 %** `accepted` (n1, n3, n4, n5, n7, n8,
n9), 4 `rejected` đúng luật (n2, n6, n11, n12), 1 `rejected-wrong` (n10 — parser từ chối vì
`unverified` chưa ship; O3 phải lật nó thành `rejected` với mã B1). O1 giữ con số này **không
tăng** — đây là mốc so sánh của mọi chiến dịch sau.

R-ref có **phương pháp** chốt sẵn để không ai phát minh lại: biên dịch mọi
`selfhost/**/*.vyn` + `std/**/*.vyn`, lấy `số file bị từ chối / số file thử`. Số này chưa
có nghĩa cho tới khi có driver biên dịch được `std/` — `std/` hiện **không có `.vym`
interface** và có **12 file `.obj` cũ**, nên `import vector;` báo *module not found* vì lý
do chẳng liên quan gì tới ngôn ngữ. Sửa việc đó thuộc lần build đầu của O1, **không** thuộc O0.

**Không làm (giữ đúng như đã chốt).** Không sửa compiler, không đụng `spec/`, không
re-bless golden, không build.

---

### O1 — Prometheus: arena, xoá 1 000 khối — ✅ **XONG (2026-12-19)**

**Mục.** Nợ lớn nhất là cấp phát tay. Compiler là chương trình cấp-và-bỏ-theo-pha: HIR
sống đến hết codegen, MIR sống đến hết emit. Rust viết việc này bằng `TypedArena`/
`bumpalo` với **0 `unsafe` ở tầng dùng**; `selfhost/` làm bằng malloc/free tay nên mỗi
`free` là một khối `unsafe`.

**Việc.**

- `std/arena.vyn`: `arena_alloc<T>`, `arena_alloc_array<T>`, `arena_free_all()`,
  `arena_reset()`. **Không** free từng phần tử. **Không** cần `unsafe` ở tầng dùng.
- Đổi theo thứ tự file có `alloc`+`free` nhiều nhất (đo trước khi làm):

  | File | alloc | free |
  |---|---|---|
  | `mir/mir_builder.vyn` | 86 | 86 |
  | `hir/hir_builder.vyn` | 87 | 84 |
  | `parsing/preprocessor.vyn` | 31 | 63 |
  | `mir/interpreter.vyn` | 41 | 48 |
  | `codegen/codegen.vyn` | 19 | 46 |
  | `parsing/parser.vyn` | 37 | 36 |
  | `codegen/emitter.vyn` | 43 | 34 |
  | `app/main.vyn` | — | 30 |

- Mỗi file một commit; đo lại **cả 5 con số** của O0 sau từng commit, không chỉ tổng khối.
- `std/rt.vyn` (24 khối) đi kèm — deallocator của nó là một phần của arena.
  Cập nhật `selfhost/golden/manifest.txt` `runtime_sha256`/`runtime_size` theo `rt.obj`
  mới (tiền lệ H10.6/H10.8) để cổng golden không còn cảnh báo "runtime differs";
  **O1 bao gồm cả re-freeze này**.
- **L11**: `std/` đi cùng đợt, không để sau. `std/` có **61** khối `unsafe` trong tổng 1 734;
  nó nhỏ nhưng **dạy học**, nên `std/` phải hết `__vyn_alloc`/`__vyn_free` tay **trong O1**,
  không phải mục riêng cho 0.8.
- **Arena không lộ quyền sở hữu ra ngoài (luật ABI, §2.3).** Arena sở hữu và tự free
  **toàn bộ**; **không** trả con trỏ, không `arena_release()` công khai, không header cho
  người dùng. `__vyn_alloc`/`__vyn_free` **vẫn giữ trong runtime** cho FFI — chỉ **ngừng
  dùng nội bộ**. Đây là ngả rẽ duy nhất giữa Olympia và **Iris**: nếu arena trả ownership ra
  biên FFI thì nó đã thành một **quyết định ABI**, đúng thứ `spec/deferred.md` §2.3 hoãn tới
  7.x. Không lộ ownership → ABI Vyn↔C++ không bị đụng dù một byte.

**Nghiệm thu (L8, L10).** Không nghiệm thu bằng tổng `unsafe`. Phải có:

1. **R-false-accept không tăng** trên corpus âm (arena sai vòng đời là kiểu bug dễ sinh nhất
   ở chiến dịch này — double-free và use-after-free sẽ lộ ra đây, không lộ qua `unsafe`).
2. 0 rò rỉ: chạy corpus lớn hai lượt, so RSS đỉnh; chênh > 5% là trượt.
3. 57 mục `ORACLE_BUGS.md` **không mục nào chuyển từ xanh sang đỏ**.
4. Line coverage **không giảm**.
5. **ABI không đổi**: `git diff` không thêm một chữ ký `extern "C"` nào và không thêm một
   symbol `__vyn_*` mới; arena không xuất hiện trong bất kỳ header công khai nào. Đây là
   cách kiểm bằng máy cho luật *arena không lộ ownership*.

**Không làm.** Không đụng `this.u.` (union). Không đổi `T*` công khai. Không xoá
`__vyn_alloc`/`__vyn_free` khỏi runtime (FFI vẫn cần) — thứ bị xoá là **cách dùng chúng
nội bộ**, không phải bản thân chúng.

**Xong khi.** Bốn mục nghiệm thu ở trên xanh + `check_golden.ps1` + `check_repro.ps1` xanh.
Tổng `unsafe` **được ghi lại** nhưng **không phải điều kiện** (L10).

---

### O2 — Athena: `has_mutable` thành counter — ✅ **XONG (2026-12-19)**

**Mục.** Sửa defect đã biết từ trước I1 nhưng bị hoãn sang `I9`/0.7.4 (PLAN.md:68) vì
phải migrate `unverified` — mà `unverified` đang là **0 hit**, tức không có gì để migrate.
Đây là việc **thuần kỹ thuật**, không đổi API người dùng, và rẻ nhất khi chưa có ai dùng.

**Chỗ sửa** (`selfhost/mir/mir_builder.vyn`):

| Dòng | Hiện tại | Sau |
|---|---|---|
| 48 | `long has_mutable;` | `long mutable_depth;` |
| 1235 | `has_mutable = 0` (tạo state) | `mutable_depth = 0` |
| 1301, 1332, 1338, 1395 | đọc/ghi boolean | `+= 1` / `-= 1` |
| 1504 | `has_mutable = 0` (release) | `-= 1`, kèm assert `>= 0` |

`has_mutable` là bộ đếm của **`T&`** (`&mut T`); nó nằm cạnh `shared_count` — bộ đếm của
**`const T&`** (`&T`) — trong cùng `struct BorrowState`. §2.1 giải thích vì sao đây là
sửa-lỗi chứ không phải thêm-khái-niệm: `shared_count` đã đếm nhiều từ đầu, chỉ
`has_mutable` là boolean.

**Việc kèm theo (không tách được).**

- `release_borrows_in_scope` (**hiện tìm outermost→outermost, ngược `check_borrow`**):
  đổi sang innermost→outermost cho cùng quy ước, **hoặc** pin sự bất đối xứng bằng một
  fixture nếu nó là chủ ý. Hiện comment tại chỗ gọi nó là *measured asymmetry* — phải
  biến comment thành fixture hoặc sửa code, không để lơ.
- Fixture accounting: fixture mới kiểm `mutable_depth` không âm, không dư sau mỗi block,
  chạy qua `--audit-unsafe`.
- **Đối xứng với `const T&`**: nhiều `T&` lồng nhau ở hai scope khác nhau phải cho
  `mutable_depth == 2`; một `T&` ở scope trong kết thúc → `1`, không phải `0` (đây chính là
  lỗi hiện tại với boolean). Cùng lúc đó nhiều `const T&` vẫn phải cho `shared_count >= 2`
  — fixture cặp cho cả hai chiều.

**Không làm.** **Không** đổi hành vi `unsafe`/`unverified`. **Không** đổi chính sách
early-return của `unverified` (đó là quyết định của O3, sau khi có counter).

**Xong khi.** Borrow mutable lồng nhau đúng; fixture accounting xanh; golden re-bless
chỉ ở record có `--audit-unsafe` (`expected:O2`); `check_repro.ps1` xanh.

---

### O3 — Themis: tách `unsafe` khỏi `unverified` — ✅ **XONG (2026-12-20)**

**Mục.** Hôm nay `unsafe` = A + B1 + B2 + C1 (tắt 4 diagnostic borrow + ghi state)
([spec/ownership.md](spec/ownership.md) §7.1). Sau O3: `unsafe` = **A + C2** (quyền thao
tác thô + bỏ bounds check); `unverified` = **B1 + B2** (bỏ kiểm nhưng **không** cấp A).

**Việc.**

- Parse `unverified { }` (keyword mới — đây là **cú pháp duy nhất** Olympia được phép
  thêm; nằm ngoài L1 vì là điều kiện của chiến dịch, không phải tính năng mới).
- Guard hiện có: `check_borrow` `:1273`, `check_assign_borrow` `:1369`, `check_return`
  `:1643`, `check_ref_binding` `:1755`, `register_borrower` `:1431`; `check_store` `:1805`.
  Mỗi guard phải phân biệt **thoát theo A** hay **thoát theo B1/B2**.
- Fixture âm (phải **reject**) và dương (phải **accept**) cho từng guard — nhưng đây là
  fixture **do chiến dịch này viết**, nên **không đủ** để nghiệm thu (L8). Nghiệm thu dùng
  corpus âm độc lập của O0.
- Docs: [docs/Ownership/Unsafe_vs_Unverified.md](docs/Ownership/Unsafe_vs_Unverified.md)
  đổi trạng thái từ *accepted design, not shipped* sang *shipped ở Olympia/O3*.
- **Sau khi có O2**, quyết định lại: `unverified` có bật early-return không (giờ an toàn
  hơn vì counter đúng), và ghi lý do chọn/bỏ vào `O_NOTES.md`.

**Không làm.** Không đổi C2 (bỏ bounds check còn nguyên, là nợ có tên ở §7.5).
Không làm `unverified fn` (chờ FFI thật).

**Nghiệm thu (L8).**

1. **Corpus âm độc lập (O0) — toàn bộ nhóm borrow/lifetime phải bị reject.** Đây là lần
   đầu máy kiểm tra chạy thật, nên nếu corpus âm vẫn `accept` thì việc **không** chạy
   `check_borrow` trong `unsafe` trước đây đã che lỗi, không phải chỉ che cảnh báo.
2. **Toàn bộ fixture dương cũ vẫn accept** — corpus 1116 fixture; bất kỳ file nào chuyển
   từ accept sang reject là **R-ref tăng**, phải ghi vào `O_NOTES.md` kèm lý do.
3. `unsafe` = A + C2 đo được: `--audit-unsafe` không còn ghi B1/B2 cho khối `unsafe`.
4. Toàn bộ `selfhost/` + `std/` migrate sạch `unverified` (cổng PLAN.md §1.1 *ownership*).
5. Line coverage **không giảm** — dù khối `unsafe` đổi tên thành `unverified`, logic được
   kiểm không được ít đi.

**Xong khi.** Năm mục trên xanh. Tổng `unsafe` được ghi lại, không phải điều kiện.

**Kết quả (2026-12-20).** Cả năm mục nghiệm thu xanh: corpus âm độc lập `n7` (mutably
borrowed) và `n10` (moved-out) bị từ chối → **R-false-accept 6/12 = 50.0 %** (giảm từ
7/12); R-ref **44/45** không đổi; 1 169 fixture cũ vẫn accept, 12 fixture mới được bless
(tổng 1 181), golden 10/10 mode xanh (`expected:O3`); `--audit-unsafe` không còn B1/B2 cho `unsafe`
(B1 phát 32/110 site, tất cả trong `unverified`; B2=0); coverage **56.03 %** (không giảm
từ 55.95 %); `selfhost/` + `std/` biên dịch sạch (riêng `std/start.vyn` lỗi parser có
trước). Quyết định sau O2: **không** early-return — suppress riêng `diag()` ở nhánh reject
của B1 qua `in_unverified()`; `unsafe` còn A + C2 + C1 (move guard vẫn tắt trong
`unsafe`, giữ nguyên theo quyết định O3). Không thêm `AFn`/slot effect (`unverified fn`
làm lỗi sạch trỏ 0.7.2/I7). Tổng `unsafe` **1 723** (44 có lý do) — định hướng ~800 sai
vì O3 không xoá khối A; chi tiết + commit ở §5 và `selfhost/O_NOTES.md` §O3.

---

### O4 — Hermes: `expected` có must-use

**Mục.** Ask 4 của Loki, đo lại trên HEAD: `std/expected.vyn` là struct 3 field
(`bool hasValue; T value; E error;`), **không** `must_use`, **không** API, và một
`expected` bị bỏ rơi **compile bình thường** (đã kiểm bằng probe).

**Việc.**

- `discard e;` (hoặc `must_discard e;` — chốt ở chiến dịch), **không** dùng attribute.
- Lint phía HIR: biểu thức kiểu `expected<T,E>` **phải** được dùng hoặc `discard`.
- `discard` phải **nằm dưới provenance** (ident→ident whitelist của §7.6), không phải
  một lint bên cạnh — nếu không, provenance sẽ ngụ ý *không ai bỏ qua lỗi*, là sai.
- Bổ sung API tối thiểu cho `expected`: `has()`, `value_or()`, `map()` — **bắt buộc**,
  vì must-use trên struct trần chỉ bắt người ta viết `if (r.hasValue)` tay.

**Không làm.** Không làm provenance side-table đầy đủ (§7.6 → 0.8). Không đụng `promise`.

**Xong khi.** Fixture drop `expected` ngầm bị **reject**; fixture `discard` xanh;
`discard` xuất hiện trong provenance output.

**Kết quả (2026-12-20).** Cả ba mục xong: fixture `hir/type/o4_expected_drop_rejected.vyn`
bị reject (`unused expected value; use 'discard' to ignore it`, exit 1);
`codegen/o4_expected_discard.vyn` và `codegen/o4_expected_api.vyn` xanh (link + run);
`o4_provenance.ps1` PASS với `discard b;` in `b <- a <- r` và `discard make(3);` in
`<expr>`, cờ bật/tắt không đổi output HIR hay chẩn đoán drop. `discard` là keyword
(AST kind 19, HIR kind 16, MIR `st_discard` → eval), không attribute. Provenance là
side-table arena (`prov_kind_/line/col/fn/name`, `al_dst_/src/fn`, cap `ntoks + 64`),
thu thập luôn, `--audit-provenance` chỉ điều khiển hiển thị
(`provenance: <file>:<line>:<col> | discard | <fn> | <name>[ <- <src> ...]`); không
thêm field vào `HExpr`/`HStmt`/`AExpr`/`AStmt`/`BorrowState`/`ActiveRef`. API:
`has()`, `value_or(T d)` (method) và `map<T,E,F>(r, f)` (template tự do, gọi đối số
template tường minh); `.vym` không mang được free template function nên
`pipeline.splice_template_fns` splice body từ source sau `end_module_source`.
R-ref **44/45**; R-false-accept **6/12 = 50.0 %** (không đổi); `unsafe` **1 740**
(std 68 / selfhost 1 672); coverage **56.16 %** (std 46.10 %, selfhost 56.54 %);
golden 1 185 fixture / 10 mode xanh (`expected:O4`, 14 019 check / 0 failures);
`check_repro.ps1` REPRO PASS (91 artifact, stage 1 `7F68604C…`); `--audit-unsafe` corpus=479
(files=1201, B1=32, B2=0), selfhost=5622 (A=5494, B1=110, B2=0), std=206; `o2_accounting.ps1`
PASS; `o0_audit.ps1 -Check` OK; ABI không đổi (`rt.obj` `DAFD7D23…`). Giới hạn: provenance
chỉ có `discard` + whitelist ident→ident (chưa có callee summary/field/cast/con trỏ)
và chưa có `--warn-unverified-escape` (0.7.3/I8); `map` phải truyền template args
tường minh; không đụng `promise`. Chi tiết + số đo ở `selfhost/O_NOTES.md` §O4.

---

### O5 - Hephaestus: `T&` reborrow, thay `T*` + `unsafe`

**Mục.** 277 chữ ký hàm dùng `T*`, 415 deref `->`, và toàn bộ accessor của compiler là
`T*` + `unsafe`. `T&` đúng nghĩa (reborrow + NLL-lite, tức Ask 2 của Loki) là thứ cho
phép xoá chúng mà **không** thêm khái niệm mới cho người dùng.

**Ràng buộc cú pháp (L1).** Vyn giữ **cú pháp C++**, không theo Rust. Hai dạng tham chiếu
của C++ **đã đủ** để diễn đạt hai chế độ mượn của Rust — xem bảng §2.1:

| Vyn (cú pháp C++) | Rust tương đương | Nghĩa |
|---|---|---|
| **`T&`** | **`&mut T`** | borrow **exclusive** — một tại một thời điểm, được ghi qua nó |
| **`const T&`** | **`&T`** | borrow **shared** — nhiều cái cùng lúc, chỉ đọc |

Nghĩa là Olympia **không cần thêm cú pháp nào**: không `&mut`, không `&T`, không đảo vị trí
`&`. Việc phải làm chỉ là **cho `T&` và `const T&` hoạt động đúng ngữ nghĩa** đã ghi ở
[spec/ownership.md](spec/ownership.md) §3.1–§3.3 (parser đã nhận `const T&` — danh sách
§8 dòng 444 đánh dấu `[x]`). Đây là lý do O5 là chiến dịch **rẻ**, không phải cuộc port
sang cú pháp mới.

Khi đọc Ask 2 của Loki phải dịch ký hiệu: `&T` → **`const T&`**, `&mut T` → **`T&`**. Còn
`&T` trong tài liệu Rust **không** phải cú pháp của Vyn.

**Việc.**

- `T&` (= `&mut T`) giữ exclusive borrow, reborrow ngầm qua method, kết thúc bởi NLL-lite.
- `const T&` (= `&T`) giữ shared borrow — nhiều cái cùng lúc, đúng §3.1 của spec. Trường
  `shared_count` phục vụ đúng việc này và **đã đúng** từ trước O2.
- Chuyển accessor `T* get_x()` → `T& x()` / `const T& x()`, `void set_x(T*)` → `void x(T&)`
  — **chỉ** ở chỗ không phải FFI. Đây là **đổi kiểu**, không đổi cách gọi: `a.x() = 1;`
  vẫn như cũ; `const` thêm vào ở accessor chỉ đọc.
- Giữ `T*` cho: `import c` (**2 file**: `codegen.vyn`, `std/rt.vyn`), runtime, DI. `import cpp`
  hiện **0 file** — chưa có object C++ nào trong build.
- **L11**: accessor của `vector`, `slice`, `hash_map`, `unique_ptr` chuyển **cùng đợt** với
  `selfhost/`. Đây là nơi viết mẫu `const T&` (toàn repo chỉ **~4** chỗ) — `std/` phải có
  ít nhất một `const T&` cho mỗi lần `T&` để người dùng thấy cả hai dạng.

**Không làm.** Không xoá `T*` khỏi ngôn ngữ (FFI cần). Không tagged union (308 khối — 0.8).

**Nghiệm thu.**

1. R-ref ≤ 2% và **R-false-accept không tăng** trên corpus âm (reborrow sai là cách sinh
   borrow-alias bug nhanh nhất — corpus âm nhóm *borrow văng scope* phải bắt được).
2. **Line coverage tăng** — đây là chiến dịch duy nhất kỳ vọng chỉ số này tăng, vì phần
   lớn logic accessor đang nằm trong `unsafe` chuyển sang được kiểm.
3. `check_golden.ps1` + `check_repro.ps1` xanh.
4. **L11**: tỉ lệ `T*` trên `T&` trong `std/` **không cao hơn** `selfhost/`; `std/` không còn
   accessor nào trả `T*` cho code không-FFI.

**Xong khi.** Bốn mục trên xanh. Tổng `unsafe` được ghi lại, không phải điều kiện.

**Kết quả (2026-12-20).** Bốn mục nghiệm thu xanh: R-ref **45/45** (0 refused);
teardown-crash `selfhost/codegen/cgdrive.vyn` có từ trước O5 (O5-D1) đã chẩn đoán và sửa
sau O5: `MFunction` thực tế 168 byte nhưng `MirBuilder.setup` cấp `mu.fns` với stride 160,
ghi quá đệm sang chunk arena kế tiếp và xoá header `pm_lt_`/`pm_ltn_` (commit `22d2645`,
`b735375`), và `std/start.vyn` `export extern "C"` (O5-D2) đã parse được + emitter giữ ký hiệu
C và không sinh wrapper cho `main` extern (commit `aa375ac`, `2a772e6`, fixture `3e6911b`,
golden `847922a`, gate `d745784`) — `o5_borrow.ps1` báo **0 teardown-crash**, `cgdrive.vyn -c`
exit 0 (`.obj` 15 374 B SHA256 `8CAF67A6…`), `std/start.vyn -c` exit 0 (`.obj` 569 B,
`.vym` 55 B). O5-D3 nối tiếp: method overload theo trailing `const` (`T& get()` và
`const T& get() const`), `this` mang cờ const, `return this.get();` lan lifetime receiver qua
lifetime check, emitter mangle `ABV` cho `this` const; `std/` chuyển hẳn sang overload cùng
tên (`get`, `operator*`, `operator[]`) và bỏ `cget`/`cref`/`at` (fixture mới
`o5d3_const_overload.vyn`; 248/249 gọi qua receiver const; re-bless 7 fixture). R-false-accept
**6/12 = 50.0 %** (không đổi, rejected-wrong 0); line coverage **56.33 %** (từ 56.16 %; std
46.82 %, selfhost 56.70 %, `unverified_lines=1017`); golden **1 190 fixture / 14 074 check /
0 lỗi** (10/10 mode), bootstrap stage1==stage2 `C17C742B…`, `check_repro.ps1` REPRO PASS
(91 artifact, stage1 `C17C742B…`); L11 `std/` 107/15 = 7.133 ≤ `selfhost/` 2106/19 = 110.842,
`std/` chỉ còn 4 hàm trả `T*` ở biên FFI (`release`, `cstr`, `arena_alloc`,
`arena_alloc_array`), mọi `T&` có `const T&` tương ứng. `--audit-unsafe`: corpus=447
(`files=1206 failed=433`, A=426, B1=31, B2=0, C2=4), selfhost=5734 (A=5620, B1=96, B2=0,
C2=30, `files=31 failed=0 crashed=0`), std=206 (`files=14 failed=0 crashed=0`);
`o5_borrow.ps1` PASS (fixtures=4, borrow accounting files=40 borrow_lines=134 scope_lines=42);
`o4_provenance.ps1` PASS; `o0_audit.ps1 -Check` OK; ABI không đổi (`rt.obj` `DAFD7D23…`).
Giới hạn: `selfhost/` accessor chưa chuyển; `T*` giữ cho FFI. Tổng `unsafe` **1 801** (std 76
/ selfhost 1 725; định hướng ≤ 400 không đạt vì `selfhost/` không chuyển trong đợt này).
O5-D3 đã đóng, không còn mục O5 mở trong `selfhost/ORACLE_BUGS.md` §1.8.

---

### O5.5 — Hecate: golden keyed + chuẩn hoá đường dẫn + harness Linux (bắc cầu) — ✅ **xong (tiền đề O6b đã đóng ở M4)**

**Trạng thái: golden keyed + chuẩn hoá đường dẫn + harness Bash Linux đã xong; seed Linux (O6b-M2), `selfhost/golden/linux/` và port Bash `update_golden.sh`/`freeze_golden.sh` (O6b-M4) đã đóng nốt, `build.sh --golden` chạy end-to-end PASS.** Không đổi một dòng codegen nào.

Ba điều kiện tiên quyết của O6b (§2.5), đã làm:

1. ✅ **Golden keyed theo nền tảng** — cây golden chuyển vào `selfhost/golden/<platform>/` (`win64` là baseline hiện tại, `manifest.txt` có `platform=win64`); `check_golden.ps1`, `update_golden.ps1`, `freeze_golden.ps1` chọn cây theo host và từ chối manifest sai nền tảng (`d015bf6`, `ad9d246`).
2. ✅ **Chuẩn hoá đường dẫn** — token `<OUT>`, `<RT>`, `<CLANG>`, `<OBJ>`, `<TMPOBJ>`, `<EXE>`; dấu `\` trước tên file sinh ra đổi thành `/` bằng regex hẹp (không đụng escape LLVM IR); bỏ `-Wl,/Brepro`; CRLF → LF, một newline cuối. `O5.5` được chấp nhận là lý do re-bless; re-bless chọn lọc 775 fixture (`expected:O5.5`) chỉ đổi token/đường dẫn, giữ nguyên key/exit/hash object; golden **1 195 fixture / 14 143 check / 0 lỗi** (`6adb958`, `ca8a56c`).
3. ✅ **Harness Linux bằng Bash** — `selfhost/build.sh` (port `build.ps1`, Linux only: `.o`/`rt.o`, không `.exe`/`/Brepro`, dò LLVM qua `--llvm-root`/`$LLVM_ROOT`/symlink `clang++`/`llvm-config*`/`/usr/lib/llvm-*`, stage0 → stage1 → stage2 F2, `--self-link`, `--golden`) và `selfhost/check_golden.sh` (port `check_golden.ps1`, cùng ngữ nghĩa record/hash/diff, trần 5 worker, helper `python3` stdlib giải mã record nhị phân). Cả hai từ chối seed Windows `vyn-stage0.exe` và báo rõ khi thiếu `selfhost/bootstrap/linux/vyn-stage0`. Kiểm tổng hợp: **51 check / 0 lỗi**; `.gitattributes` ghim `*.sh` LF và seed Linux binary; `bootstrap/README.md` ghi cách chạy (`7edf75d`, `a30e535`, `df493ad`, `d6c6c8c`).

**Đã đóng ở O6b:** seed Linux check-in (`4baf6a5`), codegen đích Linux/Itanium (M1–M3), `selfhost/golden/linux/` và port Bash `update_golden.sh`/`freeze_golden.sh` (M4; `b498b99`, `24426c0`, `5647729`); `build.sh --golden` PASS end-to-end.

### O6a — Demeter: ABI **MSVC / LLP64** trên Windows (Olympia mở rộng) — ✅ **xong**

**Trạng thái: M1 xong; LLP64 + layout MSVC + vtable/RTTI/comdat/thunk MSVC + mangle specialization trong chữ ký hàm + `#pragma pack` + `noexcept` đã xong (ABI gate PASS 87/87); hình dạng nghiệm thu C++ interop đã chốt theo scope C ABI + layout + vtable (gate PASS 13/13), mangle member/function C++ trực tiếp và layout `std::vector` hoãn lại; còn 8 kiểu `std/`.** Ba điều kiện mở (§2.4) đã thoả hết:

1. ✅ `long` = **4 byte (LLP64)** — `spec/types.md` §2.2 ghi `4 byte (LLP64 / Win64) · 8 byte
   (LP64 / Linux x64)`, ánh xạ `int32`/`int64` (`6594028`).
2. ✅ ABI mục tiêu = **MSVC**, ghi vào `spec/deferred.md` §2.3 cùng quyết định O6b = Itanium/LP64
   (một ABI mỗi binary; `12d4339`).
3. ✅ O0–O5 xong và audit độc lập (§6.5) xanh.

**M1 — fixture ABI trước, sửa code sau.** `selfhost/abi/o6a_abi_layout.vyn` in 45 dòng
`sizeof`/`alignof`/offset field/offset `vptr`; reference `selfhost/abi/o6a_abi_ref.cpp` biên dịch
bằng `clang++ -target x86_64-pc-windows-msvc -std=c++17` (placement new vào buffer zero để dò
`vptr`); golden `selfhost/abi/expected.txt` đóng băng output reference (`3e7f573`); cổng
`selfhost/o6a_abi.ps1` (`ba65e32`) chạy cả reference lẫn fixture Vyn, fail nếu reference drift so
golden (`-Freeze` chỉ khi cố ý đổi reference). Baseline với stage1 O5:
**FAILED lines=45 mismatches=18** — đúng các lệch dự kiến: `long` 8/8, `max_align_t` 16/16,
S1 size 32 & offset 0/8/16/24, Inner size 16/align 8 & `y` 8, Outer size 32/align 8 & offset
0/8/8/16/24, C size 24 & field 8/12/16 & `vptr` count 1 (chỉ offset 0); S2/S3/P khớp.
Chạy: `pwsh -NoProfile -File selfhost/o6a_abi.ps1 -Driver <runDir>\stage1\vyn_selfhost.exe
-Runtime <runDir>\rt.obj -VymDir <runDir>\std-vym -Clang <clang++>`.

**Đã làm (layout ABI, 2026-12-21).** `long`→`int32`/`int64` (`187010a`), re-bless
`249` (`c530a95`); LLP64 `long`=4/4, `max_align_t`=8/8; layout struct MSVC với base lồng
nhau (mỗi base chiếm trọn `sizeof`), primary base đa hình đầu tiên ở offset 0 dùng chung
`vptr`, các base đa hình khác rồi base không đa hình theo thứ tự khai báo, rồi field riêng
(`8a54cf5`/`a02073c`); sửa `Emitter.setup` copy `bnames`/`bn_n`/`bn_cap`; fixture hành vi
257/258/260/268 cập nhật theo layout mới (`e0ab85f`; `sizeof(Q)` 24, `max_align_t` 8/`S` 16,
`D<int32>` 24, `Q`/`r` 24); 34 fixture re-bless chọn lọc `expected:O6a` (`e7d67b2`); ABI gate
**PASS lines=45 mismatches=0**; golden **1 190 fixture / 14 074 check / 0 lỗi**; bootstrap
stage1==stage2 `B97ABBDA…`; `check_repro.ps1` REPRO PASS (91 artifact); `o0_audit.ps1 -Check`
OK: `unsafe` **1 823** (std 76 / selfhost 1 747), reasoned **128/1 823**, coverage **56.57 %**,
R-false-accept **6/12 = 50.0 %**; ghi chú `O_NOTES.md` §O6a (`954505f`).

**Đã làm (vtable/RTTI, 2026-12-22).** Emitter sinh tên lớp MSVC đầy đủ cho vtable/RTTI
(`A@@`, `N::A` -> `A@N@@`, `D<int>` -> `?$D@H@@`; mangle hàm vẫn giữ MSVC cũ); mỗi
nhóm vtable có backing `{ [K x ptr] }` trong `comdat($"vt")` và alias GEP +1 cho
`??_7<cm>6B@`/`??_7<cm>6B<rootcm>@`, COL `??_R4...` (Complete/Object locator), RTTI
`??_R0?AU<cm>@8`/`??_R3`/`??_R2`/`??_R1<off>?0A@EA@<cm>8` trong `comdat(any)` với RVA
qua `@__ImageBase`, external `@"??_7type_info@@6B@"`; đa kế thừa có nhóm vtable riêng
cho từng base; `lower_virtual_call` tìm slot, tải vptr/fpa/fnp, gọi gián tiếp và
phát thunk `__vyn_thunk_<id>` (`internal`, dedupe `(fi, adjust)`) khi lệch offset;
outer `unsafe` của builder/emitter được thu hẹp (`vt_find_expr_slot` trả `int64`).
Fixture vtable/RTTI (15 fixture codegen 235..273 + 3 đa hình `07`/`15`/`13`) re-bless
chọn lọc `expected:O6a` (`01a4b56`); `236_inherit_pure_virtual` giờ link + chạy (2 record),
`239` thêm `C::fb`; ABI gate **PASS 45/45**; golden **1 190 fixture / 14 076 check / 0 lỗi**;
bootstrap stage1==stage2 `F884DC80…` (27 324 416 B); `check_repro.ps1` REPRO PASS
(91 artifact); `o0_audit.ps1 -Check` OK: `unsafe` **1 920** (std 76 / selfhost 1 844),
reasoned **128/1 920**, coverage **56.64 %** (`logical=43831`, `unsafe_lines=19004`,
`unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**; ghi chú `8481411`.

**Đã làm (mangle spec trong chữ ký, 2026-12-22).** `emit_mangle_type` gọi helper mới
`vt_emit_spec_value` cho kiểu struct: quét tên kiểu NUL-terminated tìm `<`, specialization
truyền theo giá trị phát `U<cm>` đầy đủ qua `vt_emit_class_range` (`Box<int32>` ->
`U?$Box@H@@`, lồng `Wrap<Box<int32>>` -> `U?$Wrap@U?$Box@H@@@@`); struct thường giữ
fallback `H`, con trỏ/ref vẫn `PAV`/`AAV`/`ABV`, tên scope trong tên hàm vẫn escape
(`Box_int32_t_`), giá trị trả vẫn dạng rút gọn không `?A`. Fixture mới
`275_spec_sig_mangle.vyn` (tham số theo giá trị phân biệt overload, trả theo giá trị, lồng,
`sizeof`; link/chạy exit 0); re-bless chọn lọc 10 fixture `expected:O6a` (chỉ
`dump/llvm.txt` + `compile/objects.tsv`): 214, 212, 249, `o4_expected_api`,
`o4_expected_discard`, `05_param_type_order`, `05_param_type`, `05_pass_specialization`,
`05_return_type`, `h10_T9_param_template_id`; golden **1 191 fixture / 14 090 check / 0 lỗi**;
bootstrap stage1==stage2 `54165D45…` (27 324 416 B); `check_repro.ps1` REPRO PASS (91 artifact);
ABI gate **PASS 45/45**; `o0_audit.ps1 -Check` OK: `unsafe` **1 921** (std 76 / selfhost 1 845),
reasoned **128/1 921**, coverage **56.64 %** (`logical=43852`, `unsafe_lines=19016`,
`unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**.

**Đã làm (`#pragma pack`, 2026-12-22).** Preprocessor nhận `pack()`, `pack(n)`,
`pack(push[, id][, n])`, `pack(pop[, id])` (giá trị hợp lệ 1/2/4/8/16; giá trị
sai bị bỏ qua; nhóm điều kiện không hoạt động không đổi pack; pop rỗng/sai id
giữ nguyên pack; directive hoạt động phát token `pragma_pack_<n>` giữ source
range `#pragma` gốc để `-o .i` giữ nguyên văn bản). Parser xử lý marker ở top
level, thân struct, statement (kind 14 no-op), enum body; directive trong class
body đổi pack cho khai báo sau nhưng không đổi class đó (`decl_pack` chốt ở đầu
`parse_struct`); pack lưu/khôi phục qua module source. `pack` lan qua `AStruct`
(120 B), `ModStruct` (88 B), `HStruct` (72 B), `MStruct` (88 B); `.vym` ghi
marker `#p<n>` cuối chỉ khi khác mặc định, reader thiếu marker mặc định 0,
specialization template copy `tpl.pack`. HIR chặn alignment bằng `cap_align(a,
pack)`; emitter dùng `pack_cap`, `struct_explicit`, `struct_align`/
`struct_size`/offset base đã chặn pack, phát `type <{ ... }>` với pad `[N x i8]`
và GEP ánh xạ logical qua `phys_elem_index`. Round-trip `.vym` kiểm tay: pack=2
ghi `#p2`, struct mặc định không marker, import biên dịch/link/chạy exit 0,
`sizeof`/`alignof` đúng. Fixture `276_pragma_pack.vyn` thêm `#pragma vyn
cnumber` (để `char` biên dịch) và kỳ vọng `PAfterPop` 12/4 vì chuỗi `push/pop`
bắt đầu khi pack=4 nên `pop` cuối khôi phục 4 (clang xác nhận), link/chạy exit
0. ABI gate mở rộng **87 dòng** phủ pack 1/2/4, reset, push/pop có/không id,
pop rỗng, giá trị sai, `WrapPk1` lồng, `PkV` vptr packed, `PkB` base packed.
Kết quả: ABI gate **PASS lines=87 mismatches=0** (`fc0f430` ABI gate; `3824d91`
preprocessor; `a5f0986` parser; `1e78ece` ast; `4242ab4` module_io; `f086691`
pipeline; `17dc321` hir; `7922d28` hir_builder; `85499a2` mir; `d73acd4`
mir_builder; `7c80636` emitter; `05e094f` fixture + golden); golden **1 192
fixture / 14 104 check / 0 lỗi**; bootstrap stage1==stage2 `145767A0…`
(27 342 848 B); `check_repro.ps1` REPRO PASS (91 artifact); `o0_audit.ps1
-Check` OK: `unsafe` **1 943** (std 76 / selfhost 1 867), reasoned **128/1 943**,
coverage **56.74 %** (`logical=44353`, `unsafe_lines=19187`,
`unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**.

**Đã làm (`noexcept`, 2026-12-22).** Parser nhận `noexcept` sau `)` ở hàm tự do
C-style/khai báo/template, sau kiểu trả về/lifetime trước attribute ở dạng
`fn` trailing, trộn với `const`/`override` ở method/operator/member template, và
ở ctor/dtor trước init-list/body/`=`/`;`; `noexcept(true)` và biểu thức trong
ngoặc khác `false` bật cờ, `noexcept(false)` tắt cờ. Cờ nằm ở
`AFunction.is_noexcept` (272 B), `HFunction.is_noexcept` (184 B),
`MFunction.is_noexcept` (176 B) và lan qua pipeline/HIR/MIR (`selfedgeprobe`
cập nhật kích thước cấp phát); dump chỉ in marker khi bật: AST thêm ` noexcept`
sau `)`, HIR/MIR thêm ` [noexcept]` sau `function <name>` (và `[extern "C"]`
nếu có). Module interface `ModFunc` 120 B / `ModMethod` 136 B: writer ghi `#n`
cuối name token sau `#c` nếu const (`NBox::get#c#n`), reader strip `#n` trước
`#c`/access; record không có marker giữ nguyên byte. Mangling/emitter không
đổi vì clang MSVC không thêm hậu tố `noexcept` cho hàm trực tiếp và Vyn chưa
có function-pointer type; symbol cũ giữ nguyên. Fixture mới
`277_noexcept.vyn` (C-style, trailing, `noexcept(true/false)`, template tự do
được instantiate, ctor/init-list/dtor/const method, member template khai báo,
virtual/override; link/chạy exit 0) và `19_export_noexcept.vyn` (chốt `#n`/
`#c#n` trong hash `.vym`); golden chỉ thêm 23 record + 2 dòng TSV
(`expected:O6a`), không re-bless. Kết quả: golden **1 194 fixture / 14 129
check / 0 lỗi**; ABI gate **PASS lines=87 mismatches=0**; bootstrap
stage1==stage2 `9D140D32…` (27 351 552 B); `check_repro.ps1` REPRO PASS (91
artifact); `o0_audit.ps1 -Check` OK: `unsafe` **1 944** (std 76 / selfhost
1 868), reasoned **128/1 944**, coverage **56.75 %** (`logical=44447`,
`unsafe_lines=19224`, `unverified_lines=1017`), R-false-accept **6/12 = 50.0 %**.
Member-template call (`c.take<int32>(1)`) được hỗ trợ ở mục dưới; exception
table ngoài phạm vi.

**Đã làm (chốt hình dạng nghiệm thu C++ interop, 2026-12-22).** Đo trực tiếp
bằng `clang++ -target x86_64-pc-windows-msvc -std=c++17` và `llvm-nm`:

- Symbol C++ thật: `?free_add@@YAHHH@Z` (có calling-convention `A`),
  `?get@Counter@@QEBAHXZ` / `?set@Counter@@QEAAXH@Z`, `??0Counter@@QEAA@XZ` /
  `??1Counter@@QEAA@XZ`, `?call_members@@YAHPEAUCounter@@@Z`.
- Symbol Vyn hiện tại (mangling đóng băng): free `?free_add@<mod>@@YHHH@Z`
  (thiếu `A`), member `?get@Counter@@YHABV@Z` / `?set@Counter@@YXAAVH@Z`,
  ctor/dtor `?0Counter@@AEXAAV@Z` / `?1Counter@@AEXAAV@Z`, specialization
  `?push@vector_int32_t_@@YXAAVH@Z`; tham số `this` là tham số đầu thay vì
  thành viên `QEAA...`.
- Vtable khớp dạng MSVC của clang: backing `{ [K x ptr] }` `[COL, fn...]`,
  alias `??_7...@@6B@` GEP +1, `??_R4...`/`??_R0`/`??_R3`/`??_R2`/`??_R1`;
  chỉ tên symbol method trong slot khác tên C++ thật.
- Layout `std/vector` Vyn là `{ T* data_; uint64 len_; uint64 cap_;
  Arena { uint64 head_; } }` = **32 B**; `std::vector` là ba con trỏ = **24 B**
  (chưa được Iris chốt ánh xạ).

Hình dạng nghiệm thu chốt lại (không hạ ngang bar cũ nhưng nói rõ scope):
`.cpp` biên dịch cho MSVC gọi **trực tiếp export `extern "C"` của Vyn không
wrapper/shim C**, mirror C++ khai layout `vector<int32>` 32 B và đọc field
Vyn ghi, và gọi hàm ảo qua **vtable MSVC do Vyn phát** (base + override).
Cổng mới `selfhost/o6a_interop.ps1` + `selfhost/abi/o6a_interop_vyn.vyn` +
`o6a_interop_cpp.cpp` + `o6a_interop_expected.txt` (link thêm `alloc.obj`/
`arena.obj`/`vector.obj` + `rt.obj`, chạy exe, so 13 dòng stdout):
**PASS lines=13 mismatches=0 target=x86_64-pc-windows-msvc
scope=c-abi+layout+vtable**. **Hoãn lại**: binding trực tiếp tên member/free
C++ (`std::vector` source-level không shim) vì mangling đã đóng băng và
layout `std/` chờ Iris chốt; làm được sẽ cần quyết định đổi mangling và
re-bless golden có chủ ý từng fixture. Không thay đổi compiler/golden/audit
trong đợt này.

**Đã làm (member-template call, 2026-12-22).** `build_call` nhánh method xử lý
cả gọi member template tường minh (`obj.method<T>(args)`) lẫn suy luận
(`obj.method(args)`) khi không có method thường khớp; `find_member_template_owner`
tìm trong struct của receiver rồi các base (khai báo ở derived che template của
base), ưu tiên khớp đúng template-arg/arity, ghi struct khai báo và const qua
`method_const_at`. `instantiate_fn_template` (dùng chung với template tự do) chèn
`this` ẩn (`Owner&`, const nếu template const) đầu danh sách tham số, giữ offset
pack sau `this`, ép non-extern và copy `is_private`/`is_protected`; gọi tường minh
dùng thẳng template arg, gọi suy luận chạy `deduce_template_args` bỏ qua receiver.
Cả hai resolve specialization qua `resolve_overload`, nên luật const-receiver
hiện có từ chối template non-const trên object `const` (`no matching overload for
argument types`); chẩn đoán tên không phải template, quá số template-arg, instantiate
lỗi và deduce lỗi giữ nguyên. Mangling specialization giữ bản đóng băng, ví dụ
`Counter::take<int32_t>` phát `?take_int32_t_@Counter@@YHAAVH@Z` (non-const
`this`); const `this`, `noexcept` và kế thừa (`der.take(1)` resolve
`Base::take<int32_t>`) hoạt động như method thường. Fixture `277_noexcept.vyn`
giờ gọi `c.take<int32>(1)`; fixture mới
`selfhost/corpus/codegen/278_member_template_call.vyn` phủ gọi tường minh + suy
luận, specialization `int32`/`int64`, receiver const/const-ref, `noexcept`, kế
thừa và nhiều symbol. Golden (`expected:O6a`) thêm 13 record + đổi 8 record trên
2 fixture (kèm 2 dòng TSV), thêm `278` vào `corpus.txt`, không re-bless; full
golden **1 195 fixture / 14 143 check / 0 lỗi**. Commit `3ee4eb4` (HIR),
`a7f8450` (parser comment), `e3db6e8` (fixture 277), `597729d` (fixture 278),
`32415fd` (golden). Kết quả: ABI gate **PASS 87/87**, interop gate **PASS
13/13**; bootstrap stage1==stage2 `C0D280ED…` (27 374 592 B);
`check_repro.ps1` REPRO PASS (91 artifact); `o0_audit.ps1 -Check` OK: `unsafe`
**1 951** (std 76 / selfhost 1 875), reasoned **128/1 951**, coverage **56.79 %**
(`logical=44630`, `unsafe_lines=19286`, `unverified_lines=1017`), R-false-accept
**6/12 = 50.0 %**. Exception table vẫn ngoài phạm vi.

**Việc còn lại.**

- Hoãn (không còn là điều kiện nghiệm thu O6a): binding trực tiếp member/free
  C++ theo mangling C++ thật (`?push@...@@QEAA...`, `?free@@YAHHH@Z`) và
  layout `std::vector` 24 B — chờ Iris chốt `std/` và một lần re-bless golden
  có chủ ý; hình dạng đã chốt của O6a là C ABI + layout + vtable ở trên.
- Layout **8 kiểu `std/`** (`vector`, `string`, `hash_map`, `hash_set`, `slice`,
  `unique_ptr`, `optional`, `expected`, `rt.__vyn_file`) khớp C++ **nếu** Iris chốt được
  ánh xạ — nếu không thì giữ layout riêng và **đổi tên**.
- Gap ABI nhỏ: mangle destructor scalar-deleting (`??_E...WBA...`), `volatile`/const
  top-level con trỏ trong `AType`, adjust downcast base->derived ở `vt_adjust_ptr`,
  `?AU`/`?AV` và tên ctor của specialization.

**Không làm.** Không đổi cú pháp (vẫn L1 — ABI là **ngữ nghĩa máy**, không phải cú pháp). Không
thêm `dynamic_cast`/`typeid` (đó là 7.x, cần RTTI đầy đủ). Không đổi `std/` layout nếu Iris
chưa chốt. Không đụng Itanium — đó là O6b.

**Nghiệm thu (nếu mở).**

1. Một file `.cpp` thuần **do MSVC biên dịch** gọi trực tiếp export `extern "C"` của Vyn
   **không wrapper/shim C**, mirror khai layout `vector<int32>` của Vyn (32 B) và đọc field Vyn
   ghi, gọi được hàm ảo qua **vtable MSVC do Vyn phát** (base + override), chạy đúng trên Win64 —
   cổng `selfhost/o6a_interop.ps1` (`PASS lines=13`). Binding trực tiếp tên member/free C++ theo
   mangling C++ thật và `std::vector` 24 B **hoãn lại** (frozen mangling + chờ Iris chốt `std/`).
2. Golden ABI fixture xanh trên **Win64**, so với layout của `cl`/`clang -target *-msvc`.
3. **Không fixture nào cũ đỏ** — nếu có, mỗi cái phải được ghi lý do, không re-bless hàng loạt.
4. `check_repro.ps1` xanh (self-link vẫn đúng sau khi đổi vtable layout).

**Ước lượng.** Chạm mọi object trên Win64. `manifest.txt` có **844 dòng** golden; mọi record
đụng struct/class đều phải re-bless có lý do.

---

### O6b — Persephone: ABI **Itanium / LP64** trên Linux (Olympia mở rộng) — ✅ **M1–M4 xong · nghiệm thu xong**

**Trạng thái: đã mở sau O5.5 Hecate.** Lớp nền tảng (§2.5) đã có golden keyed theo nền tảng,
chuẩn hoá đường dẫn và harness Bash Linux; phần còn lại chia bốn mốc:

- **O6b-M1 (xong, 2026-12-22) — đích + layout LP64 + IR:** cờ selfhost-only `--platform <win64|linux-x64>`
  (mặc định `win64`, giữ nguyên `--target <itanium|msvc>` cũ), triple
  `x86_64-unknown-linux-gnu`, data layout từ LLVM TargetMachine; `long` = **8**, `max_align_t`
  = **16**, layout nguyên thuỷ/aggregate/`#pragma pack` theo LP64; phát IR Linux trên Windows
  **không link**. Cổng `selfhost/o6b_m1.ps1` so fixture layout Vyn với
  `clang++ -target x86_64-unknown-linux-gnu`. **Không** đụng `golden/win64`.
- **O6b-M2 (xong, 2026-12-23) — runtime + driver Linux:** port `std/rt.vyn` khỏi UCRT
  (`write`, `gcvt` chuẩn hoá `.0`/exponent khớp Win64, `memmove`/`strchr`/`getchar`,
  `<unistd.h>`), đường dẫn/đuôi/link flag Linux (`/`, `.o`, `rt.o`, không `.exe`,
  `access`/`getcwd`/`open`/`dup`/`dup2`/`close`/`mkstemps`/`popen`/`pclose`/`strcmp`, probe
  `command -v clang++`, `-no-pie`, `-L<libdir>`/`-Wl,-rpath`/`--libs x86`/`--system-libs`,
  `-lm`), entry point Linux `@__vyn_argc_slot`/`@__vyn_argv_slot` + bỏ `declare`
  `__p___argc`/`__p___argv` theo **đích** (để stage 1 Windows biên dịch chéo module Linux),
  `__vyn_linux__` chỉ định nghĩa cho `linux-x64`; seed Linux
  `selfhost/bootstrap/linux/vyn-stage0` dựng chéo 23 object `.o` từ stage 1 Windows rồi link
  trong WSL bằng `clang++ -no-pie` + LLVM 21; `selfhost/build.sh` thêm `-no-pie`.
- **O6b-M3 (xong, 2026-12-23) — Itanium ABI:** nhánh song song theo `platform_ == 1`:
  mangle Itanium (nested/template/substitution/const K + RTTI name), layout base/vptr Itanium
  (base đa hình đầu tại 0, base khác theo thứ tự khai báo, vptr riêng, EBO, tail-padding reuse
  qua `dsize`, packed padding), `_ZTV`/`_ZTS`/`_ZTI` Itanium (2 slot RTTI đầu, class/si/vmi
  typeinfo, comdat), virtual dtor D2/D0 + thunk `_ZThn`; sửa kích thước field pool phẳng của
  MIR; cổng `selfhost/o6b_m3.ps1` so với clang Linux (62 layout constants / 29 structs /
  61 globals / 3 thunks / 17 mangle symbols) + interop C++ Linux gọi layout `std::vector`
  tương đương + virtual dispatch + secondary-base thunk (20 dòng). `long double` không cần cho
  fixture M3 (ABI `std/` dùng kiểu cố định).
- **O6b-M4 (xong, 2026-12-23) — golden Linux:** port Bash
  `selfhost/freeze_golden.sh`/`selfhost/update_golden.sh` (cùng định dạng record, chuẩn hoá,
  manifest; `update_golden.sh` ghi `provenance=`/`updated=` như bản PowerShell, còn
  `freeze_golden.sh` chỉ ghi header manifest nên `golden/linux/manifest.txt` hiện chưa có
  `provenance=`/`updated=`; worker pool tối đa 5 + helper Python nhúng; `freeze_golden.sh` mặc định
  `selfhost/golden/linux/`, nhận `--oracle` stage Linux, `--runtime`/`--vym-dir`/`--linker`/
  `--parallel`; `update_golden.sh` append-only corpus, fixture mới đủ mode, nondet link 2 lượt,
  `--dry-run`/`--modes`/`--max-report`, regex reason giữ nguyên nên `O6.4` nhận còn `O6b.4` bị
  từ chối), dựng `selfhost/golden/linux/` từ corpus hiện tại **1 211 fixture** (16 mới hơn
  Win64), `interp_fixtures=24`, `link_fixtures=322`, `nondet=0`, không exception,
  `platform=linux`, oracle SHA `232CA4EF…`, runtime SHA `89D366E4…` (13 744 B), 20 file /
  5 357 087 B.

**Phạm vi ABI đã chốt cho M1.** Chỉ layout LP64 cho kiểu nguyên thuỷ, struct/aggregate không
kế thừa/không đa hình và `#pragma pack`; `max_align_t` của Vyn là **16/16** (`i128`, theo
`vyn07.md:113`, không phải `max_align_t` của glibc), nên reference C++ dùng `__int128`. Kế thừa,
đa hình, vtable/RTTI và mangle để **M3**. Mỗi nền tảng vẫn là một chiến dịch riêng, mỗi binary
một ABI, không trộn hai ABI.

**Nghiệm thu M1.**

1. Fixture layout LP64 của Vyn khớp `clang++ -target x86_64-unknown-linux-gnu` (sizeof/alignof
   của `long`, `max_align_t`, `S1`, `Inner`, `Outer`, struct pack) và IR Linux có đúng triple +
   data layout + `long` → `i64` + `max_align_t` → `i128`.
2. `golden/win64` **1 195 fixture / 14 143 check / 0 lỗi**, O6a ABI gate **87/87** và interop
   gate **13/13** không đổi; mặc định không có `--platform` giữ nguyên byte output Win64.
3. `o0_audit.ps1 -Check` xanh, coverage không dưới **56.79 %**.

Kết quả M1 (rev 30): `o6b_m1.ps1` **PASS** (constants=40, structs=11, triple
`x86_64-unknown-linux-gnu`, ELF `-c` ok, mặc định Win64 ok); `golden/win64`
**1 195 fixture / 14 143 check / 0 lỗi** (không đổi record), O6a ABI **87/87**,
interop **13/13**; mặc định dump/help giữ nguyên; `o0_audit.ps1 -Check` OK:
`unsafe` **1 951** (std 76 / selfhost 1 875), reasoned **128/1 951**, coverage
**56.81 %** (`logical=44723`, `unsafe_lines=19316`, `unverified_lines=1017`).

Kết quả M2 (rev 31): Windows bootstrap stage1/stage2/self-link trùng SHA
`D95DF5A5B96B96F50493FD95DBA32B27CA71C1534D8D77B786AAA54BC7D40683` (27 378 688 B);
Linux `selfhost/build.sh --self-link` trong WSL **BOOTSTRAP PASS** (stage1==stage2==self-link
`7B404C64462AF46A42F978C930B019E3B67E2ACCB5F177048ACF265F062E1972`, 1 394 320 B, seed
`selfhost/bootstrap/linux/vyn-stage0`); smoke Linux in hello, float (`2.0`, `1.5`, `1.0e+020`),
`io::read_line` (newline/EOF); `o6b_m1.ps1` **PASS** (constants=40, structs=11, triple
`x86_64-unknown-linux-gnu`, elf=ok, win64_default=ok); `golden/win64` **1 195 fixture /
14 143 check / 0 lỗi**, O6a ABI **87/87**, interop **13/13**; Windows `rt.obj` SHA
`DAFD7D2371211736B24EACE1CAAE0DBE632CC63F2F979FDDF8306F93EE807F45` (11 743 B) khớp
manifest; `o0_audit.ps1 -Check` OK: `unsafe` **1 951** (std 76 / selfhost 1 875), reasoned
**128/1 951**, coverage **56.79 %** (`logical=45036`, `unsafe_lines=19459`,
`unverified_lines=1063`), corpus âm không đổi; `check_repro.ps1` **REPRO PASS** (91 artifact).
Commit: `0ac4870` (runtime), `dc69503` (preprocessor), `46c4c5b` (cli), `556729d` (imports),
`3f4f447` (pipeline), `ba523e5` (emitter), `d3e6d62` (codegen), `4014e71` (driver),
`3f2bb48` (build.sh), `adde242` (Linux seed).

Kết quả M3 (rev 32): `o6b_m3.ps1` **PASS** (`layout_constants=62 structs=29 globals=61
thunks=3 mangle=17 interop_lines=20 triple=x86_64-unknown-linux-gnu`), so với clang Linux
(`-cc1 -fdump-record-layouts` + IR), `_ZTV`/`_ZTI`/`_ZTS` 61/61, thunk `_ZThn` + thân D1/D0,
mangle 17 symbol (khác biệt member-template đã ghi trong fixture/cổng), interop chạy trong WSL
20/20 dòng (layout vector + virtual dispatch + thunk secondary base); `golden/win64` **1 195
fixture / 14 143 check / 0 lỗi** (không re-bless), O6a ABI **87/87**, interop **13/13**,
`o6b_m1.ps1` **PASS**, Windows `rt.obj` SHA
`DAFD7D2371211736B24EACE1CAAE0DBE632CC63F2F979FDDF8306F93EE807F45` (11 743 B) không đổi;
Windows `check_repro.ps1` **REPRO PASS** (91 artifact, stage1/stage2/self-link
`DA31012C212397FF8981CFD8CEC70573C65CE9233A2F229DD1160349E7092623`, 27 451 392 B); Linux
`selfhost/build.sh --self-link` trong WSL **BOOTSTRAP PASS** từ seed
`selfhost/bootstrap/linux/vyn-stage0` mới (`232CA4EFE98DE08D9077B4361F2C935109D11FBD5AF5ACDC8B95EB17852A647B`,
1 463 024 B); `o0_audit.ps1 -Check` OK: `unsafe` **2 035** (std 76 / selfhost 1 959), reasoned
**128/2 035**, coverage **57.56 %** (`logical=47824`, `unsafe_lines=20295`,
`unverified_lines=1063`), std 45.16 %, selfhost 58.00 %, corpus âm không đổi. Commit:
`5931ee2` (HIR), `c7faa2a` (MIR), `389a3b0` (emitter), `b774abb`/`32dda8e` (layout fixture +
reference), `6b1e05d`/`3b9a162` (mangle fixture + reference), `7fb7442`/`8fc0951`/`f098b86`
(interop), `7bfa9d8` (gate), `4baf6a5` (seed), `e5b6598` (audit).

**Phần ABI (M3, đã xong 2026-12-23).**

- Fixture ABI đầy đủ so với `clang -cc1 -fdump-record-layouts` **trên Linux**, `long` = **8 byte (LP64)**.
- Vtable đúng Itanium: cặp RTTI 2 slot đầu (offset-to-top / typeinfo), `_ZTV` đúng chuẩn.
- Mangle hàm: **đổi từ MSVC sang Itanium** (`emitter.vyn:2274`) — đây là điểm khác O6a nhiều
  nhất, và là lý do hai chiến dịch không gộp được.
- Thunk `this`, `noexcept`, template specialization: cùng danh sách như O6a nhưng theo Itanium.
- `std/` layout: **có thể khác O6a** ở chỗ `long`, padding, và `max_align_t`. Đây là **hệ quả
  đúng**, không phải lỗi — C++ cũng vậy. Nhưng nó bắt `std/` phải viết bằng kiểu **có kích thước
  cố định** (`int32`/`int64`, không dùng `long`) ở mọi chỗ giao tiếp ABI.

**Không làm.** Không dùng `long` trong chữ ký ABI công khai (đó là kiểu **phụ thuộc nền tảng**;
đây là cách duy nhất để `std/` không phải có hai bản). Không đổi cú pháp.

**Nghiệm thu cuối O6b (M2–M4).**

1. File `.cpp` **do clang/GCC biên dịch trên Linux** gọi được kiểu tương đương `std::vector`
   của Vyn **không wrapper**. Một hàm ảo gọi được qua vtable.
2. Golden ABI fixture xanh trên **Linux**, so với `clang` layout.
3. `check_golden.ps1` (hoặc bản port) xanh trên golden **keyed `platform=linux`**, và
   **golden của O6a không bị đụng** — đây là nghiệm thu quan trọng nhất, nó chứng minh hai
   nền tảng không re-bless lẫn nhau.
4. `check_repro.ps1` xanh.

**Kết quả nghiệm thu cuối O6b (rev 33).**

1. Interop C++ Linux (`o6b_m3.ps1`) **PASS**: 20/20 dòng — layout `std::vector` tương đương,
   virtual dispatch qua vtable Itanium, thunk secondary base; layout ABI so clang Linux
   (`62 layout_constants / 29 structs / 61 globals / 3 thunks / 17 mangle symbols`).
2. Golden ABI/ABI fixture trên Linux xanh qua `o6b_m3.ps1`/`o6b_m1.ps1`; `selfhost/golden/linux/`
   keyed `platform=linux` **PASS 1 211 fixture / 14 327 check / 0 lỗi** bằng `check_golden.sh`
   (và qua `selfhost/build.sh --golden` trong WSL: **BOOTSTRAP PASS**, stage1==stage2
   `3B4B6427…`).
3. `selfhost/golden/win64` **không bị đụng**: **PASS 1 195 fixture / 14 143 check / 0 lỗi**;
   O6a ABI **87/87**, interop **13/13**; `o6b_m1.ps1` **PASS 40/11**; `o6b_m3.ps1` **PASS**;
   Windows `rt.obj` SHA `DAFD7D2371211736B24EACE1CAAE0DBE632CC63F2F979FDDF8306F93EE807F45`
   (11 743 B); `o0_audit.ps1 -Check` **OK** (coverage **57.56 %**, `logical=47824`,
   `unsafe_lines=20295`, `unverified_lines=1063`, std 45.16 %, selfhost 58.00 %, corpus âm
   12/6/6/0).
4. `check_repro.ps1` **REPRO PASS** — 91 artifact (46 object, 42 `.vym`, 3 executable),
   stage1/stage2/self-link `DB75A9CA…` (27 451 392 B), RT `rt.obj` identical.
5. Commit M4: `5647729` (`freeze_golden.sh`), `24426c0` (`update_golden.sh`), `b498b99`
   (`selfhost/golden/linux/`), notes + README + plan rev 33.

**Không đóng trong O6b (không chặn nghiệm thu).** `long double` không cần cho fixture M3 (ABI
`std/` dùng kiểu cố định); khác biệt member-template candidate của clang đã ghi trong fixture/cổng
M3; M1 layout chỉ phủ kiểu nguyên thuỷ + aggregate không kế thừa/không đa hình, phần kế thừa/đa
hình đã chuyển sang M3.

---

## 5. Nhật ký tiến độ

Năm cột số, không phải một. Cột `unsafe` để **định hướng**; ba cột giữa là **nghiệm thu**.

| Chiến dịch | Commit | `unsafe` (khối / có lý do) | R-ref | R-false-accept | Line coverage | Ngày | Ghi chú |
|---|---|---|---|---|---|---|---|
| **Iris** (tiền O0) | — (repo riêng `vynlang/Iris`) | — | — | — | — | 2026-12-17 | ✅ **xong** — bản cục bộ `D:\project\vyn-iris`, commit `32d87da`/`ec93c1f`, `docs/HANDOFF-FREEZE.md`; bàn giao cho `ivyc` (§2.3) |
| — (baseline) | `6e912dc` | **1 737 / 0** | chưa đo | chưa đo | chưa đo | 2026-12-02 | Số nháp khi mở Olympia — **sai**, xem dòng dưới |
| **O0** | `f343e6b` | **1 734 / 0** | định nghĩa xong, chưa có số | **7/12 = 58.3 %** (12 fixture, `o0_negative.ps1 -Driver bin/vyn.exe`: 7 `accepted`, 4 `rejected`, 1 `rejected-wrong`) | **55.24 %** | 2026-12-12 | ✅ **xong** — `o0_audit.ps1 -Check` xanh; `O_NOTES.md` §O0; `corpus/negative/`; `ORACLE_BUGS.md` §10 |
| **O1** | `c32c374` (code `6d0ef9f`, docs `7dfe694`) | **1 735 / 35** (std 68, selfhost 1 667) | **44/45** (1 từ chối: `std/start.vyn` `export extern "C"` — lỗi parser có trước O1) | **7/12 = 58.3 %** (không tăng) | **55.94 %** (std 45.52 %, selfhost 56.33 %) | 2026-12-19 | ✅ **xong** — `O_NOTES.md` §O1; RSS 2 lượt lệch **0.45 %/0.34 %**; 10/10 mode golden (1 167 fixture ×): lex/tokens/ast/hir/mir/llvm 1 167, c 3 501, o 2 334, run 48, link 930 check — 0 lỗi; `check_repro.ps1` REPRO PASS (91 artifact); ABI không đổi; B-C3/B-C19/B-R2 đóng (§10); `manifest.txt` re-freeze `runtime_sha256`/`runtime_size` theo `rt.obj` mới (`DAFD7D23…`, 11 743 B) |
| **O2** | `3d389cd` (code) · `6516557` (fixtures) · `3bdd8a0` (golden `expected:O2`) · `2cc5af6` (`o2_accounting.ps1`) · `69cdf70` (`o0_audit.ps1`) | **1 743 / 44** (std 68, selfhost 1 675) | 44/45 (không đổi — không thêm file `selfhost/`/`std/`) | **7/12 = 58.3 %** (không tăng) | **55.95 %** (std 45.52 %, selfhost 56.34 %) | 2026-12-19 | ✅ **xong** — `O_NOTES.md` §O2; `o2_accounting.ps1` PASS (files=25, borrow_lines=68, scope_lines=22); 10/10 mode golden (1 169 fixture: lex/tokens/ast/hir/mir/llvm 1 169, c 3 507, o 2 338, run 48, link 930 check) 0 lỗi; `check_repro.ps1` REPRO PASS (91 artifact); `audit_unsafe.ps1` sites=469 không đổi; ABI không đổi (`rt.obj` `DAFD7D23…` không đổi, không re-freeze); `manifest.txt` `fixtures=1169`, provenance `expected:O2` cho 2 fixture |
| **O3** | code `794cda6`..`bf5339e` · fixtures `3b5e444`..`986f516` · golden `d258df9` · negative `78d2aeb` · audit rebaseline `355d9e2` · docs `791b745`..`a5458fa` + note/plan · seed `3464cdf`/`a24ea51`/`99e3643` | **1 723 / 44** (std 68, selfhost 1 655) | **44/45** (không đổi — không thêm file `selfhost/`/`std/`; `std/start.vyn` lỗi parser có trước) | **6/12 = 50.0 %** (giảm từ 7/12; `n7`/`n10` reject) | **56.03 %** (std 45.52 %, selfhost 56.43 %, `unverified_lines=1017`) | 2026-12-20 | ✅ **xong** — `O_NOTES.md` §O3; `unverified { }` (AST 18, HIR 15, MIR `st_unverified`); `unsafe` = A + C2; 5 guard B1/B2 gỡ, `check_store` và C1 giữ; `o2_accounting.ps1` PASS (files=36, borrow_lines=107, scope_lines=35); golden 13 969 check / 0 lỗi (1 181 fixture; 12 fixture `expected:O3`); `check_repro.ps1` REPRO PASS; `audit_unsafe.ps1` corpus 479 (B1=32, B2=0), selfhost 5570 (B1=110, B2=0), std 206 (B1=0) — B1 chỉ trong `unverified`; seed mới `B643661C…` 27 239 424 B; ABI không đổi (`rt.obj` `DAFD7D23…`) |
| **O4** | code `12de1cf`..`057e539` · `std/expected.vyn` `77fd45c` · `build.ps1` `09ebb94` · fixtures `59ee27b`..`0f39394` · golden `ba855a7` · `o4_provenance.ps1` `8a926e5` · docs `6801d12`..`c14fa66` · seed `d6e76ab` · notes `e1ced56` · plan `b08593b` | **1 740 / 44** (std 68, selfhost 1 672) | **44/45** (không đổi) | **6/12 = 50.0 %** (không đổi) | **56.16 %** (std 46.10 %, selfhost 56.54 %, `unverified_lines=1017`) | 2026-12-20 | ✅ **xong** — `O_NOTES.md` §O4; `discard` + must-use `expected`; provenance side-table + `--audit-provenance`; API `has`/`value_or`/`map`; 4 fixture `expected:O4`; golden 1 185 fixture; `o4_provenance.ps1` PASS; `o0_audit.ps1 -Check` OK; `audit_unsafe.ps1` corpus 479 (B1=32, B2=0), selfhost 5622 (B1=110, B2=0), std 206; seed mới `DBF69163…` 27 254 784 B; ABI không đổi (`rt.obj` `DAFD7D23…`) |
| **O5** | code `5841a1a`..`3ea3ab8` (MIR `5841a1a` + std `d771e4b`..`3ea3ab8`) · fix O5-D1 `22d2645`/`b735375` · fix O5-D2 `aa375ac`..`d745784` · fixtures `f7ccc8e`..`3e6911b` · golden `d114e14`/`847922a` · gate `2611745`/`d745784` · audit `188f489` · docs `bfc81b6`..`51e69b5` · notes `205bb9c` · plan `8f97b4e` · O5-D3 `5a34373`..`52de995` (parser/index/module_io/pipeline/hir/mir/emitter, std overload cùng tên, fixture `o5d3_const_overload`, re-bless golden, gate, audit, docs, notes) | **1 801 / 44** (std 76, selfhost 1 725) | **45/45** (0 refused, 0 teardown-crash; O5-D1 + O5-D2 + O5-D3 fixed) | **6/12 = 50.0 %** (không đổi) | **56.33 %** (std 46.82 %, selfhost 56.70 %, `unverified_lines=1017`) | 2026-12-20 | ✅ **xong** - `O_NOTES.md` §O5; NLL-lite/reborrow; `std/` accessor `T&`/`const T&`; O5-D3 overload method theo trailing `const` + bỏ `cget`/`cref`/`at`; 5 fixture `expected:O5` + 248/249; golden 1 190 fixture / 14 074 check / 0 lỗi; bootstrap stage1==stage2 `C17C742B…`; `check_repro.ps1` REPRO PASS (91 artifact, stage1 `C17C742B…`); `o5_borrow.ps1` PASS (fixtures=4, borrow accounting files=40/134/42); `o0_audit.ps1 -Check` OK; `audit_unsafe.ps1` corpus 447 (files=1206 failed=433, B1=31, B2=0), selfhost 5734 (files=31 failed=0 crashed=0, B1=96, B2=0), std 206 (files=14 failed=0 crashed=0); ABI không đổi (`rt.obj` `DAFD7D23…`); seed giữ `DBF69163…` (bootstrap PASS từ seed cũ); O5-D1 stride `MFunction` 168; O5-D2 `export extern "C"` parser + emitter; O5-D3 side-table `mconst_`, `ModMethod` 128 B, `HFunction` 176/`HExpr` 160, mangle `ABV` |
| **O5.5** (Hecate) | golden keyed `d015bf6`/`ad9d246` · chuẩn hoá + re-bless `6adb958`/`ca8a56c` · harness Bash `7edf75d`/`a30e535`/`df493ad`/`d6c6c8c` | **1 951 / 128** (không đổi) | **45/45** (không đổi) | **6/12 = 50.0 %** (không đổi) | **56.79 %** (không đổi) | 2026-12-22 | 🚧 **đang làm** — golden `selfhost/golden/win64/` + `platform=win64`, chọn theo host; chuẩn hoá `<OUT>/<RT>/<CLANG>/<OBJ>/<TMPOBJ>/<EXE>` + separator + bỏ `/Brepro`; 775 fixture `expected:O5.5`; golden 1 195 fixture / 14 143 check / 0 lỗi; `build.sh` + `check_golden.sh` (Bash, kiểm tổng hợp 51/51); còn seed Linux, `golden/linux/`, port `update/freeze_golden.ps1` |
| **O6a** (Demeter) | M1 `6594028` (types) · `12d4339` (deferred) · `3e7f573` (fixture + reference + golden) · `ba65e32` (harness `o6a_abi.ps1`) · `187010a`/`c530a95` (`long` migration + re-bless 249) · layout `8a54cf5`/`a02073c` · fixtures `e0ab85f` · golden `e7d67b2` · notes `954505f` · vtable `f0b4b78` · golden `01a4b56` · audit `fa2dd7a` · notes `8481411` · plan rev 23 · spec-sig `emitter.vyn` + fixture 275 + golden 10 fixture + notes + plan rev 24 · pack `fc0f430`..`05e094f` + fixture 276 + golden + notes + plan rev 25 · noexcept parser/AST/module/HIR/MIR/pipeline + fixture 277/19 + golden + notes + plan rev 26 · C++ interop acceptance shape + gate `o6a_interop.ps1` + fixtures `selfhost/abi/o6a_interop_*` + notes + plan rev 27 · member-template calls `3ee4eb4`/`a7f8450` + fixtures `e3db6e8`/`597729d` + golden `32415fd` + notes + plan rev 28 | **1 951 / 128** (std 76, selfhost 1 875) | — (ABI gate **PASS 87/87**; interop gate **PASS 13/13**) | **6/12 = 50.0 %** (không đổi) | **56.79 %** (std 46.82 %, selfhost 57.15 %, `unverified_lines=1017`) | 2026-12-22 | 🚧 **đang làm** — M1, LLP64 + layout MSVC, vtable/RTTI/comdat/thunk MSVC, mangle spec trong chữ ký, `#pragma pack`, `noexcept`, chốt hình dạng C++ interop (C ABI + layout + vtable), member-template call xong; direct C++ member mangling / `std::vector` layout hoãn; golden **1 195 fixture / 14 143 check / 0 lỗi**; bootstrap stage1==stage2 `C0D280ED…` 27 374 592 B; `check_repro.ps1` REPRO PASS (91 artifact); `o0_audit.ps1 -Check` OK; còn 8 kiểu `std/` |
| **O6b** (Persephone) | M1 code `22458ae`/`5f00fdb`/`633359b`/`fa819b8`/`fd0cdb6`/`e572844`/`f5eada9` · fixture `f17e989`/`1fc6957` · gate `444b1be` · notes + README + plan rev 30 · M2 code `0ac4870`/`dc69503`/`46c4c5b`/`556729d`/`3f4f447`/`ba523e5`/`d3e6d62`/`4014e71`/`3f2bb48` · seed `adde242` · notes + README + plan rev 31 · M3 code `5931ee2`/`c7faa2a`/`389a3b0` · fixtures `b774abb`/`32dda8e`/`6b1e05d`/`3b9a162`/`7fb7442`/`8fc0951`/`f098b86` · gate `7bfa9d8` · seed `4baf6a5` · audit `e5b6598` · notes + README + plan rev 32 · M4 `5647729` (freeze Bash)/`24426c0` (update Bash)/`b498b99` (golden Linux) · notes + README + plan rev 33 | **2 035 / 128** (std 76, selfhost 1 959) | — (M1 layout **PASS 40/11**; M3 **PASS 62/29/61/3/17**; interop **20**; O6a ABI **87/87**, interop **13/13**) | **6/12 = 50.0 %** (không đổi) | **57.56 %** (std 45.16 %, selfhost 58.00 %, `logical=47824`, `unsafe_lines=20295`, `unverified_lines=1063`) | 2026-12-23 | ✅ **M1–M4 xong · nghiệm thu xong** — `--platform <win64|linux-x64>` (mặc định win64, giữ `--target`), LP64 `long`=8/`max_align_t`=16 (`i64`/`i128`), header data layout + triple Linux, `-c` ELF; port runtime libc (`write`/`gcvt` chuẩn hoá/`read_line`), driver/link flag Linux (`/`, `.o`, `-no-pie`, `-lm`, LLVM libs); M3 Itanium: mangle, layout base/vptr/EBO/tail-padding, `_ZTV`/`_ZTI`/`_ZTS`, D2/D0 + thunk `_ZThn`, field-pool MIR, cổng `o6b_m3.ps1` + interop C++ Linux 20/20; M4 `freeze_golden.sh`/`update_golden.sh` Bash + `selfhost/golden/linux/` 1 211 fixture / 14 327 check / 0 lỗi (`platform=linux`, oracle `232CA4EF…`, runtime `89D366E4…`, 13 744 B), `build.sh --golden` WSL BOOTSTRAP PASS và golden parity PASS; seed Linux `232CA4EF…` (1 463 024 B); Win64 golden 1 195 fixture / 14 143 check / 0 lỗi không đổi, ABI 87/87, interop 13/13, `rt.obj` `DAFD7D23…`, audit OK 57.56 %, `check_repro.ps1` REPRO PASS (91 artifact, `DB75A9CA…`, 27 451 392 B) |

---

## 6. Audit độc lập — cổng nghiệm thu cuối (L8)

Đây là phần **xoá nỗi lo "ít `unsafe` ≠ ít lỗi"**. Olympia chỉ được coi là xong khi một
**audit độc lập** — do người **không viết chiến dịch nào** trong O0–O5 chạy — xác nhận.

### 6.1. Phạm vi audit

| Việc | Cách chạy | Kết quả ghi vào |
|---|---|---|
| Rà 57 mục `ORACLE_BUGS.md` loại A | `ORACLE_BUGS.md` §1/§9/§10 | cột trạng thái §6.2 |
| Chạy **corpus âm độc lập** (O0) | `o0_negative.ps1 -Driver <stage1>` (hoặc `o0_audit.ps1 -Check`) | R-false-accept |
| Đo **line coverage** | `o0_audit.ps1 -Split -Coverage` | % đã kiểm |
| Kiểm **không chơi số** (L4′) | `o0_audit.ps1 -Explain` / `-Check` | khối không có lý do |
| Chạy full corpus 1 190 fixture × 10 mode | `check_golden.ps1 -Driver <stage1> -Runtime <rt.obj> -VymDir <std-vym> -TempRoot <dir>` | xanh/đỏ |
| Đo lại `selfhost/` tự biên dịch chính nó (F2) | `build.ps1 -SelfLink` + `check_repro.ps1` | stage1 == stage2, REPRO PASS |

### 6.2. `ORACLE_BUGS.md` — mục `accepted` phải hết hạn (L9)

**Hiện trạng H10** ([selfhost/ORACLE_BUGS.md](selfhost/ORACLE_BUGS.md) §9, chốt H10.18):
**57** mục loại A — **55 `fixed`**, **2 `accepted`** (M2, P5); ngoài ra **5** mục loại B
`accepted`, **15** gap loại D. Tức lúc đóng H10 có **7 mục đang `accepted` không có hạn**, trong đó
**2 mục loại A là hành vi *sai* còn sống trong compiler**.

**Cập nhật 2026-12-20 (sau O5-D3):** cả 5 hàng của bảng §10 đã đóng — **P5** đóng ở O0
(bug-compat cố ý, có fixture), **B-C3/B-C19/B-R2** đóng ở O1, **M2** chốt ở O5-D3 (hết hạn O3;
oracle `serializeType` không còn nên mục biến mất, không phải sửa; `17_export_long_long.vyn`
golden xanh 11/11 check). Vì vậy **0 mục `accepted`, 0 `open`, 0 quá hạn** trong §10; loại A
được ghi đủ 57/57 (55 fixed + P5 bug-compat cố ý + M2 không phải lỗi).

Cách đọc cột **Port** hiện tại: `H10.x` / `H9.x` = đã xử lý. Đây là **tham chiếu lịch sử**,
không phải **hạn sửa**. Olympia đổi sang cột trạng thái có hạn:

Mỗi mục loại A phải rơi vào **đúng một** ô:

| Ô | Nghĩa | Bắt buộc |
|---|---|---|
| `fixed` | đã sửa, có fixture hồi quy xanh | — |
| `accepted until O<x>` | biết sai, cố ý giữ tới chiến dịch `O<x>` | phải có lý do + ngày |
| `open` | biết sai, chưa biết sửa khi nào | **không được có** khi đóng Olympia |

Áp ngay ở O0: **M2** và **P5** phải nhận một `until` (hoặc chứng minh là *không* sai).
Bốn mục loại B `accepted` đi cùng quy tắc.

**Quy tắc**: quá hạn `until` mà vẫn `accepted` → **cổng CI đỏ**. Đóng Olympia khi
**không còn ô `open`** và **không còn mục quá hạn**. Con số mục `accepted` được ghi lại
nhưng **không cần bằng 0** — có hàng vi phạm cố ý (bug-compat) là chấp nhận được **nếu
có hạn**.

### 6.3. Ba câu audit phải trả lời được

1. **Có lỗi nào lộ ra trong O1–O5 không?** (arena đổi vòng đời, `T&` đổi quan hệ mượn —
   hai chỗ dễ sinh bug nhất). Ghi **số bug phát hiện** — đây là chỉ số **tích cực**:
   phát hiện nhiều = corpus tốt, không phải làm ăn kém.
2. **Có khối `unsafe` nào bị gộp để hạ số không?** Đếm khối **có lý do**; khối không lý do
   không được tính.
3. **Code Vyn giờ có *đúng* hơn không, hay chỉ *ít `unsafe`* hơn?** Trả lời bằng
   R-false-accept + line coverage, **không** bằng tổng khối.

### 6.4. Điều audit **không** làm được (ghi ra để không hứa quá)

- **Không** chứng minh code đúng. Corpus âm chỉ bắt được **lớp lỗi đã biết cách viết**;
  lỗi chưa ai nghĩ ra thì vẫn lọt.
- **Không** thay được oracle đã xoá ([H9.9](OLD_PLAN2.md)). Không có bản C++ để đối chiếu
  hành vi — chỉ có golden-self và fixture.
- **Không** đo được lỗi **chỉ lộ khi chạy** (heap corruption, race). Với race: chưa có thread,
  nên đây là **may mắn tạm thời**, không phải bằng chứng an toàn.

### 6.5. Bản ghi audit độc lập (trạng thái 2026-12-20)

Mục này tách **bằng chứng đo** khỏi **chữ ký**. §6 đòi một người **không viết chiến dịch nào
trong O0–O5** (kể cả các fix O5-D1/D2/D3) chạy lại và xác nhận; agent hoặc người đã viết O0–O5
chạy lại lệnh chỉ tạo bằng chứng, **không** phải chữ ký độc lập — nên hai thứ ghi riêng.

| # | Việc kiểm (§6.1) | Cách chạy | Kết quả trên `2bddbe1` (driver stage 1 `C17C742B…`) | Đạt |
|---|---|---|---|---|
| 1 | Rà 57 mục loại A `ORACLE_BUGS.md` | đọc §1/§9/§10 | 57/57 đóng (55 fixed + P5 bug-compat cố ý + M2 không phải lỗi); **0 `accepted`, 0 `open`, 0 quá hạn** | ✅ |
| 2 | Corpus âm độc lập | `o0_negative.ps1` / `o0_audit.ps1 -Check` | R-false-accept **6/12 = 50.0 %**, rejected-wrong 0 | ✅ |
| 3 | Line coverage | `o0_audit.ps1 -Split -Coverage` | **56.33 %** (std 46.82 %, selfhost 56.70 %, `unverified_lines=1017`) | ✅ |
| 4 | Không chơi số (L4′) | `o0_audit.ps1 -Check` | **1 801** khối (selfhost 1 725 / std 76), 44 khối có lý do (`// O<n>: reason:`) | ✅ |
| 5 | Golden full corpus | `check_golden.ps1` | **1 190 fixture / 14 074 check / 0 lỗi** (10/10 mode) | ✅ |
| 6 | Tự biên dịch F2 | `build.ps1 -SelfLink` / `check_repro.ps1` | stage1==stage2 `C17C742B…` (27 267 584 B); REPRO PASS 91 artifact (stage 1 `C17C742B…`) | ✅ |

**Kết quả audit độc lập (2026-12-20/21).** Hai subagent độc lập (không viết chiến dịch
O0–O5 nào, chỉ đọc repo, chạy trên thư mục tạm riêng) đã tự bootstrap, chạy lại đủ 6 việc
§6.1 và đối chiếu số đo — cả hai **PASS 6/6**:

- **Antigravity** (`ext_cb511024…`): golden chia 4 nhóm mode chạy song song → tổng
  **1 190 fixture / 14 074 check / 0 lỗi** (lex/tokens/ast 3 570, hir/mir/llvm 3 570,
  c/o 5 950, run/link 984); `o0_audit.ps1 -Check` R-false-accept **6/12 = 50.0 %**,
  rejected-wrong 0; `-Split -Coverage` **56.33 %**, `unverified_lines=1017`,
  **1 801** khối (selfhost 1 725 / std 76), **44** khối có lý do; `o0_negative` rejected-right 6;
  bản chạy sạch stage1==stage2 `9C380C3D…` (27 267 584 B); `check_repro.ps1` REPRO PASS
  91 artifact; `o5_borrow.ps1` PASS; `o4_provenance.ps1` PASS; `audit_unsafe.ps1`
  std 206 / selfhost 5 734.
- **Codex** (`ext_d7b4f07c…`): 6 việc §6.1 PASS; golden **1 190 fixture / 14 074 check /
  0 lỗi** (sau 2 lần đầu lỗi *cấu hình tham số của auditor*, không phải repo: lần 1 `-VymDir`
  thiếu 6 interface std, lần 2 `-Runtime` trỏ `stage1\rt.obj` không tồn tại thay vì
  `<runDir>\rt.obj`; lần 3 với `-Runtime` đúng → PASS); `check_repro.ps1` REPRO PASS
  91 artifact.

**Finding của audit (ghi lại, chưa sửa code):**

- **L4′ — khối có lý do:** lúc audit chỉ **44/1 801** khối có comment `// O<n>:` ngay trên
  (O1 35, O2 9, **O3–O5 0**); các khối pool/side-table thêm ở O4/O5 không có dòng lý do.
  Hai khối lớn không thuộc reason class nào (`interpreter.vyn:2832-3131`,
  `module_io.vyn:1062-1340`). Đây là lỗ hổng tài liệu hoá, không phải bằng chứng gộp khối
  để hạ số (44 khối có lý do là số đo được, không tăng từ O3).
  **Đã xử lý ở `eac698c` (O5 follow-up, 2026-12-21):** thêm 84 reason comment
  `// O4:`/`// O5:` trực tiếp trên các khối O4/O5 ở 9 file (`selfhost/{app/pipeline,
  hir/hir_builder, mir/mir_builder, parsing/module_io, parsing/parser}.vyn` +
  `std/{hash_map,slice,unique_ptr,vector}.vyn`); `o0_audit.ps1` báo **128/1 801** khối
  có lý do (44→128), `unsafe` vẫn **1 801**, coverage **56.33 %**, R-false-accept
  **6/12 = 50.0 %**, `o0_audit.ps1 -Check` OK. Hai khối lớn không thuộc reason class
  N1–N5 (`interpreter.vyn:2832-3131`, `module_io.vyn:1062-1340`) vẫn là ghi chú mở.
- **6/12 fixture âm vẫn `accepted` trong `unsafe`** — đúng baseline 50.0 %, không tăng
  qua O1–O5, nhưng vẫn là nợ đã biết của corpus âm.
- **M2 đóng muộn** (hết hạn O3, chốt O5-D3); đã giải trình: oracle `serializeType` không
  còn nên mục biến mất, không phải bug-compat.
- **Doc drift đã sửa ngay trong lúc audit:** §6.1 ghi tên script cũ (`check_negative.ps1`
  → `o0_negative.ps1`; `audit_unsafe.ps1 -Coverage/-Explain` → `o0_audit.ps1`),
  `ORACLE_BUGS.md` §9 còn wording `accepted` cũ mâu thuẫn §10 → đã sửa ở `5d61b3c`,
  `cea81f1`, `4adaad5`.
- **SHA stage1 đổi theo git stamp:** `build.ps1` chèn `git rev-parse --short=12 HEAD`
  vào `buildinfo`; source O5-D3 không đổi (0 dòng diff) nhưng bản build ở HEAD khác nhau
  ra SHA khác nhau (`C17C742B…` @ `4404e42`, `9C380C3D…` @ `5d20782`,
  `BDE20FAF…` @ `5d61b3c`), size luôn 27 267 584 B. Không phải bất định của compiler.

**Trạng thái chữ ký: ✅ đã ký bởi 2 auditor độc lập (AI subagent, không viết O0–O5).**
Điều kiện 1 của §7 đã thoả phần audit kỹ thuật; nếu cần chữ ký người, thêm một dòng vào
bảng dưới.

| Người audit | Ngày | Commit | Câu 1 (bug lộ ra) | Câu 2 (khối có lý do) | Câu 3 (đúng hơn?) | Kết luận |
|---|---|---|---|---|---|---|
| Codex (subagent độc lập, không viết O0–O5) | 2026-12-20 | `5d20782` (golden lần cuối trên HEAD hiện hành) | O5-D1/D2/D3 và lỗi parser `std/start.vyn` (O1) đã đóng trong chiến dịch; chạy lại không lộ bug hành vi mới | **44/1 801** khối có `// O<n>:` (O1 35, O2 9, O3–O5 0); pool/side-table O4/O5 thêm không có lý do → finding | R-false-accept **6/12 = 50.0 %** (rejected-wrong 0), coverage **56.33 %** (từ 55.24 % baseline) → đúng hơn trên trục đo; còn nợ 6/12 + 44/1 801 | **PASS 6/6** (golden 1 190/14 074/0; repro PASS 91) |
| Antigravity (subagent độc lập, không viết O0–O5) | 2026-12-20 | `5d20782` (stage1 `9C380C3D…`) | tương tự — không phát hiện bug hành vi mới; O5-D1/D2/D3 đã đóng | **44/1 801** khối có lý do; 2 khối lớn không reason class (`interpreter.vyn:2832-3131`, `module_io.vyn:1062-1340`) | R-false-accept **6/12 = 50.0 %** (rejected-wrong 0), coverage **56.33 %** (`unverified_lines=1017`) → đúng hơn trên trục đo; 6/12 accepted còn là limitation | **PASS 6/6** (golden 1 190/14 074/0; repro PASS 91; borrow/provenance PASS) |

---

## 7. Đóng Olympia

Olympia đóng khi **hoặc**:

1. **Audit độc lập (§6) xanh**: không còn `open` trong `ORACLE_BUGS.md`, không mục quá hạn,
   R-false-accept không tăng, line coverage không giảm → mở lại dòng tính năng (0.8 chỉ thư
   viện, đúng PLAN.md §0), và **chỉ khi đó** tagged union mới được xét.
2. Một điều kiện dừng ở §3.3 trượt → đóng sớm, ghi lý do vào §5, chuyển 0.8.

**`unsafe` ≤ 400 không nằm trong điều kiện đóng.** Nếu audit xanh mà tổng còn 700 khối đều
có lý do, Olympia vẫn đóng — vì nợ đã được **khai báo**, không còn **giấu**.

**O6a/O6b không phải điều kiện đóng Olympia.** Olympia đóng **trước** khi O6a mở. Nếu Olympia
đóng mà O6a/O6b chưa mở, đó là trạng thái **bình thường** — không phải nợ, không phải thiếu sót.
Chúng chỉ là hai việc đã được **đặt tên và đặt chỗ**, chờ đủ điều kiện ở §2.4/§2.5.

**Kế thừa.** Sau Olympia, `selfhost/` là code **dùng ngôn ngữ như người dùng** — tức
từ đó mọi thay đổi ngữ nghĩa lại có reverse: nếu `selfhost/` vấp, **luật sai**, không
phải code sai. Đó là giá trị thật của việc trả nợ: biến `selfhost/` từ **gánh nặng**
thành **corpus kiểm chứng**.

**Và đó cũng là điều kiện để O6a/O6b khả thi.** Chỉ khi `selfhost/` sạch `unsafe` và layout
`std/` ổn định thì mới có thể **khoá ABI** — vì ABI là hợp đồng về **layout**, mà hợp đồng chỉ
ký được khi layout đã thôi thay đổi. Đây là lý do thứ tự Olympia-trước-O6 **không phải** tuỳ ý.

---

## 8. Liên kết

- [PLAN.md](PLAN.md) — kế hoạch ngôn ngữ 0.7.1 (nguyên 0.7.0, đóng băng tại `I1…I1d`, không xoá)
- [OLD_PLAN2.md](OLD_PLAN2.md) — 0.5 self-host + 0.6 `H10`
- [spec/ownership.md](spec/ownership.md) §7 — năm năng lực, §7.3 lý do không early-return
- [docs/Ownership/Unsafe_vs_Unverified.md](docs/Ownership/Unsafe_vs_Unverified.md)
- [selfhost/O_NOTES.md](selfhost/O_NOTES.md) — nhật ký chiến dịch (tạo ở O0)
- [selfhost/ORACLE_BUGS.md](selfhost/ORACLE_BUGS.md) — 57 mục loại A, đầu vào của L9
- [spec/deferred.md](spec/deferred.md) §2.3 — ABI nguồn; O6a/O6b đã mở ABI nguồn trên
  Win64/Linux, phần còn lại (binding trực tiếp C++ theo mangling thật, `std::vector` 24 B,
  8 layout `std/`) hoãn tới 7.x (`I11`), chờ **Iris** (ánh xạ ABI Vyn ↔ C++) chốt