# I_NOTES — the `I` packages (0.7 language completion)

Running notes for the `I` series in [PLAN.md](../PLAN.md).  One section per
package.  Every number below names the command that produced it, and nothing
here changes the language.

## I1 — dropped structures and the two implementations

`spec/vyn07.md` is the link-only 0.7 contract: it names the two features 0.7
implements and points at `spec/dropped.md` for every reason and replacement
instead of copying them.  `spec/dropped.md` is now **Accepted** and is the only
place the drop list lives.

### Implemented

| feature | site | fixtures | measured |
| --- | --- | --- | --- |
| `static_assert(cond[, "msg"]);` | `parser.vyn:3617` (`parse_static_assert`, statement kind 17) → `hir_builder.vyn:5317` (folds with `eval_const_expr`, returns the empty statement `new_stmt(13, ...)`) | `hir/constexpr/63_static_assert_ok.vyn`, `e_11_static_assert_false.vyn`, `e_12_static_assert_nonconst.vyn` | true: `--hir` exit 0 and no MIR/codegen branch sees the statement, so `--llvm` emits nothing for it; false: `static assertion failed: "one plus one is two"`; non-constant: `static_assert condition is not a constant expression`; both exit 1 |
| `p - q` | `hir_builder.vyn:6979` (result type `int64`) → `emitter.vyn` `lower_binary` (`sub` on the two `ptrtoint`s, then `sdiv` by `sizeof(*p)`; `:3001` at this commit) | `codegen/250_ptr_sub.vyn`, `hir/type/e_55_ptr_add.vyn`, `hir/type/e_11_binary_ptr_sub.vyn` | `250_ptr_sub.vyn` exits 0 through the `link` section (`d == 3`, `e == 2`, `z == 0`); `p + q` is still rejected; different pointee types give `'-' between incompatible types` |

`static_assert` is **block scope only**: outside a function body the parser does
not treat it as a statement, so 0.7 documents that limit (`vyn07.md` §2) rather
than pretending namespace scope works.

`e_11_binary_ptr_sub.vyn` changed meaning: it used to pin `pointer subtraction
is not supported`; it now pins the mixed-pointee diagnostic.  It is the only
pre-existing fixture whose records changed.

### Dropped (11 sites, 6 structures)

| structure | sites | fixture |
| --- | --- | --- |
| `union` | `parser.vyn:3439` (declaration), `:3382` (expression) | `parser/err/i1_union.vyn` |
| `constinit` | `parser.vyn:3445`, `:3390` | `parser/err/i1_constinit.vyn` |
| `try` / `catch` / `throw` | `parser.vyn:3560`, `:3407` | `parser/err/i1_exceptions.vyn` |
| `goto` / label | `parser.vyn:3552`, `:3415` | `parser/err/i1_goto.vyn` |
| `final` | `parser.vyn:4577` | `parser/err/i1_final.vyn` |
| `using namespace` | `parser.vyn:4703` | `parser/err/i1_using_namespace.vyn` |
| `p + q` | `hir_builder.vyn:6970` | `hir/type/e_55_ptr_add.vyn` |

Every message names the feature **and** the replacement, and none contains
`yet`.  `union` and `constinit` used to fall through to the generic
`expected a type` at namespace scope, so I1 added `dropped_decl_keyword()`
(`parser.vyn:3436`) and hooked it into `parse_top` and `parse_statement`: a
dropped keyword where a declaration is expected is reported as the feature, not
as a missing type.  `parse_top` is hooked before the `extern` branch, so
`union`/`constinit` never reach the type parser at file scope.

### Golden

`update_golden.ps1` only accepted `H10.x` provenance, so a post-oracle step
could not be recorded without mislabelling it; `update_golden.ps1:74` now
accepts `H10.<n>` or `I<n>` (`I1`).  The same script rewrote
`golden/corpus.txt` with `Sort-Object -Unique`, which sorts by the current
culture and therefore put `04_legacy_lt_def_multi.vyn` before
`04_legacy_lt_def.vyn`; the list is a *set* for `check_golden.ps1`, so it is
now append-only (`update_golden.ps1:651`) and an update adds one line instead
of reordering the file.

Fourteen fixtures were re-baselined with `-Reason I1` — the thirteen new ones
plus `e_11_binary_ptr_sub.vyn` — in several invocations of
`update_golden.ps1 -Driver <stage1> -Reason I1 -Fixture <pattern> -Runtime <run>\rt.obj -VymDir <run>\std-vym`.
Note that `-Fixture` matches the whole file name with `-like`, so a value
without `.vyn` matches nothing.  Records and gate checks are counted
differently, which is where `+113` and `+124` come from for the first pass:

- **records: +113** for the first eleven fixtures = 91 `@@` headers (8 each for
  the ten that never link — lex, tokens, ast, hir, mir, llvm, c, o — and 11 for
  `250_ptr_sub`, which also gets `link/{diag,stdout,stderr}`) + 22 rows in
  `compile/{objects,preproc}.tsv`;
- **checks: +124** = those 91 records + 33 hash checks: `check_golden.ps1`
  adds `object` + `module interface` (`-c`, lines 448-449) and
  `preprocessed file` (`-o`, line 469) per fixture, i.e. 3 × 11;
- each later fixture adds 13 records (the ten non-linking sections plus the
  three `link/` records) and 14 checks (13 + one `object` hash — a `codegen/`
  fixture is linked, so `-o` writes no `.i`);
- `link_fixtures` counts `corpus/codegen/*` fixtures that link, i.e. every one
  of them: the `243/244_import_*` pair is not in `corpus.txt` at all, so the
  count is 290 at `0b0498d` (292 files − 2), 291 at `2b688e1` (with `251`),
  292 with `252`, 293 with `253`, 294 with `254`, 295 with `255` and 298 with the
  three `I1b` fixtures. The
  `291` this note carried before I1 was stale.

The `expected:I1` provenance is **self-referential**: the C++ oracle was retired
at H9.9, so these records say "stage1 of this commit", not "clang agrees".

### Gate

`powershell -NoProfile -File selfhost/build.ps1 -TempRoot <scratch> -SelfLink -Golden -Stage1File <file>`

```
stage1/stage2/self-link: identical (SHA A5E55D3C..., measured with I1b applied on top of 48698b9)
checks: 13404, failures: 0
GOLDEN CHECK PASS (1134 fixtures)
BOOTSTRAP PASS
```

The pre-I1 baseline is `13155` checks over `1114` fixtures: the eleven
fixtures of the first pass take it to `13279`, `251` to `13293`, `252` to
`13307`, `253` to `13321`, `254` to `13335`, `255` to `13349` and the four
`I1b` fixtures to `13404` over `1134` fixtures (three `codegen/` at 14 checks each, one
`hir/type/` error fixture at 13). Every count in this note was measured by the
`-Golden` build itself and re-checked by a separate `check_golden.ps1` run.

**The SHA is machine-specific.**  It is the hash of a stage-1 executable whose
`--version` string carries the commit and whose bytes depend on the toolchain
that linked it: the same commit produced `8F8094B9...` and `96B25E33...` here
and `6ACA8AC6...` on a reviewer's machine.  Within one machine the number is
reproducible across TempRoots, which is what the gate uses it for; do not put
an absolute SHA in a merge checklist.

### Review round (PR #2)

Three defects were found by re-measuring the feature; the first one was wider
than the review measured, so it is fixed at its root:

- **elements were sized as their scalar base.**  `sizeof_type()`
  (`emitter.vyn:1313`) keys its scalar table on `base` and ignored
  `ptr_depth`, so `int32** - int32**` divided by 4 (IR `sdiv ..., 4`) while
  `p + n` advanced by 8 and `q - base` returned 2.  A pointer is now 8 bytes
  there, and the ptr-diff branch (`emitter.vyn:3001`) just asks for
  `sizeof_type(element)`.  Fixture `codegen/251_ptr_sub_ptrptr.vyn`
  (`int32**` → 1, `void**` → 2, `link` record exits 0).  This fix was still
  incomplete for structs — see round 3 below.
- **`--ast` dropped the statement.**  `ast.vyn`'s `dump_stmt` had no branch for
  statement kind 17, so it padded and printed nothing and the neighbouring
  `return` was pulled onto a space-padded line.  `ast.vyn:812` now prints
  `static_assert[ "msg"]` plus the condition; `s.sval` is the raw token text
  (quotes included), so it is printed as-is.  All three records changed
  (`63_static_assert_ok` 351 B, `e_11_static_assert_false` 299 B,
  `e_12_static_assert_nonconst` 228 → 286 B — that one has no message, but the
  statement itself was missing from its record, which is the bug).
- **docs said kind 14.**  `spec/vyn07.md` §2 and the `parse_static_assert`
  comment named the HIR statement `static_assert` lowers to as kind 14, but
  `hir_builder.vyn:5317` (`build_stmt`, `a.kind == 17`) emits
  `new_stmt(13, ...)` (14 is `switch`).  Both now say 13.

`spec/dropped.md` gained §2.7: four spellings of the dropped structures still
fall through to the generic parser message (`virtual void f() final`,
`using namespace` inside a function, `union` inside a struct body, a bare
label).  They are compile errors either way; only the message differs, and the
`i1_*` fixtures pin the forms that do have a hook.

### Review round 3: the size of a struct is its layout

`sizeof_type` still was not the layout the emitter prints: it summed the field
sizes and rounded the total up to 8, while `layout_struct`
(`hir_builder.vyn:1550`) and LLVM align every field.  Measured with stage 1 of
`46979ec` by a reviewer and re-measured here:

| program | `sizeof` / LLVM | IR before | IR after |
|---|---|---|---|
| `struct P { int32 x; int32 y; int32 z; }`, `(&p+1)-&p` | 12 | `sdiv ..., 16` → 0 | `sdiv ..., 12` → 1 |
| `struct N { int8 a; int16 b; }`, `(&n+1)-&n` | 4 | `sdiv ..., 8` → 0 | `sdiv ..., 4` → 1 |
| `struct Q { int8 a; int32 b; int8 c; }`, `new Q()` | 12 | `__vyn_alloc(i64 8)` | `__vyn_alloc(i64 12)` |

`struct Pair { int32* a; int32* b; }` of `252` is 16 bytes both ways, so that
fixture could not catch this: the pointer fix and the padding bug cancelled.

`sizeof_type` now delegates to `struct_size` (`emitter.vyn:1420`), which
describes the layout the emitter prints — see round 4 for why it is the
printed one and not `layout_struct`.  `new T` (`emitter.vyn:4315`) and `p - q`
(`:3001`) share it, so the allocation, the `getelementptr` stride and the
divisor cannot disagree.

Three existing records moved, all to the smaller correct size:
`137_new_struct` 8 → 4 (the struct is a single `int32`),
`151_new_struct_pad` 16 → 12, `153_new_nested_struct` 16 → 12.  Fixture
`codegen/253_struct_layout.vyn` pins the three shapes above; its `static_assert`s
also show that `sizeof()` (folded in HIR) and the emitter now agree.

### Review round 4: a struct with a base class crashed the compiler

The round-3 `struct_size` walked the base subobjects — `find_struct` on
`MStruct.bnames`, then `align_up(off, struct_align(base)) + struct_size(base)`
— and recursed into itself.  Any struct with a base class (an empty base is
enough) reached through `sizeof_type` by `p - q` or `new T` then aborted the
compiler with an access violation:

```vyn
struct E { };
struct C : public E { int8 c; };
int32 main() { unsafe { C c; if ((&c + 1) - &c != 1) { return 1; } } return 0; }
```

`8e85ba6`: exit `-1073741819` (`0xC0000005`); stage 1 of `46979ec`: exit 0.
Golden stayed green because no fixture used `new` or `p - q` on a derived
struct (`239`–`240` only build one on the stack).

The base walk is also **wrong in principle**: `%struct.Name` is printed with
the inherited fields flattened (`C : E { int8 c; }` prints `type { i8 }`),
there is no base subobject, so a size that adds one describes a layout the
emitter never emits — and `p + n` (opaque `getelementptr` over the printed
type) would keep a different stride from `p - q`.  `struct_size` now walks
`MStruct.fields` only — the vptr when polymorphic, then every field (inherited
ones are already at the front), each aligned with `sizeof_align`, the total
rounded up to the struct alignment.  `base_field_count` and the whole
`bnames` path are gone, which removes the crash and the second layout with it.

`254_struct_inherit.vyn` pins the shapes that used to abort: empty base, two
bases, three levels, a polymorphic base, each with `(&x + 1) - &x` and, where
an object is allocated, `new` plus field writes.  Gate after the rewrite:
`checks: 13335, failures: 0`, `GOLDEN CHECK PASS (1129 fixtures)`,
`BOOTSTRAP PASS` — and the three round-3 records did **not** move again, which
is the check that the printed layout agrees with `layout_struct` for a struct
without bases.

Two size bugs were left open here, both older than I1 and fixed in round 6
(`I1b`): `sizeof(T)` folded in HIR from `layout_struct`, which counted base
subobjects, so an inherited struct reported more than the printed type
(`sizeof(PolyD)` 32 vs `{ptr, i32, i32}` = 16); and `max_align_t` printed
`i8` while `sizeof_type` sized it 8, so `struct S { max_align_t m; int8 b; }`
printed `{ i8, i8 }` (stride 2) and was still sized 16 - the divisor and the
`__vyn_alloc` disagreed for that one field type, before and after this commit.

### Review round 5: a grandparent's field was dropped

`mir_builder` flattened only the *direct* bases' fields into
`MStruct.fields`, so `L3 : L2 : L1` produced the run `{m, z}` and `v` did not
exist in the MIR struct at all.  `find_field` returned -1, `lower_member_addr`
fell back to index 0 whenever `strict == 0`, and `p->v = 123456` stored four
bytes into `m`'s slot - which the printed `{i16, i8}` (4 bytes) and the
`__vyn_alloc` that now matches it did not reserve.  A read of the same field
raised `internal: field not found in struct` instead, on the second access in
the same function.

`MirBuilder::push_hfields` (`mir_builder.vyn:3844`, called from `build()` at
`:4037`) walks the bases depth first - a grandparent's run before its child's -
and then copies the struct's own fields, which is the order `%struct.Name`
prints.  `%struct.L3` becomes `{i32, i16, i8}`, the field is found, the store
lands inside the object and `struct_size` reserves 8 bytes for it.

`255_struct_deep_inherit.vyn` pins a three-level chain on the stack and on the
heap plus a polymorphic three-level chain (`R : Q : P`), whose vtable run the
same flattening feeds.  It is the only fixture whose records moved: the
single-level `239`/`240`/`254` shapes and every other golden stayed byte-equal,
so this changes no layout that was already right.

### Review round 6: layout, `new` and `sizeof` agree (I1b)

I1 settled that a struct's size is the layout the emitter prints. Measuring
that same path turned up four older bugs; every one reproduces identically on
the stage 1 of `46979ec` (before I1) and of `185a495`, so none is a regression.

| # | Shape | Before | After |
| --- | --- | --- | --- |
| 1 | `new P(5)` on `struct P { virtual ...; int32 x; }`, then `p->id()` | run `-1073741819` | exit 0, `x == 5`, dispatch reaches `P::id` |
| 2 | `struct S { S s; int32 x; };` | compile `-1073741571` (`0xC00000FD`) | `error: struct 'S' contains itself by value` |
| 3 | `sizeof(PolyD)` vs `%struct.PolyD` | 32 vs 16 | 16 vs 16 |
| 4 | `struct S { max_align_t m; int8 b; }` | `(&s + 1) - &s` = 0, `sizeof(max_align_t)` = 8 | 16-byte `i128`, `sizeof(S)` = 32, stride 32 |

Fixes, each on the single source of truth it belongs to:

- `lower_new` (`emitter.vyn:4313`) finds the struct before branching, stores
 `zeroinitializer`, calls the existing `init_vptr` (`:4759`, the helper the
 `alloca` path already used) and offsets the argument loop by one slot when
 `MStruct.is_poly`. The vptr is part of the printed type but not of
 `MStruct.fields`, so argument 0 used to land on it and no vtable was ever
 written on the heap path.
- `layout_struct` (`hir_builder.vyn:1672`) accumulates the *flattened* field
 list — bases depth-first through `add_flat_fields`, then the struct's own
 fields, one vptr when polymorphic. A base no longer contributes its size, its
 padding or a second vptr to the total.
- `walk_by_value` (same file) rejects a by-value cycle before layout
 (`err_struct_contains_itself`), instead of letting `sizeof_type`/`struct_size`
 recurse until the compiler's own stack overflows.
- `max_align_t` is `i128`/16 everywhere: `llvm_type`, `sizeof_type`
 (`emitter.vyn:1313`) and HIR `type_size`.

Fixtures: `codegen/256_new_poly_args.vyn` (`new` on a polymorphic struct,
named and inherited field, virtual dispatch, no-argument `new`),
`257_sizeof_layout.vyn` (`sizeof` equals the printed layout and the pointer
stride), `258_max_align_t.vyn` (`i128` stride) and
`hir/type/e_56_struct_contains_itself.vyn` (clean diagnostic at the field).
Nine existing fixtures were re-blessed with `-Reason I1b`: the eight `new`
fixtures whose IR now zero-initializes and sets the vptr (`138`, `147`, `151`,
`153`, `252`, `253`, `254`, `255`) and
`hir/constexpr/15_sizeof_struct_virtual_base.vyn`, whose `sizeof` folded 32
where the printed type is 16. Records: +71 (`+39` from the three new codegen
fixtures, `+10` from the new error fixture, `+22` rewritten).

Gate: `13404` checks over `1134` fixtures, `298` of them linking.

### Rename regression fixed here

`app/cli.vyn:250` said `legacy .vyn still accepted` — the rename rewrote both
sides of the sentence.  `.ivy` is the legacy extension; the help text now says
so.  The string is not in golden, which is why the rename gate did not catch it.

### Review round 7: the gaps round 6 left open (I1c)

Four independent reviews (DeepSeek V4.1 Flash, GPT-6 Luna, Claude Haiku 5.5,
DeepAI Cyber) all returned "needs work". Three findings that two or more models
agreed on reproduce on the stage 1 of round 6; two more come from reading the
code. Round 6's fixtures could not catch any of them: they only exercise
`layout_struct` and non-template `new`.

| # | Shape | Before | After |
| --- | --- | --- | --- |
| 1 | `sizeof(D<int32>)` vs pointer stride, `template <typename T> struct D : PB` | 32 vs 16 | 16 vs 16 |
| 2 | `struct S { Box<S> b; }` | `cvis_` indexed at `nstructs + k` in a table sized `nstructs + 1` | diagnostic; no out-of-bounds write |
| 3 | `P p = {5}` on a polymorphic struct | `x` lost, `p.id() + p.x` = 7 | `x == 5`, 12 |
| 4 | `new Box<int64>(9000000000)` | `error: cannot initialize variable ... with a value of type 'Box*'` | exit 0, value round-trips |
| 5 | base edge back onto the path; base chain deeper than 64 | silently returned / silently truncated | `struct 'S' contains itself by value` / `struct nesting is too deep` |

Fixes:

- `layout_spec` (`hir_builder.vyn:9446`) seeds `flat_off_`/`flat_align_` and
  calls `add_flat_fields`, the same run `layout_struct` uses, instead of
  adding whole base subobjects.
- `cvis_` (`hir_builder.vyn:446`) is sized for the global index space
  (`nstructs + ntoks + 17`) and zeroed over it.
- `walk_by_value` (`:1646`) separates "finished" (2) from "on the path" (1)
  for every edge, bases included. The parser rejects `struct A : A` before
  layout, so the fixture pins the specialization cycle, which does reproduce.
- `lower_init_list_into` (`emitter.vyn:4415`) calls `init_vptr` after the
  zero store and shifts element indices by one slot when the struct is
  polymorphic.
- `build_new` (`hir_builder.vyn:7569`) resolves `a.type` through
  `resolve_alias`/`resolve_template_struct_type` before adding the pointer.
- `add_flat_fields` (`:1599`) reports `err_struct_nests_too_deep` instead of
  laying out a truncated struct.

Fixtures: `codegen/259_new_template_args.vyn` (`new Box<int32>(42)` and
`new Box<int64>(9e9)`, `sizeof` 4/8), `260_sizeof_spec_layout.vyn` (spec with
a polymorphic base: `sizeof` = stride = 16), `261_init_list_poly.vyn`
(`P p = {5}`: `x == 5`, dispatch 7) and `hir/type/e_57_cycle_via_spec.vyn`
(cycle through `Box<S>`). Records: +49.

Gate: `13457` checks over `1138` fixtures, `301` of them linking; stage 1,
stage 2 and the self-link are the same binary
(`F0EF4FF5845B653C0D0E766FBC766267032265385E7DB8DA804C5401FDC6669F`).

### Review round 8: the vtable of a specialization (I1d-1)

Round 7 fixed what a specialization *is laid out as*. The second review
round then asked what a specialization *dispatches to*, and the vtable was
empty of its own methods: `instantiate_struct_template` built them with
`add_function_at` but never copied the three flags `build_method_signature`
sets, and MIR only fills a slot for a function that carries them
(`mir_builder.vyn:4086`). The vtable of a specialization therefore held
exactly the slots copied from its bases, so an override was silently
unreachable and every call ran the base method.

| Shape | Before | After |
| --- | --- | --- |
| `template <typename T> struct D : PB { virtual int32 id() ... }`, slot 0 of `@_ZTVD_int32_t_` | `PB::id` | `D_int32_t_::id` |
| the same override written without `virtual` | `PB::id` | `E_int32_t_::id` |
| `F<T> : PB` with `extra()` and an `id(int32)` overload | `[PB::id, PB::val]` | unchanged, no extra slot |

Fixes:

- `instantiate_struct_template` (`hir_builder.vyn:9943`) sets `is_virtual`,
 `is_pure` and `vtable_of` on the specialization's method, mirroring
 `build_method_signature` (`:4007-4019`).
- `spec_overrides_base` (`:9694`) walks the template's base chain and matches
 the bare method name plus the AST parameter types (`spec_same_params`,
 `:9655`), because a derived method with the base's signature overrides it
 even without the keyword.
- Slot order is untouched: `vtable_put` replaces the slot with the same bare
 name and appends only names it has not seen, so the base layout survives.

Fixture: `codegen/262_spec_dispatch.vyn` — the three shapes above, each
called on the object and through a pointer, `sizeof(D<int32>)` 16, and the
fields of the specializations still written and read. Records: +13.

Gate: `13471` checks over `1139` fixtures, `302` of them linking; stage 1,
stage 2 and the self-link are the same binary
(`24F70AAFCB4892E7E7E07D52805AB26DA913AAAB8D18DC37B73588789EEA0188`).

### Review round 9: the mangled name of a nested argument (I1d-2)

The mangled name of a specialization is the key `find_spec` caches on, so
it has to carry every template argument. `mangle_args` printed `a.base` and
the qualifiers but never `a.tpl_n`/`a.tpl_args`, so an argument that was
itself a template-id collapsed to its bare name: `H<W<int32>>` and
`H<W<int64>>` shared one `%struct.H_W_` and the second type reused the
first layout (8 bytes instead of 16, no diagnostic). The same-looking
variant `W<W<int32>>` went further: the field `T v` looked `T` up in the
active mapping, found `W<int32_t>`, and then the two mapping lookups
replaced the argument's own base name `W` with the specialization being
built, so the field became the struct itself — LLVM refused the module
with `identified structure type ... is recursive`.

| Shape | Before | After |
| --- | --- | --- |
| `H<W<int32>>` and `H<W<int64>>` declared together | one `%struct.H_W_ = { %struct.W_int32_t_, i32 }`, both `sizeof` 8 | `H_W_int32_t__` (8) and `H_W_int64_t__` (16) |
| `W<W<int32>>` | `%struct.W_W_ = type { %struct.W_W_ }`, LLVM error | `%struct.W_W_int32_t__ = type { %struct.W_int32_t_ }`, `sizeof` 4 |
| `Box<T> other` inside `Box<T>` | self type (`%struct.Box_int32_t_`) | unchanged, through the new guard |

Fixes:

- `mangle_one` (`hir_builder.vyn:8883`) is the recursive half of
 `mangle_args`: it prints the base name, then `<`…`>` for every
 `tpl_args[j]` when `tpl_n > 0`, then the qualifiers and stars. The flat
 primitive form is byte-identical, so no other name moves.
- `resolve_alias` (`:1840`) and `substitute_type` (`:8962`) apply a
 mapping entry only when the type has no template arguments
 (`tpl_n == 0`): a bare `W` is the injected-class-name and means the
 specialization being built, while `W<int32>` is a distinct type that
 must keep its arguments.
- `resolve_template_struct_type` (`:10083`) returns the specialization's
 own mangled name while that name is on the `bld_` stack (`:9848`), so a
 field of the template's own type (`Box<T> other`) does not instantiate
 itself again; `find_spec` has no entry yet while the fields are built.

Fixtures: `codegen/263_spec_mangle_nested.vyn` — both `H` specializations
at once, `sizeof` 8/16 and a 64-bit value written into the larger one;
`codegen/264_spec_nested_spec.vyn` — `W<W<int32>>` and `W<W<int64>>`,
`sizeof` 4/8, the nested field read back.

Three older fixtures used a nested template-id and change with the new
name; all three are re-blessed:
`hir/template/05_nested_specialization.vyn` (`Box<Box>` →
`Box<Box<int32_t>>`), `codegen/212_template_struct_nested.vyn` and
`codegen/h10_P1_nested_template_id.vyn` (`Wrap<Box<int32_t>>`). Their
comments are updated to say what the mangle now does.

Gate: `13499` checks over `1141` fixtures, `304` of them linking; stage
1, stage 2 and the self-link are the same binary
(`418E451D089F32214066EF6599E272DEA33A40584BE0F39513870CBAC7E3B618`).
### Review round 10: base and field written as a template-id (I1d-3)

`AType` carries the template arguments of a base, but the parser's base pool
was a `long*` behind `push_base(const char*)` / `base_at`, so
`struct X : D<int32>` recorded only `D`. `build_structs` looked `D` up in
the struct table, found nothing, and `walk_by_value` never saw the base:
`%struct.X` was `{ i32 }`, `sizeof` 4, and every inherited member reported
`no member`. A field declared with a template-id failed the same lookup
later, in the member expression: the node kept
`resolve_alias(f.type)`, so `h.d.v` on `Holder { D<int32> d; }` reported
`'Box' is not a struct type` (the field type had collapsed to the bare
name). `instantiate_struct_template` rebuilt each base from a bare
`base_name_`, so `template <typename U> struct E : D<U>` dropped the
argument and `E<int32>` had no base fields at all.

| Shape | Before | After |
| --- | --- | --- |
| `struct X : D<int32> { int32 k; }` | `%struct.X = type { i32 }`, `sizeof` 4, `x.v`/`x.id()` errors | `{ i32, i32 }`, `sizeof` 8, `v` = 5, `id()` = 5 |
| `Holder { D<int32> d; }`, `h.d.v` | `'Box' is not a struct type` (field type collapsed to a bare name) | `%struct.D_int32_t_` field, `h.d.v` reads back |
| `template <typename U> struct E : D<U>` | `%struct.E_int32_t_ = type { i32 }`, `sizeof` 4 | `{ i32, i64, i32 }`, `sizeof` 24, 64-bit `b` round-trips |

Fixes:

- `bpool_` (`parsing/parser.vyn:224`) is an `AType*` (48 bytes per entry);
 `push_base(AType)` stores the whole type, `base_type_at` bounds-checks and
 returns an empty entry outside the range, `base_at` keeps the `const char*`
 reader for the existing consumers, and `set_base` writes a resolved base
 back. `parse_struct` passes `bt` instead of `bt.base`.
- `build_structs` (`hir/hir_builder.vyn:4074`) resolves every base through
 `substitute_type(resolve_alias(base), gmap_base_)` and
 `resolve_template_struct_type` before `walk_by_value`, then stores it with
 `set_base` — the layout, the member lookup and the exported base list see
 the same specialization name. The pass runs inside `build_structs` because
 instantiation appends specs to the struct table: a base can be a
 specialization created during the loop, and the loop only walks the
 original count.
- `instantiate_struct_template` (`:9874`) starts each base from
 `base_type_at(tpl.bstart + bk)` instead of rebuilding it from
 `base_name_`, so a base written with the template's own parameter (`D<U>`)
 is substituted with the instantiation map.
- Member access (`:5677`) keeps the resolved field type
 (`resolve_template_struct_type(resolve_alias(f.type))`), so a field
 declared with a template-id reaches the MIR and the emitter as the
 specialization.
- `app/pipeline.vyn` copies a specialization's bases with `push_base(bt)`.

Fixtures: `codegen/265_spec_as_base.vyn` — `struct X : D<int32>` (inherited
`v`, `x.id()`, `sizeof(X)` = 8, `X[2]` stride 8) plus
`Holder { D<int32> d; }` for the field-template-id path;
`codegen/266_template_base_param.vyn` — `template <typename U> struct E :
D<U>`, `sizeof(D<int32>)` = 16, `sizeof(E<int32>)` = 24 (20 bytes of fields
rounded to the 8-byte base alignment), `E<int32>[2]` stride 24, `b`
round-trips as a 64-bit value.

Limits: a specialization that contains itself by a concrete template-id
field (`template <typename T> struct D { D<int32> d; T v; }`) still emits
`%struct.D_int32_t_ = type { %struct.D_int32_t_, i32 }` — the field is not
cycled because the layout of a spec is not walked by `walk_by_value`
(`I1d-6`). A direct self-base (`struct D : D`) is rejected at parse time as
an unknown base type, so no base cycle can reach the layout this round.

Gate: `build.ps1 -TempRoot <dir> -SelfLink -Golden` → `checks: 13527,
failures: 0`, `GOLDEN CHECK PASS (1143 fixtures)`, `BOOTSTRAP PASS`,
stage1/stage2/self-link `22F5FFB7146E7073AA748790A59C805B89E1275EE6DC181944044E5AA8D4F1FD`;
hai fixture mới được re-bless (+13 record mỗi fixture), mọi record cũ không đổi.


### Review round 11: braced initializer against a struct with a base (I1d-4)

HIR `build_struct_init` (`hir_builder.vyn:4781`) took `nf = sd.nfields` and
`sd.fields[target]` of the struct itself, while an initializer is laid down
against `MStruct.fields`, which `push_hfields` (`mir_builder.vyn:3844`)
builds base-first. The two lists agree only while the struct has no base —
the case fixture I1c pinned. With a base, `X x = {5, 7}` reported `too many
initializers for struct 'X'` (nf = 1) and `{.v = 3}` reported `no field named
'v'`; `{.k = 4}` wrote 4 into `v` (flat element 0), and `Q q = {4, 6}` over a
polymorphic base failed the same way even though the emitter would have
shifted the index by one for the vptr.

| Shape | Before | After |
| --- | --- | --- |
| positional `X x = {5, 7}` | `too many initializers for struct 'X'`, nf = 1 | flat `{ v, k }`: `v` = 5, `k` = 7, `sizeof` 8 |
| designated `X y = {.v = 3, .k = 9}`, `{.k = 4}` | `no field named 'v'`; `{.k = 4}` wrote `v` | `v`/`k` set by name, the skipped field stays 0 |
| `Q q = {4, 6}`, `Q : P<int32>` | `too many initializers for struct 'Q'` | GEP index 1/2 (vptr at 0): `v` = 4, `k` = 6, `id()` = 4 |

Fixes:

- `flat_fields(si, depth)` (`:1661`) appends every base's fields depth-first
 (each base resolved through `base_type_at` + `resolve_alias` +
 `resolve_template_struct_type`, the same order `add_flat_fields` prints) and
 then the struct's own fields to the scratch `ffbuf_`, and returns the count;
 the recursive walk is bounded at 64 like `add_flat_fields`.
- `ffbuf_` (`:197`) is an `AField*` — 72 bytes per entry, `total_fields + 16`
 entries — allocated and freed next to the `ilres_`/`ilini_` scratch pools
 (`:550`, `:726`). It holds the raw `AStruct` fields, so the element's type is
 resolved at use, as before.
- `build_struct_init` sets `nf` from `flat_fields` (`:4784`) and the designator
 search and the element type read the flat buffer (`:4815`, `:4869`);
 `ilres_`/`ilini_` were already sized from `total_fields` and are indexed by
 the flat target without a change.
- The list is rebuilt at the top of every element (`:4796`): a nested braced
 initializer would reuse the one scratch buffer (today only a declaration
 initializer can be braced, so this is a guard, not a path a fixture reaches).

Fixtures: `codegen/267_init_list_base.vyn` — `struct X : D<int32>` with
positional `{5, 7}`, designated `{.v = 3, .k = 9}`, the skipped field of
`{.k = 4}`, `sizeof` 8 and `x.id()`; `codegen/268_init_list_base_poly.vyn` —
`struct Q : P<int32>` with a virtual base: positional and designated values
land at GEP index 1/2, `sizeof(Q)` 16, `id()` dispatches to the base method.

Limits: a braced list inside a braced list (`H h = {{11}}` for
`H { D<int32> d; int32 k; }`) is not parsed — the parser accepts a braced
initializer only as a declaration initializer and the element type is then
seen as `int`, so brace elision is untested and unsupported this round.
Designator order is not enforced: `{.k = 9, .v = 3}` is accepted (the cursor
advances past `k` and the named lookup still finds `v`), matching the
pre-I1d-4 behaviour; a field named twice still diagnoses and the last value
wins.

Gate: `build.ps1 -TempRoot <dir> -SelfLink -Golden` → `checks: 13555,
failures: 0`, `GOLDEN CHECK PASS (1145 fixtures)`, `BOOTSTRAP PASS`,
stage1/stage2/self-link identical
`E275EE0BD2552082272058DB5A7E133DB6574FA9B34A08ECD777AD6719DEB6A1` (`27251712`
bytes); `267`/`268` re-blessed (+13 records each), no older record changed.


### Review round 12: `sizeof` of an enum and of `nullptr_t` (I1d-5)

`type_size` (`hir_builder.vyn:1547`) matched every primitive by name and a
struct through `find_struct`, but it had no branch for an enum and none for
`nullptr_t`, so both reached the 4-byte default. The emitter sizes a field
from the declaration (`%struct.S = type { i8, i8 }`,
`%struct.N = type { ptr, i32 }`), so `sizeof` disagreed with the printed
layout and with the stride of an array of the struct.

| Type | Before | After | Printed |
| --- | --- | --- | --- |
| `enum E8 : int8` | 4 | 1 | `i8` |
| `enum E64 : int64` | 4 | 8 | `i64` |
| `struct S { E8 e; int8 x; }` | 8 (`E8` 4 + `x` 1, align 4) | 2 | `{ i8, i8 }` |
| `struct T { E64 q; int32 r; }` | 8 (`E64` 4 + `r` 4) | 16 | `{ i64, i32 }` |
| `nullptr_t` | 4 | 8 | `ptr` |
| `struct N { nullptr_t p; int32 k; }` | 8 (`p` 4 + `k` 4) | 16 | `{ ptr, i32 }` |

Fixes:

- `type_size` asks `find_enum` (`:2287`) for the type and returns the size of
 the enum's `underlying` (the parser defaults it to `int`), so an unscoped
 enum without an underlying type keeps sizing 4.
- `nullptr_t` returns 8 explicitly: it is a pointer, but the pointer branch
 only looks at `ptr_depth`, and `nullptr_t` has none.
- Case 3 of the row needed no code: `find_struct` already scans the
 specialization names (`:2179`) and returns their global index, so a type
 that still spells a specialization by its mangled name resolves through
 `struct_size`/`struct_align` like any struct. Measured on `W<int64> {T a; T
 b;}` inside `H { W<int64> w; int32 k; }`: `sizeof(W<int64>)` 16 and
 `sizeof(H)` 24. I1d-1 added the scan and I1d-3 removed the path that stored
 the bare name; a `find_spec` fallback in `type_size` would be dead code and
 is not added.

Fixtures: `codegen/269_enum_size.vyn` (`E8`/`E64`, `S`/`T`
`sizeof`, an `S[2]` array with an `int8` field written at index 1, runtime
enumerator values) and `codegen/270_nullptr_size.vyn` (`sizeof(nullptr_t)`,
`sizeof(N)`, `N[2]` stride 16).

Limits: an enum field cannot be compared with an enumerator constant
(`s.e != A8` reports `'!=' between incompatible types`) - the constant folds
to an integer literal while the field keeps the enum type; the fixture
converts the field to its integer type first. `sizeof` of an array type still
returns the element size (`sizeof(a[0])` is used, never `sizeof(a)`); that pin
is older and out of scope here.

Gate: `build.ps1 -TempRoot <dir> -SelfLink -Golden` → `checks: 13583,
failures: 0`, `GOLDEN CHECK PASS (1147 fixtures)`, `BOOTSTRAP PASS`,
stage1/stage2/self-link identical
`AA78EF51DF93C9B2A626AD05E207EBDEEC9FDAF1A8DDAEB7388AA5BF57484F7E` (`27252224`
bytes); `269`/`270` re-blessed (+14 checks each), no older record changed.


### Review round 13: the specialization layout walk (I1d-6)

`walk_by_value` ran only from `build_structs` over the parser's struct AST
(`:4057`); a specialization never reached it, so `template <typename T> struct
Node { T v; Node<T> next; }` was exported with its own mangled name as a
field and the LLVM verifier stopped the module with `identified structure
type 'struct.Node_int32_t_' is recursive` instead of a source diagnostic.
Case (b) of the row (`struct A { int64 a; W<W<int32>> w; }` reported `contains
itself by value`) does not reproduce on `3c1345f`: `A` compiles and prints
`{ i64, %struct.W_W_int32_t__ }`, and the earlier probe `p6b` passed; the
mangled-root fix from I1d-2 (round 9) closed it, so only (a) needed code.

`layout_spec` (`hir_builder.vyn:9576`) now calls `this.walk_by_value(gidx)`
before it sizes anything. The spec is already in `spc_name_` (added at
`:9986` before the call at `:9987`), so a field of its own type resolves back
to `gidx` and the existing `fi == si` test reports `struct 'Node<int32_t>'
contains itself by value` at the field (`e_58_self_spec.vyn:8:13`), the same
message `e_56`/`e_57` produce for a parser struct and a spec reached through
one.

`add_flat_fields` walks one shared `flat_off_`/`flat_align_` pair, so a
nested layout started from inside a walk left the cursor pointing into the
inner layout. `layout_struct` (`:1779`) and `layout_spec` save the pair and
restore it after reading their own `align` (`:1825`-`:1829`,
`:9631`-`:9635`). A nested specialization now sizes and works:
`W<W<int32>>` is 16 (`{ %struct.W_int32_t_, %struct.W_int32_t_ }`), a parser
struct holding it 24, and the four `int32` leaves round-trip.

Fixtures `hir/type/e_58_self_spec.vyn` (recursive spec -> diagnostic) and
`codegen/271_spec_field_spec.vyn` (`sizeof(W<int32>)` 8, `sizeof(W<W<int32>>)`
16, `sizeof(A)` 24, every leaf written and read back).

One older fixture changes semantically: `hir/template/05_own_type_field.vyn`
(`Box<T> { T value; Box<T> other; }`) passed every mode because a spec was
never walked -- `--hir` printed `decl Box<int32_t> b` and only the default
`compile` failed in the LLVM verifier. It now reports `struct 'Box<int32_t>'
contains itself by value` at `other` (line 6, column 52) and its 8 records are
re-blessed. A pointer to the own type stays legal (the walk skips
`ptr_depth > 0`): `codegen/274_own_type_pointer.vyn` sizes `Box<int32>` 16
(`{ i32, ptr }`) and round-trips `b.other = &b; p->value`.

Limits: mutual recursion between two specializations (`A<int32> { B<int32> b;
}` and `B<int32> { A<int32> a; }`) is still not diagnosed at the source:
while `A` is being substituted its name is not yet in `spc_name_`, so `B`'s
field keeps the mangled name and only the LLVM verifier sees the cycle. That
shape stays a limit this round, not a fix.

Gate: `build.ps1 -TempRoot <dir> -SelfLink -Golden` → `checks: 13622,
failures: 0`, `GOLDEN CHECK PASS (1150 fixtures)`, `BOOTSTRAP PASS`,
stage1/stage2/self-link identical
`03BC50FE54809998402D2CEEDEDB79961EF6DC1B54AD2256B81CA2623EF3EF3F` (`27252736`
bytes); three new fixtures and `05_own_type_field` re-blessed (+39 checks), no
other fixture changed.


### Review round 14: access labels, related pointers, dot on pointer, `detail` body (I1d-7)

Row §I1d-7 lists four independent gaps. Three needed code; item 4 does not
reproduce and its report cannot be expressed in the grammar.

1. **`private`/`protected` were parsed but never stored.** `AField` gains
   `is_private` and `is_protected` (`parsing/ast.vyn:207-208`), so the record
   is 88 bytes (`parsing/module_io.vyn:713`); every raw field pool moves from
   72 to 88 with it (`parsing/module_io.vyn:765`, `parsing/parser.vyn:399`,
   `hir/hir_builder.vyn:551`, `:10058`). `parse_struct_members(bare, is_class)`
   (`parsing/parser.vyn:4408`) starts at private for `class` and stamps each
   field (`:4587-4588`). `build_member` rejects a field outside the declaring
   struct (`hir/hir_builder.vyn:5866`): `in_member_of` (`:4315`) compares
   `current_fn_name()` with `<struct>::`, so `Box::peek` keeps reading
   `this.hidden`, while `main` reports at `e_59_private_member.vyn:20:6`
   `'Box::hidden' is private` and then the existing failed-member cascade
   `left-hand side of assignment is not assignable`; `protected` mirrors it
   with `'Box::guarded' is protected`. Two denied stores produce four lines,
   which is what the fixture pins.

2. **`static_cast` between related class pointers.** The pointer-to-pointer
   rule accepted only the exact base name or `void`, so `static_cast<D*>(pb)`
   for `D : PB` reported `cannot convert from 'D' to 'PB'` in both directions.
   `build_cast` resolves the target through `resolve_template_struct_type`
   (`hir/hir_builder.vyn:7697`) and accepts either direction when
   `is_base_or_derived` (`:2124`) walks the direct base list transitively
   (`:7744-7750`); single inheritance puts the base at offset 0, so the cast
   lowers to the operand. Unrelated pointers keep the diagnostic (`X`/`Y` and
   `B`/`M` probes). `codegen/272_static_cast_base.vyn` covers plain `PB`/`D`
   and `TB`/`TD<int32>`, up and down, and returns 0.

3. **`.` on a pointer** was accepted by the HIR and stopped in the emitter
   with `invalid getelementptr indices`. `build_member` now reports
   `member access on a pointer uses '->', not '.'`
   (`hir/hir_builder.vyn:5842-5848`) and returns the failed-member node;
   `hir/type/e_60_dot_on_pointer.vyn` pins one diagnostic at `p.v`.

4. **Method with a body in `detail::`.** Not reproducible, and the reported
   shape cannot be written: the parser has no `namespace` production
   (`namespace detail { ... }` is `expected a type`), and a plain struct
   literally named `detail` with a virtual body plus a derived `override`
   links and dispatches on `0aaeef9` and on this build.
   `codegen/273_detail_vtable.vyn` returns 0; no code change for this item.

One older fixture changes semantics: `hir/type/57_class_field_types.vyn`
reached `Point::x` with no access label. `class` now defaults to private, so
the fixture gained `public:` (the comment says why) and its three changed
records are re-blessed; `parser/aggregate/08_class.vyn` already labelled
`public:` and is untouched.

Limits: access control is scoped to the struct the field is looked up in, so
a private base field flattened into a derived struct stays reachable from that
derived struct's methods (`D::k` reading `this.h` compiles); `protected`
cross-class and `friend` remain unimplemented — §I1d-8 defers full access
control. The first limit is closed in §I1d-9, which keys the check on the
struct that declares the field; the others stay deferred. The new diagnostics are breaking for code that used to compile
wrong: reading or writing a `private`/`protected` field from outside its own
struct, and `p.member` on a pointer, now fail at the source; the note belongs
in the 0.7.0 `CHANGELOG` at I6.

Fixtures: `hir/type/e_59_private_member.vyn` (own method allowed, two denied
stores), `codegen/272_static_cast_base.vyn`, `hir/type/e_60_dot_on_pointer.vyn`,
`codegen/273_detail_vtable.vyn`.

Gate: `build.ps1 -TempRoot <dir> -SelfLink -Golden` → `checks: 13672,
failures: 0`, `GOLDEN CHECK PASS (1154 fixtures)`, `BOOTSTRAP PASS`,
stage1/stage2/self-link identical
`A38FAA648DD22D3940D8CF4220E749BBE20FF5B257E1854D06810E872DBE0D7A` (`27257344`
bytes); four new fixtures plus `e_59_private_member` and
`57_class_field_types` re-blessed (+50 checks), no other fixture changed;
CI `selfhost-dogfood.yml` green on `33e587c` (both the `pull_request` and
`workflow_dispatch` runs).

Breaking landed early: `CHANGELOG.md` §0.7.0 now carries the `I1d-7` section
(field `private`/`protected`, `class` default access, `.` on a pointer,
related-pointer `static_cast`), by decision to accept the break instead of
waiting for `I6`. `I6` only completes the section with
`I1`/`I1b`/`I1c`/`I1d-2`/`I3b`; `PLAN.md` §I1d-7 and §I6 item 2 record that.


### Review round 15: the deliberate non-fixes (I1d-8)

Row §I1d-8 does not change the compiler. It pins four behaviours so a later
change has to move a fixture with it, and it corrects one claim the row made
about what is reachable.

- `sizeof(A[N])` is the **element** size. `sizeof_type` tests the struct
  before the array (`codegen/emitter.vyn:1349-1357`) and so does the HIR
  `type_size` (`hir/hir_builder.vyn:1629-1633`), so `sizeof(xs)` for
  `int32 xs[3]` folds to 4, not 12. Only a local spelled `T name[N]` reaches
  that case: `sizeof(A[3])` is `expected ')' after sizeof type` and a struct
  field `int32 a[3]` is `expected ';' after field declaration`, so the row's
  `sizeof(int32[3]) = 4` is not a shape this grammar can write.
  `hir/type/sizeof_array.vyn` pins the size and the reason, including that
  the fix is not local: `sizeof` and the pointer stride would have to move to
  `N * element` together with the array-field layout.
- `max_align_t` is 16/16 (`alignof` included), so `{ max_align_t, int8 }` is
  32 rather than the 24 a compiler using the MSVC 8/8 definition gives
  (`hir/type/sizeof_max_align.vyn`). Unchanged from I1b; the ABI caveat stays
  in `spec/vyn07.md` §3.
- Full access control (`protected` across classes, `friend`) is out of I1d, as
  round 14's Limits paragraph says.
- The source ABI (`_ZTV<struct>`, no RTTI, MSVC member names) is a deliberate
  violation of both ABIs, recorded in `spec/deferred.md` §2.3; renaming only
  `_ZTV` would move symbols without opening C++ interop, so it belongs to the
  7.x ABI package.

One thing this row got wrong: `sizeof(<array type>)` cannot be written, so the
row's `sizeof(int32[3]) = 4` names a shape the grammar rejects. The fixture
pins what is reachable (`sizeof` of a local `T name[N]`) instead.

Gate: `build.ps1 -TempRoot <dir> -SelfLink -Golden` → `checks: 13694,
failures: 0`, `GOLDEN CHECK PASS (1156 fixtures)`, `BOOTSTRAP PASS`,
stage1/stage2/self-link identical
`AC37335F00344BD7E7F303F5F4ACC9BA286C3F8913756CBE86459749B690ED26` (`27257344`
bytes); two new fixtures (+22 checks: 6 dump + 3 `-c` + 2 `-o` per non-link
fixture), no existing record changed.

CI `selfhost-dogfood.yml` green on `c94b0fe` (runs `47123026241` and
`47123029360`).


### Review round 16: the access flag has to survive every path (I1d-9)

Round 14 stored `private`/`protected` on `AField` and checked it in
`build_member`, which is enough for a field reached as `obj.name` in one
translation unit. Review of `3039f56` showed three other ways to reach the
same field, and the flag was missing on all of them. They now share one
rule: the check is keyed on the struct that DECLARES the field, and
`lookup_field` reports it in `found_in_` (`hir/hir_builder.vyn:215`,
`:2394`), so inherited fields keep their owner's name.

1. **Specialization clone.** `instantiate_struct_template` copies the template's fields into a
   fresh `AField` block but assigned only `type`/`name`/`line`/`col`
   (`:10136-10137`), so `private:` in the template was gone from the
   specialization and `TB<int32> b; b.hidden = 1;` compiled and ran. The
   clone now copies `is_private`/`is_protected` too;
   `hir/type/e_61_private_spec.vyn` pins `'TB<int32_t>::hidden' is private`
   and `'...::guard' is protected`.
2. **Braced initializer.** `build_struct_init` writes the fields from the
   init-list directly, never through `build_member`, so `Box b = {1, 2, 3}`
   initialized a private field. The check now runs per initializer, before
   the value is built, and reports at the declaration's position
   (`:5001-5007`); `hir/type/e_62_private_aggregate.vyn` pins one private and
   one protected diagnostic from a three-element list, with no
   failed-member cascade (the initializer is not a member access).
3. **`.vym` interface.** The field record was `type:name`
   (`parsing/module_io.vyn:331-354`), so an exported struct lost its labels
   and every importer saw public fields. The token now ends in `#p`
   (`private`) or `#r` (`protected`), stripped by `strip_field_access`
   (`:539-558`). A **public** field keeps the exact bytes it wrote before and
   a file written before the marker existed still parses (no marker means
   public), so no frozen `.vym` record moved and the prebuilt `std/*.vym`
   interfaces stay loadable. The reverse is not supported: an older reader
   would keep `#p` inside the name, so a `.vym` carrying markers needs this
   reader — the interface is regenerated by the same compiler that reads it,
   and the format version byte is unchanged because every existing file still
   means what it meant. Measured round trip: `m.vym` holds
   `struct Box 2 int32_t:hidden#p int32_t:open 0 0 0 0`, and importing `m`
   then writing `b.hidden` reports `'Box::hidden' is private` at the import
   site. A `protected:` field round-trips as `#r` (`'G::g' is protected`),
   and a hand-written pre-marker `.vym` (`struct O 1 int32_t:v 0 0 0 0`) still
   imports and runs, so old interfaces stay loadable.
4. **Diagnostic names the declaring struct.** The message used the struct the
   access went through, so `D d; d.h` for `h` private in `B` said
   `'D::h' is private`. `build_member` now reports `'B::h' is private`
   (`:5868`). `hir/type/e_63_private_inherited.vyn` pins both the outside
   write and the derived member's `this.h` as `'B::h' is private`.

Consequence worth stating: keying the check on the declaring struct closes
the round-14 limit that a derived member could read a base's private field
(`D::peek { return this.h; }` used to compile). That is what C++ does, and it
is now pinned. `protected` in a base is denied to a derived member as well:
C++ would allow it, access control here has never modelled inheritance, and
denying is the safe side — `PLAN.md` §I1d-8 defers inheritance-aware access
out of 0.7. Methods stay out of scope: a `class` method is still callable
from outside (`c.secret()`), only fields are checked. Re-measured on this
build: `'C::x' is private` for a `class` field, no diagnostic for the method.

Fixtures: `hir/type/e_61_private_spec.vyn`, `e_62_private_aggregate.vyn`,
`e_63_private_inherited.vyn` (all exit 1). `e_59_private_member.vyn` is
unchanged: its struct both declares and accesses the field, so its message
reads the same. Three allowed shapes were re-probed and still compile and
return 0: a member reading its own private field, a braced initializer inside
a member of the struct that declares the field, and a public field of a
struct that also has private ones. The braced-initializer check also holds
through the other two paths: `TB<int32> b = {1, 2}` reports
`'TB<int32_t>::hidden' is private`, an imported `Box b = {1, 2}` reports
`'Box::hidden'`, and a derived `D d = {1, 2, 3}` reports the base's `'B::h'`.

Gate: `build.ps1 -TempRoot <dir> -SelfLink -Golden` → `checks: 13782,
failures: 0`, `GOLDEN CHECK PASS (1164 fixtures)`, `BOOTSTRAP PASS`,
stage1/stage2/self-link identical
`EF59A9B58D2DCEAC00296C267F38BE14D1673E6A3F23775CBD2150963B751A77` (`27258368`
bytes); eight new fixtures in total (`e_61`-`e_63` in the first pass,
`e_64`-`e_66` in the review pass, `e_67`/`e_68` in the second review pass;
+88 checks overall, +33 then +22), no existing record changed and none
deleted.  Measured at `8b6f71b` with the second-pass edits uncommitted;
committed as `1ff59df`.

The blocks this round pasted into the two builders at one, two and three
spaces now sit on the 4-space grid the rest of each file uses, and the
whitespace-only `}` in `derives_from` is back at the level of its `if`.  That
is a formatting change only -- `git diff -w --ignore-blank-lines` on the two
files is empty, and it does not move the check count.  `build.ps1:164` bakes
`git_hash()` (HEAD) into the `--version` stamp, so any later commit moves the
binary hash without moving the checks -- do not read a hash difference in a
gate log as a layout effect.

Item 1 of this round (a `static_cast` between inherited pointers keeps the
operand, so it lands on the first base subobject) is decided, not fixed: the
conversion stays an identity like C++ (`emitter.vyn:3110-3112`), the base is
taken to live at offset 0, and neither an offset computation nor a rejection
is added.  The first draft justified that by "`safe` cannot hold a raw
pointer", which is wrong and is dropped here: `safe` can declare `T*` inside
an `unsafe { }` block, and `new` (`hir_builder.vyn:7774-7810`) and `delete`
(`:7814-7828`) are not gated at all, nor is `->` (`:5835-5841`), so a `safe`
function can obtain and aim a pointer without opting out.  `static_cast`
itself does not require `unsafe` (`:7744-7762`); only `reinterpret_cast` and
the C-style cast (`:7713`) and `const_cast` (`:7732`) do.  The decision stands
on C++ semantics, not on a safety argument.  Two consequences stay open and
are written down in `PLAN.md` item 1: casting `D*` to the second base of
`struct D : A, B` still yields `A` (`add_flat_fields`,
`hir_builder.vyn:1664-1697`, lays the bases one after the other), and
`static_cast<Derived**>(Base**)` still converts because the test only compares
`base`; `static_cast<D*>(42)` also converts (`:7754-7755`, C++ rejects it).
Offset-correct upcasting and downcasting wait for the multiple-base model.

The review pass also closed the three write paths that still bypassed the
check (`PLAN.md` items 11-13): a derived constructor initializer
(`build_ctor_member_assign`, `hir_builder.vyn:2943-2952`), a structured
binding (`build_structbind`, `:4570-4573`), and the aggregate path's
declaring struct (`ffown_`, filled by `flat_fields` at `:1730` and read at
`:5001-5007`, so `struct D:B{int32 h;}; D d = {1,2}` now reports the base's
`'B::h'` instead of a lookup that found `D::h`).  Three fixtures pin them:
`e_64_private_ctor_init`, `e_65_private_structbind`,
`e_66_private_shadow_aggregate`.

The second review pass of this round found one more way to reach a private
field and the other direction of the same name-lookup rule: the designated
initializer scanned the flat field list and took the FIRST entry whose name
matched (`hir_builder.vyn:4931-4944`), and bases come first in that list, so
`struct B{int32 h;}; struct D:B{private:int32 h;}; D d={.h=1};` wrote the
public `B::h` and compiled, while the mirrored shape (private in `B`, public
in `D`) was refused as `'B::h' is private`.  The scan now keeps the LAST
match, so the aggregate's own field hides the inherited one exactly as name
lookup does, and both directions are pinned: `e_67_designator_shadow_derived`
reports `'D::h' is private` and `e_68_designator_shadow_base` compiles.  That
is `PLAN.md` item 14 and costs 22 checks.

`PLAN.md` item 6 was the last access hole of this size, and it is closed the
same round: the label only ever reached `AField`, so a `private:` method was
callable from outside (`class C{int32 secret(){...}}; c.secret()` compiled
and ran).  `AFunction` now carries `is_private`/`is_protected`
(`ast.vyn:201-204`), `push_method_record` takes the label as its `access`
argument (`parser.vyn:4373-4376`, five call sites inside
`parse_struct_members`), `HFunction` copies the pair (`hir.vyn:158-161`, set
after both `add_function_at` calls), and `check_method_access`
(`hir_builder.vyn:4364-4396`, called at `:6311`) applies the same
declaring-struct rule as the field checks.  `in_member_named` (`:4335-4358`)
became exact while this was open: the `"<S>::"` prefix must be followed by a
name that holds no further `"::"`, so a nested type's member is not a member
of the outer struct.  Fixtures: `e_69_private_method_call` (`'C::secret' is
private`), `e_70_private_method_member` (a member calling it, exit 0), and
`e_71_protected_method_call` (`protected`).

One of the three open items written down in `PLAN.md` (end of the `I1d-9`
paragraph) is closed in `I1d-10`: the method label now crosses the `.vym`
boundary.  `ModMethod` mirrors `AFunction.is_private`/`is_protected`
(`module_io.vyn:66-79`) and `VymBuf::method` (`:332-345`) appends one label
token to a private/protected record -- ` #p` / ` #r` -- after a *two-byte*
separator, because `ModLine::tok` collapses a separator run into a single
byte and so the doubled blank is the only in-band way to tell a label token
from the name of the next record (`ModLine::more_on_line`, `:476-495`).  A
public record keeps its bytes, so no golden record drifts.  The reader
(`read_method`, `:1561-1602`) takes the label off the end of the record (the
glued form is only accepted when `more_on_line()` says 2, so a `.vym` written
before the token existed cannot lose a name that merely ends in `#p`), and
`pipeline.vyn:379-381` copies the pair onto the merged `AFunction` so the
imported method reaches `check_method_access` labelled.  The writer side is
`pipeline.vyn:1222-1223` filling the record from `AFunction`.

Two gaps are left open on purpose.  No golden fixture can cross a real `.vym`
boundary yet: `e_72`/`e_73` (the only corpus files that `import slice;`) do
reach the import, but `slice<int32>` hits an unrelated codegen bug -- the
mangled generic name `slice_int32_t_` emits an unnamed function, so LLVM
rejects the module with `invalid redefinition of function
'?@slice_int32_t_@@YHAAV@Z'` -- and the same broken interface leaves
`slice<int32_t>` without members (`len()` fails identically), so the pair
stays out of `corpus.txt` until that bug is fixed.  The second gap is base
access specifiers, still swallowed by the parser
(`parser.vyn:4624-4645`).

Gate after `I1d-10` (measured at `87bb8c5` plus this uncommitted fix):
`13815` checks / `0` failures / `1167` fixtures / `314` link, `BOOTSTRAP
PASS`; stage1, stage2 and self-link are byte-identical
(`94AECED3DED71672E112D39127A942DECED27F4935632281B9978D1D7C5852B4`,
`27271168` bytes), i.e. the interface re-encoding changed no golden record.
The run directory of that measurement is
`C:\scratch\r4y\h95_bootstrap_20261207_200748_934_5160`.



## I2 — measure before migrating

`I2` adds two self-host-only flags and a corpus runner.  They are not in
`--help` and `dump()` does not print them, so the CLI smoke baseline is
unchanged; with both flags off the compiler behaves exactly as before (the
golden gate covers the default path).

### Flags

| flag | what it does |
| --- | --- |
| `--audit-unsafe` | Treat every `unsafe` block as if it were `unverified`: the four borrow/lifetime checks (`check_borrow`, `check_assign_borrow`, `check_return`, `check_ref_binding`) and the bookkeeping `register_borrower` that `unsafe` skips today actually run, and every message they would print is recorded instead.  A rejected borrow returns false, so nothing is registered.  Also records each granted raw-op (`require_unsafe`) and each suppressed bounds check.  The move check (`C1`) also runs, which `unverified` keeps, so an audited file can fail where the plain compile passes. |
| `--audit-mir-after-hir-error` | Do not stop when the HIR build fails; run the MIR builder on the rejected unit and record every MIR move guard that fires.  The exit code is unchanged, but stderr gains the MIR diagnostics the HIR run never printed.  By construction this run only sees units HIR rejected; it cannot say anything about units HIR accepted. |

Both print one line per site on **stderr**.  With `--audit-mir-after-hir-error`
stderr also carries the MIR diagnostics themselves (the HIR run never printed
them), not just `audit:` lines — the runner tells them apart by the prefix.

```
audit: <file>:<line>:<col> | <class> | <entry point> | <what>
```

`<class>` is the label from [spec/ownership.md](../spec/ownership.md) §7: `A`
(raw-op privilege), `B1` (a borrow/lifetime message), `B2` (borrow
bookkeeping), `C1` (MIR move guard), `C2` (bounds-check suppression).  A site
that carries more than one class repeats the column (`A,B1`).  The entry point
is `main`: the flags live on the `vyn` CLI, and the `cgdrive`/`mirdrive`
drivers do not arm them.

Under `--audit-unsafe` the borrow bookkeeping runs for real: a rejected borrow
still returns false, so it is not registered, while an accepted one is —
`register_borrower` keeps its `ar_` append.  `I3` suppresses only the message,
not the state, so this matches what `unverified` must leave behind (spec §7.1
B2 = runs).  A file that would fail *outside* an `unsafe` block still fails:
the audit records the extra messages before the run aborts.  `check_borrow`
adds a zeroed `BorrowState` entry (`mir_builder.vyn:1294`) before it decides to
reject, so a rejected borrow can leave an empty entry behind; harmless for the
counts, and the same will be true in `I3`.

### Running it

```
powershell -NoProfile -File selfhost/build.ps1 -Stage1File $env:TEMP\stage1.txt
$driver = (Get-Content -Raw $env:TEMP\stage1.txt).Trim()
powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver $driver
powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver $driver -MirAfterHir
$run = Split-Path (Split-Path $driver -Parent) -Parent
$vym = Split-Path $driver -Parent
$std = Join-Path $run "std-vym"   # built by `build.ps1 -Golden`
powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver $driver -VymDir $vym                  # corpus baseline
powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver $driver -Corpus selfhost -Exclude corpus -VymDir $vym
powershell -NoProfile -File selfhost/audit_unsafe.ps1 -Driver $driver -Corpus std -VymDir $vym
```

The baseline table below is measured with `-VymDir $vym` (the stage 1 output
directory).  `$std` only exists when the build ran with `-Golden`; it is not
needed for the baseline.  A plain build has no `$std`, and the three fixtures
that import `math`/`unique_ptr`/`vector` then fail (extra `diagnostics`, fewer
`A` sites).

The runner prints one line per site sorted by path, then a summary
`mode=... sites=... files=... failed=... diagnostics=... errors=... crashed=... A=... B1=... B2=... C1=... C2=...`.
`failed` counts every non-zero exit; `diagnostics` only exit 1 (a rejected
unit); `errors` exit 2/3, which are the driver's own usage/IO errors (`bad -I`
or `-o` path, fall-through paths in `app/main.vyn`); `crashed` anything else,
i.e. a real crash.  The corpus is a diagnostic corpus, so `diagnostics` is
expected to stay well above zero — the baseline below is `failed=407
diagnostics=407 errors=0 crashed=0`.

The runner exits non-zero when it saw no input, no audit line, or only
failures (a driver that does not know the flag, or an empty corpus, must not
look like a clean run); `-AllowEmpty` turns those three checks off.  A crash or
a driver error always fails, even under `-AllowEmpty`.  The script pins
`TEMP`/`TMP` to its own directory for the run (the driver writes temp `.ll`
files through `_tempnam`), so two audits can run concurrently without
inflating the failure counters; builds need the same isolation, which
`build.ps1` already does.

`-VymDir` adds the prebuilt std interfaces when a fixture imports `math`,
`unique_ptr`, or `vector`.  Build that directory with the same stage 1 that will
run the audit (`build.ps1 -Golden` builds a fresh one) and check that the `.vym`
files are non-empty: a stale stub makes those fixtures fail, which shows up as
a higher `diagnostics` count and fewer `A` sites.  The same directory feeds the
golden `link` mode, where a stale object is worse: a 306-byte `math.obj` passes
`lex`..`o` and makes `codegen/247_std_math.vyn` fail at `link` with unresolved
`math::abs` symbols.

### Measured (stage 1 at `0.6.0`, 1169 corpus inputs)

Pinned: commit `bba213dd220ee028e2b930ea59c1589ddbf89bd0` (tag `0.6.0`),
driver SHA-256
`EDF4B38281A89ABA8FDFA794DF57D4D1D57C43920C20DBCAF8B95F34C811C6AC`
(27,271,168 bytes, `vyn 0.6.0 (bba213dd220e)`).  The driver is built from that
commit with `selfhost/build.ps1 -TempRoot <tmp> -Stage1File <stage1.txt>`; the
SHA depends on the 12-hex git hash stamped into `buildinfo`, so a build at
another commit has a different SHA.

| class | sites |
| --- | --- |
| `A` — raw op granted | 403 |
| `B1` — borrow/lifetime message | 18 |
| `B2` — bookkeeping skipped | 2 |
| `C1` — MIR move guard | 0 |
| `C2` — bounds check suppressed | 4 |
| total | 413 |

That run prints `mode=audit-unsafe sites=413 files=1169 failed=407
diagnostics=407 errors=0 crashed=0 A=403 B1=18 B2=2 C1=0 C2=4`: 407 of the 1169
inputs (the 1167 golden fixtures plus `codegen/243_import_cpp.vyn` and
`244_import_c.vyn`) exit 1, none crash.  Three of those are the std-importing
fixtures (`247`, `248`, `249`) failing on a missing module because the pinned
`-VymDir $vym` is the stage 1 directory and has no std `.vym` files; that is
the command the table is pinned to.  Keep the line as the baseline to diff
future runs against.
Re-measured 2026-12-07 and independently re-verified 2026-12-23 at the pinned
commit and driver above; the earlier row (328 / `failed=384`) came from the
1116-fixture corpus before `I1d` added its fixtures, so it does not reproduce
at HEAD.
The separate `mirror` run over the same corpus reports
`sites=29 files=1169 failed=407 diagnostics=407 C1=29` — all 29 are on units the
HIR builder already rejected, which is the tautology control `PLAN.md` §I2.2
asks for, not evidence about accepted units.

### The three numbers the gate asks for (`PLAN.md` §I2)

1. **Site map for `I3b`** — `selfhost/` 5642 sites (+ `std/` 179) is the
   migration budget: `A` 5515, `B1` 109 (12 shared with `A`), `C2` 30,
   `B2`/`C1` 0.  The 105 places the borrow checker would still see after
   migration are listed above.
2. **`-MirAfterHir` control** — 29 `C1` hits, all of them on units the HIR
   builder rejected (the run is `failed=407`, and the 29 < 407); on `selfhost/`,
   which the HIR builder accepts whole, the same flag reports
   `sites=0 files=31 failed=0`.  Both numbers are controls, not a conclusion
   about accepted units; the C1 conclusion stands on the §7.4 probe.
3. **C2 pinned by an existing record** — `codegen/26_array_unsafe.vyn` in
   `golden/dump/llvm.txt:8365` emits `getelementptr ... i32 5` and `store`
   with **no** `icmp` and **no** `__vyn_panic` call; the next fixture in the
   same file (`27_array_compound.vyn`, line 8383) is the same shape without
   `unsafe` and does carry `icmp uge` + panic.  Nothing new was added to the
   golden; the measurement reuses the frozen pair.

`A` by operation: raw pointer variable declaration 120, C-style cast 71,
pointer dereference 38, address-of `&` 38, `nullptr` 23, pointer arithmetic 10,
`reinterpret_cast` 7, `const_cast` 4, pointer indexing 4, pointer
increment/decrement 2.  Sums to 317 sites, one note each; two of them are the
`A,B1` rows below, which is why the per-class counts add up to 330.

`B1` — the sites where a borrow/lifetime diagnostic fires inside the block,
i.e. what `unverified` will suppress.  They do not fail the program (the
message is suppressed and the borrow is not registered); they are the measure
of how much the escape hides.

- `codegen/168_ptr_arg.vyn:8:13` (`A,B1`) — second mutable reference
- `codegen/248_std_unique_ptr.vyn:65:13` — returning a reference to a local
- `hir/type/53_ptr_compare.vyn:6:20` (`A,B1`) — second mutable reference
- `mir/lifetime/90c_unsafe_borrow.vyn:5:9` — second mutable reference
- `mir/lifetime/90d_unsafe_return.vyn:4:9` — returning a reference to a local
- `mir/lifetime/h10_H19_unsafe_escape.vyn:11:9` — second mutable reference
- `mir/lifetime/h10_H19_unsafe_escape.vyn:12:9` — assignment to a mutably borrowed variable

The `248` row is a template instantiation: the fixture is 23 lines long, and
`65:13` is `return p;` in `std/unique_ptr.vyn`'s `T* release()`, reported under
the name of the file that instantiates it.  `T*` is a pointer value, not a
reference, so the message is conservative rather than a debt (the same shape
as the four `returning a reference to a local` rows in the compiler table
below).  That leaves **6** practical `B1` sites in the corpus.

`B2` — two sites: `mir/lifetime/90c_unsafe_borrow.vyn:4:9` and
`mir/lifetime/h10_H19_unsafe_escape.vyn:10:9`.  The label counts
`register_borrower` only; the state writes inside `check_borrow`
(`mir_builder.vyn:1300-1357`) are bookkeeping too, so `B2=0` in the compiler
table means "no registered borrow", not "no bookkeeping".

`C2` — four suppressed bounds checks: `codegen/26_array_unsafe.vyn:4:10` and
`mir/cfg/05_assign_array_element.vyn:6:12`, `7:12`, `7:21`.

`C1` is zero **inside** `unsafe` on the corpus, but that is "no site yet", not
"the guard is dead code".  The guard is a second, real check:

- HIR checks move unconditionally, including inside `unsafe`:
  `int32 x = 1; unsafe { move(x); int32 y = x; }` fails at `5:19` before MIR.
  So the MIR branch that records `C1` for a *textual* use inside the block is
  shadowed in practice.
- HIR builds the `for` increment **before** the body (`hir_builder.vyn:5260`
  vs `:5267`), so it sees `i` as still live and never revisits it after the
  body's move.  Replace the last line of
  `hir/move/39_for_var_out_of_scope.vyn` with `int32 y = 0;`: the `--hir` run
  prints the complete tree and only then fails at `3:34: use of moved-out
  variable 'i'` — the MIR guard is the only catcher.
- MIR does not track or report inside `unsafe` (`mir_builder.vyn:2149`,
  `:2411`, and `mark_moved_out` at `:2436` share the `unsafe_depth_ == 0`
  test), so this compiles today:

  ```vyn
  void f() {
      int32 i = 0;
      for (i = 0; i < 3; i = i + 1) { unsafe { move(i); } }
  }
  ```

  and under `--audit-unsafe` it fails at `3:28`.  `unverified` keeps `C1`, so
  migration **tightens** this corner; `I3b` keeps both guards and records the
  change.

The second flag only exercises MIR on units HIR rejected, so it cannot speak
about accepted units: 29 `C1` lines on **26** fixtures, three of which hit
twice (`hir/move/09_move_twice.vyn`, `18_assign_rhs_is_checked.vyn`,
`52_move_for_var_in_body.vyn`), and all 26 already carry a HIR diagnostic.  It
is a control, not evidence about units HIR accepts.

### C2 pin

The pin already exists and is frozen: `codegen/26_array_unsafe.vyn` has a
`llvm` record in `selfhost/golden/dump/llvm.txt`.  Re-measured with the stage 1
build: the `unsafe` version emits `getelementptr` + `store` and no bounds
check; the same source with `unsafe` removed emits `icmp uge i64 %tmp.1, 3` and
`call void @__vyn_panic`.  No new fixture and no golden change were needed for
`I2`.

### Gate (this branch)

`build.ps1` (default args) at `a4b8925`: BOOTSTRAP PASS, stage1 == stage2,
`SHA DE54CF9860F2F9B4B3CEE168214C06760978F7AAB038D63FA5C819B36994E054`
(27,225,600 bytes); `-SelfLink` matched at `39662a0`, `f7ac468` and `a4b8925` (same SHA each time).  The SHA
is **not** a hash of the sources:
`build.ps1` stamps the checkout's short git hash into the generated
`selfhost/app/buildinfo.vyn` (`build.ps1:148-164`), so it changes with every commit, even a
doc-only one — compare builds only at the same commit.  The reproducibility
evidence is therefore pinned per commit: two builds at `39662a0` in separate
temp roots gave the same `326AC159…` (and that build's `-SelfLink` matched),
while `f7ac468` gives `408DE358…` and `a4b8925` gives `DE54CF98…` at the same
byte size.

Golden: `build.ps1 -Golden` at `c5b0660` → `GOLDEN CHECK PASS (1114 fixtures)`,
`13155 checks, failures: 0`.  Every later commit on this branch touches only
`.md`/`.ps1` (`git diff --name-only 9838acc..HEAD -- '*.vyn'` is empty).

Audit baselines at commit `bba213dd220ee028e2b930ea59c1589ddbf89bd0`
(tag `0.6.0`), driver SHA-256
`EDF4B38281A89ABA8FDFA794DF57D4D1D57C43920C20DBCAF8B95F34C811C6AC`
(27,271,168 bytes): corpus 413 sites / `failed=407`, mirror 29 /
`failed=407` (all `C1`, all on units the HIR builder rejected — the tautology
control of `PLAN.md` §I2.2), selfhost 5642 / 0, std 179 / 2 — `errors=0`,
`crashed=0` in all four.  Re-measured 2026-12-07 and independently re-verified
2026-12-23 at the pinned commit and driver above.  Build the stage 1 from that
commit with `selfhost/build.ps1 -TempRoot <tmp> -Stage1File <stage1.txt>`, then
reproduce with:

```
$driver = <stage1-dir>\vyn_selfhost.exe;  $vym = Split-Path $driver -Parent
selfhost/audit_unsafe.ps1 -Driver $driver -VymDir $vym                          # corpus
selfhost/audit_unsafe.ps1 -Driver $driver -VymDir $vym -MirAfterHir -AllowEmpty # mirror
selfhost/audit_unsafe.ps1 -Driver $driver -Corpus selfhost -Exclude corpus -VymDir $vym
selfhost/audit_unsafe.ps1 -Driver $driver -Corpus std -VymDir $vym
```

`-MirAfterHir` alone exits `FAILED: no audit line` when nothing fires: the runner
treats an empty run as a broken driver, so pass `-AllowEmpty` when the expected
hit count is 0 (as it is for `selfhost/`, which the HIR builder accepts whole).

### The compiler's own sources

The corpus is a diagnostic corpus; the 0.7.0 migration wave is the compiler
itself.  Two runs, summed (the runner takes one `-Corpus` at a time):

```
-Corpus selfhost -Exclude corpus -VymDir (Split-Path $driver -Parent)  -> 5642 sites, 31 files
-Corpus std -VymDir (Split-Path $driver -Parent)                       ->  179 sites, 13 files (11 compile)
```

The `-VymDir` must be the directory that holds the compiler's own `.vym`
modules (the stage 1 output directory).  Omitting it does not make the runner
fail: it still exits 0 on the shrunken result.  `io` also resolves through the
`<cwd>/std/io.vym` fallback (`imports.vyn:221-243`), so without the stage 1
directory only modules that import `io` still compile; the rest fail and the
run collapses to 396 sites / 26 diagnostics instead of 5642 / 0 (verified at
`0.6.0`, driver `EDF4B382…`).  Always pass `-VymDir` when auditing `selfhost/`
or `std/`.

| class | sites |
| --- | --- |
| `A` | 5515 |
| `B1` | 109 |
| `B2` | 0 |
| `C1` | 0 |
| `C2` | 30 |
| total | 5642 |

The class counts sum to 5654 because 12 sites carry both `A` and `B1`;
`5642` is the number of distinct sites.  Re-measured 2026-12-07 on the `0.6.0`
tree: `A` 5515, `B1` 109 (12 of them shared with `A`), `C2` 30, `B2`/`C1` 0
(`mode=audit-unsafe sites=5642 files=31 failed=0 diagnostics=0 errors=0
crashed=0`).  The previous row (`A` 5617, `B1` 102) was measured with a
different stage 1 and does not reproduce at `0.6.0`; the `B1` rise is the
`&<local>` / second-mutable-reference sites the 0.7 checker now reaches plus the
3 new `I1d` fixtures, not a regression.  `diagnostics=2`: `std/alloc.vyn`
(`C-style type ... requires #pragma vyn cnumber` at `19:30` and friends) and
`std/start.vyn` (`21:8: expected a declaration after export`) do not parse, so
42 of the 44 files contribute; their sites are missing from the table.

The 109 `B1` sites are where the borrow checker will still look once those
blocks become `unverified` (the message is suppressed, so the program still
compiles): 85 `returned reference has unknown lifetime`, 12 `second mutable
reference` from `&<local>` out-parameters (the rows that also carry `A`), 8
`assignment to a mutably borrowed variable`, 4 `returning a reference to a local
variable`.  85 + 12 + 8 + 4 = 109 rows, no double counting.  Those four
`returning a reference to a local` sites are pointer returns (`char*` at
`module_io.vyn:438`, `:672`, `:692`, `AType*` at `hir_builder.vyn:8332`), the
same conservative shape as the `248` corpus row, so the practical count is
**105** (109 − 4).  Converting `unsafe` to `unverified` in the compiler does not
change its behaviour, but it does declare 105 places where the borrow checker is
off on purpose.

### Limits

- The audit records the *site*, not the path that reached it; the runner groups
  repeated reports of one site into a single row, so a loop that trips the
  same check twice still counts once.
- `A` counts grants, not operations: one `unsafe` block with ten dereferences
  produces ten `A` rows, one per source position.
- The `entry point` column is `main` for every row today (see above).
- `check_store` is not audited: it is bypassed inside `unsafe` on purpose, and
  the shape that reaches it is the interpreter's `&<local>` out-parameter store
  (`mir/interpreter.vyn`), a known `I3b` debt rather than a fifth `B1`
  diagnostic.
- `<file>:<line>` is the compilation unit's name, not the definition site: a
  template instantiated from `std/unique_ptr.vyn` reports its line number under
  the importing fixture (the `248` row).  Read it as "the unit being compiled
  at that line", not as a line of that file.
- Audit runs mutate borrow state where `unsafe` would not (`check_borrow` runs
  and sets `has_mutable`/`shared_count`; a temporary `&<ident>` is counted but
  not registered, `mir_builder.vyn:2211-2217`), so a site outside the block can
  be rejected only because of the audit.  The 42-file result is a measurement,
  not a proof that migration is behaviour-preserving; spec §7.3 has the trap.
- `--audit-mir-after-hir-error` keeps the pipeline alive after a rejected HIR,
  so `--hir` combined with it dumps a broken tree; do not pair them.
- Under `--audit-unsafe` the move check runs everywhere, including inside the
  block, and records `C1` without rejecting; `unverified` will reject.  A
  recorded `C1` inside `unsafe` is therefore a migration failure, not a
  suppression site.  *(Historical: since 0.7.1 / issue 0002 `C1` is a real
  diagnostic inside `unsafe` too; `--audit-unsafe` no longer records it there
  and rejects the input instead.  See the I3b section at the end.)*

---

## I3b in 0.7.1 — issue 0002: MIR move guard (C1) inside `unsafe`

Branch `0.7.1` (from `main` `c2914b2`, tag `0.7.0` = `3cb3c78` unchanged).  Decision on
issue 0002: option **A** — close the hole in `unsafe`, do not touch 0.7.0.  `unsafe`
becomes exactly **A + C2**; no keyword reproduces the old move-state bypass.

### Code

- `selfhost/mir/mir_builder.vyn`: `ex_ident` (`:2822`) and `ex_call` (`:3144`) no
  longer test `(unsafe_depth_ == 0 || audit_ != 0)`; the `audit_site("C1", ...)`
  branch that existed only for `unsafe` is removed.  The remaining `audit_mir_` site
  (`--audit-mir-after-hir-error`) is unchanged.  `st_unverified` comment updated.
- HIR check, `unverified`, `C2` (`emitter.vyn:1276`) and `check_store` (`:2477`)
  are unchanged.

### Fixture / golden

- `selfhost/corpus/mir/lifetime/o3_move_c1_rejected.vyn` extended with `g()` using
  `unsafe { move(j); }` inside `for` (keeps the fixture count: 1 195 win64 / 1 211
  linux).  Both functions are rejected at MIR: `7:28` (`i`, `unverified`) and
  `13:28` (`j`, `unsafe`).
- Golden win64 updated with `update_golden.ps1 -Reason I3b` (8 records + manifest
  provenance `expected:I3b`); linux records mirrored from win64 (identical: the
  fixture is rejected at MIR before codegen, platform-independent).
- `check_golden.ps1` on the 0.7.1 stage 1: **GOLDEN CHECK PASS (1195 fixtures)**,
  `checks: 14143, failures: 0` (win64).

### Measured (stage 1 at 0.7.1 code, ~`c2914b2` + patch)

- `--audit-unsafe` over the 1 211 corpus inputs: `mode=audit-unsafe sites=447
  files=1211 failed=433 diagnostics=433 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0
  C2=4`.  `C1=0` by construction: inside `unsafe` the guard is a real diagnostic
  now, not an audited suppression.
- `--audit-mir-after-hir-error -AllowEmpty` over the same inputs: `sites=35
  files=1211 failed=433 ... C1=35` — 35 hits on 32 fixtures (3 fixtures twice: `09`,
  `18`, `52`), all on HIR-rejected units (control only).  Includes C1 firing inside
  `unsafe` for `hir/move/45_unsafe_no_bypass.vyn:6:19`,
  `46_unsafe_no_bypass_then_read.vyn:7:15`,
  `negative/n6_use_after_move_unsafe.vyn:9:19` and
  `mir/lifetime/o3_move_hir_rejected.vyn:7:19`.  (0.7.0 baseline: 29 hits / 26
  fixtures on 1 169 inputs.)
- Probe (stage 1): `for (...) { unsafe { move(i); } }` → `3:28: error: use of
  moved-out variable 'i'`, exit 1, with or without `--audit-unsafe`; re-assignment
  in `unsafe` still passes; `move(x); int32 y = x;` in `unsafe` is rejected by HIR
  at `5:19`.

---

## A1 in 0.7.1 — S-F1: layout computed in dependency order

Branch `0.7.1` (from `main` `c2914b2`; tag `0.7.0` = `3cb3c78` unchanged).  Iris
S-F1: `sizeof`/layout of a struct depends on `import` order because the struct pool
lists the importing source first and imported modules are appended after it; a
field whose struct type has no layout yet contributes 0 bytes.

### Code

- `selfhost/hir/hir_builder.vyn`:
  - `HirBuilder.slay_` field (in `HirBuilder`, allocated `(nstructs + 1) * 8`,
    zero-initialised with the other layout tables in `reset`): 0 = not computed,
    1 = in progress, 2 = done.
  - `ensure_layout_deps(AStruct sd)`: resolves each base (`resolve_alias`,
    `substitute_type`, `resolve_template_struct_type`, `set_base`) and each
    by-value field type (`ptr_depth == 0 && is_ref == 0`), then calls
    `ensure_layout` on the resulting struct index.
  - `ensure_layout(int64 gidx)`: marks 1, runs `ensure_layout_deps`, lays the
    struct out with `layout_struct(gidx)`, marks 2; skips a struct already
    computed and cuts cycles that `walk_by_value` already diagnosed.
  - `build_structs` calls `walk_by_value(i)` then `ensure_layout(i)` (was
    `layout_struct(i)`); `layout_spec` calls `ensure_layout_deps(sd)` before
    saving `flat_off_`.  `layout_struct` saves/restores `flat_off_`/`flat_align_`,
    so a nested layout is safe.
- No HIR parser/check change, no rule change.

### Measured (Win64 + Linux, new seed)

- `theory/std8_layout.py --expect fixed`: **123/123, 0 failed** on both
  platforms; all six `sf1:*` rows are 32/32/32/32/16/16 (were 24/32/24/32/8/16).
- `theory/std8_layout.py --expect bug` on the fixed compiler: **117/123**, the
  6 failing rows are exactly the `sf1:*` ones (mode `bug` pins the 0.7.0
  behaviour: `sf1:win:string-only` 32 vs 24, `string-then-arena` 32 vs 24,
  `arena-field` 16 vs 8, and the three Linux rows).  Expected, not a regression.
- `InterpreterControl` (has `Arena stream_arena`): 64 → 72 bytes; the only
  object diff between old seed stage 1 and new stage 2 was `interpreter.obj`
  `alloc_raw(..., i64 64)` → `i64 72`.
- Fixture `selfhost/corpus/codegen/279_a1_import_order_layout.vyn`: imports
  `arena`; `sizeof(Arena) == 8`, `sizeof(Holder) == 16`, `16 % 8 == 0`.
  The old compiler reports 2 (Holder = 8).
- Golden re-blessed with provenance `expected:A1`; `update_golden.ps1` /
  `update_golden.sh` accept reason `A<n>`.

### Seed / self-host

- Seed refreshed: Win64 `vyn-stage0.exe` `92122FE9437F5C214A8A841C9B48578BA46C2B6F8A0BC5C8A948C31BC6CFBDBD`
  (27 453 952 bytes), Linux `vyn-stage0` `75b3982a850e12b39231387c69d6c4cd0e1730a31f3853dd9a27add1f913261f`
  (1 463 152 bytes); `.sha256` and `bootstrap/README.md` updated; both report
  `vyn 0.7.0 (7c23ec584d0e)`.
- Win64: `stage1 == stage2 == self-link` at the SHA above; repeated fixed-point
  builds converge to the same SHA.  Linux: `stage1 == stage2 == self-link`
  (`check_repro.ps1` Win64: REPRO PASS, 91 artifacts, 46 object / 42 .vym / 3
  executable, stage 1 SHA `92122FE9…`).

### Gates

- Golden win64: **GOLDEN CHECK PASS (1196 fixtures)**, checks **14157**,
  failures **0** — no existing record changed.
- Golden linux: **GOLDEN CHECK PASS (1212 fixtures)**, checks **14341**,
  failures **0**.
- `o0_audit.ps1 -Check`: CHECK OK; coverage **57.58 %** (`logical=47871`,
  `unsafe_lines=20309`, `unverified_lines=1063`; std 45.16 %, selfhost 58.02 %).
- `o6a_abi.ps1`: PASS 87/87.  `o6a_interop.ps1`: PASS 13/13.
- `o6b_m1.ps1`: PASS constants=40 structs=11 elf=ok win64_default=ok.
- `o6b_m3.ps1`: PASS layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
  interop_lines=20.
- `audit_unsafe.ps1` over the corpus (no `-VymDir`, same conditions as the
  447 baseline): `sites=447 files=1212 failed=434 diagnostics=434 errors=0
  crashed=0 A=426 B1=31 B2=0 C1=0 C2=4` — sites unchanged; +1 input (fixture 279,
  fails to resolve `import arena` without `-VymDir`, contributes no site).  With
  `-VymDir`: `sites=482 files=1212 failed=428` (std imports resolve; C1=0, C2=4).

## A2 in 0.7.1 — L-F1 + L-F2: SysV x86-64 struct by-value ABI on Linux

Branch `0.7.1` (from `main` `c2914b2`; tag `0.7.0` = `3cb3c78` unchanged).  Iris'
L-F1 + L-F2: the Linux LLVM IR emitted struct parameters/returns as bare
`%struct.*` with no SysV classification/attributes (`abi_fixtures_linux.py` 0/30,
Itanium symbols 30/30; `U24` actually broke when linked and called from C++,
`abi_crosslink_linux.py` 28/30).

### Code

- `selfhost/codegen/emitter.vyn`, only the Linux lane (`platform_ == 1`); Win64
  MSVC IR is untouched:
  - state fields on `Emitter`: `sy_cls0_`/`sy_cls1_` (bit 0 INTEGER, bit 1 SSE),
    `sy_end0_`/`sy_end1_`, `sy_dbl0_`/`sy_dbl1_`, `sy_nf0_`/`sy_nf1_`,
    `sy_has_`, `sy_size_`, `sy_mem_`; `call_ret_*` (ABI of the call/declaration
    being emitted), `cur_ret_*` (ABI of the current function body), scratch
    stacks `cvals_`/`ctys_`/`ccap_` and cursor `cs_`; reset in `setup`.
  - SysV classification helpers: `sysv_clear`, `sysv_is_struct_value`,
    `sysv_align`, `sysv_sty`, `sysv_int_type`, `sysv_chunk_type`,
    `sysv_brace2`, `sysv_ptr_attr`, `sysv_add_leaf`, `sysv_type`,
    `sysv_struct`, `sysv_classify_struct`, `sysv_begin_ret`,
    `sysv_set_cur_ret`, `sysv_ret_type`, `sysv_alloca_buf`,
    `sysv_alloca_sty`, `sysv_spill`, `sysv_load_chunk`, `sysv_store_chunk`,
    `sysv_load_struct`, `sysv_push`, `sysv_emit_cargs`,
    `sysv_push_struct_arg`, `sysv_push_call_args`, `sysv_emit_ret_value`,
    `sysv_finish_call_ret`, `emit_sysv_fn_params(pstart, pn, named)`.
  - Rules: empty struct `E` → no parameter, return `void`
    (`struct_size(E)=1`); >16 B or unaligned/cross-chunk → `MEMORY`: param
    `ptr byval(%struct.X) align N`, return `void` + `ptr sret(%struct.X)
    align N %arg0`; direct chunks INTEGER/SSE (INTEGER wins), INTEGER width
    `i{bytes*8}` (`struct_size` when chunk 0 and size ≤ 8, else last byte
    actually used), SSE `double`/`<2 x float>`/`float`; two chunks return
    `{ t0, t1 }`.
  - Integration points: `lower_function` setup/signature/prologue (sret slot
    at `%arg0`, `ain` starts at 1 when `cur_ret_abi_ == 3`), `return`
    (`sysv_emit_ret_value`), `emit_declaration`, `emit_unresolved_decl`,
    `lower_virtual_call`, `lower_call` (constructor + normal call sites),
    `vt_it_emit_thunks`.  Call sites spill/load struct values, take a copy's
    address for `byval`, use an `sret` slot then load the struct value, and
    zero-initialise `E`; a call whose LLVM type is `void` (real `void` or
    `sret`/`E` returning `void`) emits `call void` without a result temp but
    still runs `sysv_finish_call_ret` for the struct value.  Raw-pointer
    locals (`const char*` types) sit inside `unsafe` blocks per Vyn rules.
- `selfhost/bootstrap/linux/vyn-stage0` refreshed to
  `abbb3971cd9006caeb5909b373ab9a182b75091512eef54e9ddc1b8825ba62df`
  (1 735 112 bytes): the A1 seed built a transitional A2 stage 1, that stage 1
  built the new stage 2, copied here; `selfhost/build.sh` now reproduces
  `stage1 == stage2` at that SHA.  `rt.o` stays `89D366E4…` (13 744 B).
  Win64 seed unchanged (`92122FE9…`); Win64 `build.ps1` `stage1 == stage2`
  at stage 1 SHA `5C761167505E8EE97A49D1FB3D9C9EED68A9713752A54E2121D59A7FBCA2268E`
  (27 494 912 bytes).

### Measured

- `theory/abi_fixtures_linux.py`: **30/30** rows OK, 0 red.
- `abi_crosslink_linux.py`: **30/30** rows OK, 0 red (`fails=0`).
- `abi_fixtures.py` (Win64 regression baseline): 0/30, unchanged (out of scope).
- Golden win64: 1 196 fixtures / 14 157 checks / 0 failures (unchanged).
- Golden linux: re-bless of 34 fixtures (68 records: `--llvm` + `-c`) with
  `provenance=expected:A2`; full pass **1 212 fixtures / 14 341 checks / 0
  failures** (`GOLDEN CHECK PASS`).
- `o0_audit.ps1 -Check`: CHECK OK; coverage **57.84 %** (`logical=49052`,
  `unsafe_lines=20682`, `unverified_lines=1063`; std 45.16 %, selfhost 58.28 %).
- `audit_unsafe.ps1` (corpus, no `-VymDir`): `sites=447 files=1212 failed=434
  diagnostics=434 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=4` — unchanged.
- `o6a_abi.ps1` 87/87; `o6a_interop.ps1` 13/13; `o6b_m1.ps1` PASS
  (constants=40 structs=11); `o6b_m3.ps1` PASS (62/29/61/3/17+20).
- Win64 `check_repro.ps1`: **REPRO PASS** — 91 artifacts (46 object, 42 .vym,
  3 executable), stage 1 SHA `5C761167…`, 27 494 912 bytes; stage 1 == stage 2 ==
  self-link.
## A3 in 0.7.1 — L-F4: derived destructor (D2) calls base destructors on Linux

Branch `0.7.1` (from `main` `c2914b2`; tag `0.7.0` = `3cb3c78` unchanged).
Iris' L-F4: on Linux (Itanium C++ ABI) the complete-object destructor D2 of a
derived class (`_ZN2DBD2Ev`) did not call its base's destructor
(`_ZN2DAD2Ev`), so destroying a derived object ran only the derived body;
`abi_l2_linux.py` was 20/21 (`dtor_base` got=0 want=1).  D0 and the D2/D1
vtable slots were already right.

### Code

- `selfhost/codegen/emitter.vyn`, Linux lane only (`platform_ == 1`; Win64
  IR untouched):
  - fields `cur_dtor_si_` (receiver struct index or -1) and `cur_dtor_this_`
    (receiver parameter name), reset per function and in `setup`.
  - `find_struct_dtor(si)`: scans `mu->fns` for a destructor of struct `si`
    (last name part starts with `~`, `istruct_is_special_fn`), preferring the
    body-bearing entry.
  - `emit_dtor_base_calls()`: walks the direct bases in reverse declaration
    order, loads `this` via `find_var_bid(-2)`, adjusts the pointer with
    `vt_adjust_ptr`, and emits a call to each base's D2 symbol
    (`it_dtor_kind_ = 0`).
  - `lower_function` recognises a destructor body (last name part starts with
    `~` and receiver parameter `p0` is a struct via `find_struct`); the base
    calls are hooked before every `ret void` of the body: explicit return
    (`inst.kind == 3`, `inst.a < 0`), fallthrough in `lower_block`, and the
    empty-body path in `lower_function`.
- No seed refresh: the A2 seed still reproduces `stage1 == stage2` at SHA
  `762489133CC905EB78404B13D769B1ABDF418E501ADEAA1667E171D58118D923`
  (1 739 320 bytes); `rt.o` stays `89D366E4…` (13 744 B).  Win64 seed
  unchanged (`92122FE9…`); Win64 `build.ps1` gives stage 1
  `8A13F468FA98A743011477684B19CE62CA23458CF83E0D9875A4DDE656B6FB02`
  (27 497 984 bytes), stage 1 == stage 2 == self-link.

### Measured

- `theory/abi_l2_linux.py`: **21/21** rows OK, 0 red (`dtor_base OK got=1
  want=1`; the other 19 checks unchanged).
- `abi_fixtures_linux.py` **30/30**, `abi_crosslink_linux.py` **30/30**;
  `o6a_abi.ps1` 87/87, `o6a_interop.ps1` 13/13, `o6b_m1.ps1` PASS,
  `o6b_m3.ps1` PASS.
- Golden linux: 6 fixtures `235`–`240` (`inherit_*`) re-blessed in
  `--llvm` and `-c`, plus `link/stdout.txt` of `235_inherit_virtual_dtor.vyn`
  (same 6 fixtures), with `provenance=expected:A3`; full pass **1 212
  fixtures / 14 341 checks / 0 failures** (`GOLDEN CHECK PASS`).
- Golden win64 unchanged: **1 196 fixtures / 14 157 checks / 0 failures**.
- `check_repro.ps1`: **REPRO PASS** — 91 artifacts (46 object, 42 .vym,
  3 executable), stage 1 SHA `8A13F468…`, 27 497 984 bytes; stage 1 ==
  stage 2 == self-link.
- `o0_audit.ps1 -Check`: CHECK OK; coverage **57.83 %** (`logical=49142`,
  `unsafe_lines=20724`, `unverified_lines=1063`; std 45.16 %, selfhost
  58.27 %).
- `audit_unsafe.ps1` (corpus, no `-VymDir`): `sites=447 files=1212 failed=434
  diagnostics=434 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=4` — unchanged.

## A4 in 0.7.1 — S-F2: `.vym` reader consumes method `#p`/`#r` labels

> A4b note: the names measured below were the old public name `slice<T>`;
> A4b renames it to `span<T>` (see the next section).

Branch `0.7.1` (from `main` `c2914b2`; tag `0.7.0` = `3cb3c78` unchanged).
Iris' S-F2: `slice<int32>` on Win64 failed H6.2b `type mangling is out of scope
for H6.2b` (`emitter.vyn:4464`), IR partially without `define`; Linux exited 0
but emitted duplicate `declare`s (`_ZN5sliceIiE10Ev` x2, `_ZN5sliceIiE10E2[]`
x2) so clang rejected the module (`invalid redefinition of function`).

### Root cause

Not the emitter mangling: `VymBuf::method` writes the `private:`/`protected:`
label (`#p`/`#r`) after a doubled separator in the method record line, but
`ModLine::tok()` consumes only the single separator after a token, so the extra
separator byte was read as the next token.  Every method record after an access
label was shifted: names/parameters of `slice<int32>` methods were corrupted,
which made Win64's mangler hit its unsupported-type path (H6.2b) and made Linux
emit `declare`s with broken names (`_ZN5sliceIiE10Ev`, `...E2[]`) next to the
real `define`s.

### Code

- `selfhost/parsing/module_io.vyn`:
  - `ModLine::take_method_access()` (after `more_on_line()`): if a stray
    separator byte remains and the next token is exactly `#p`/`#r` (with a
    space/tab/CR boundary), consumes it and returns 1 (private) / 2
    (protected); otherwise returns 0 without moving.
  - `read_method` calls it after reading `op`/`op_symbol` and sets
    `m.is_private`/`m.is_protected`; removed the old `more_on_line() == 2` +
    `strip_method_access` path and the dead `strip_method_access` helper.
  - Writer `VymBuf::method` untouched: the `.vym` format is unchanged.
- No seed refresh: the existing seeds still reproduce `stage1 == stage2`;
  Win64 `build.ps1`: stage 1 SHA
  `558F7C678D0A5A8CDF96BFD04B7C4DDF8C5A625F6D37452429D6D66A34A33A96`
  (27 497 984 bytes); Linux `build.sh`: stage 1 SHA
  `C6612A73B7C34BE31994EF29AD4AD7A8E4C7E51042D73978643B9D95820EF79A`
  (1 739 312 bytes).

### Measured

- Probes (`slice<int32>`, Win64 `--llvm`): exit 0, 10 method `define`s
  (`?0slice_int32_t_@...`, `?len@...`, `?n_secret@...`, `?n_guarded@...`,
  `?len_revealed@...`, non-const/const `?operator[]@...`, `?subslice@...`),
  plus `takes`/`makes`/`slen`/`sub`; clang `-c` exit 0; 0 `declare` slice.
- Linux `--llvm`: exit 0, 10 Itanium `define`s (`_ZN5sliceIiEC2Ev`,
  `_ZN5sliceIiEC2EPim`, `_ZN5sliceIiEC2ES0_`, `_ZN5sliceIiE3lenEv`,
  `...E8n_secretEv`, `...E9n_guardedEv`, `...E12len_revealedEv`,
  `_ZN5sliceIiEixEm`, `_ZNK5sliceIiEixEm`, `_ZN5sliceIiE8subsliceEmm`),
  0 duplicate `declare`; clang `-c` exit 0; `clang++ -O2 -x ir -S` asm:
  `takes` reads len in `%rsi`, `makes` returns `%rax`/`%rdx`, `slen`
  returns `%rsi` — `slice<int32>` is usable directly from asm, no `slicep`
  mirror needed.
- `theory/std8_layout.py --expect fixed` (run from `theory/`): 110/123 (13
  red: 10 Linux-ABI rows changed by A2 + 3 `sf2:*` rows; the 3 `sf2:*` now
  show the fixed behaviour: Win exit 0 + defines, Linux 0 duplicate declare,
  clang accepts; Iris needs a `fixed` mode for `sf2:*`).
- Golden win64: 1 196 fixtures / 14 157 checks / 0 failures (unchanged).
- Golden linux: 1 212 fixtures / 14 341 checks / 0 failures (unchanged,
  `GOLDEN_EXIT=0`; the 4 expected segfaults stay; `e_72`/`e_73` still report
  `module 'slice' not found`).
- `theory/abi_fixtures_linux.py` 30/30, `abi_crosslink_linux.py` 30/30,
  `abi_l2_linux.py` 21/21; `abi_fixtures.py` (Win64 baseline) 0/30 unchanged.
- `o6a_abi.ps1` 87/87; `o6a_interop.ps1` 13/13; `o6b_m1.ps1` PASS;
  `o6b_m3.ps1` PASS.
- `o0_audit.ps1 -Check`: CHECK OK; coverage **57.82 %** (`logical=49150`,
  `unsafe_lines=20732`, `unverified_lines=1063`; std 45.16 %, selfhost
  58.26 %).
- `audit_unsafe.ps1` (corpus, no `-VymDir`): `sites=447 files=1212 failed=434
  diagnostics=434 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=4` — unchanged
  (identical with A3 and A4 drivers). `-MirAfterHir -AllowEmpty`: `sites=35
  files=1212 ... C1=35` — unchanged.
- `check_repro.ps1`: **REPRO PASS** — 91 artifacts (46 object, 42 .vym,
  3 executable), stage 1 SHA `558F7C67...`, 27 497 984 bytes; stage 1 ==
  stage 2 == self-link.

## A4b in 0.7.1 — rename `slice<T>` to `span<T>`

Branch `0.7.1` (from `main` `c2914b2`; tag `0.7.0` = `3cb3c78` unchanged).
The `{ptr, len}` view type is renamed from `slice<T>` to `span<T>` so it
matches C++20 `std::span<T>` (C++ `std::slice` is a <valarray> index
descriptor).  No `slice` alias is kept.

### Code

- `git mv std/slice.vyn std/span.vyn`: `export module span;`, comment
  `vyn::span<T>` / "A span holds ...", `struct span`, constructors `span()`,
  `span(T*, uint64)`, copy `span(span<T>)`, panic texts "span index out of
  range" / "span subslice range out of range", return `span<T> subslice(...)`
  and `return span<T>(subPtr, subLen)`.  Method name `subslice` is kept so
  Iris' probe changes minimally.  No alias `slice`.
- Fixtures `e_72_private_method_imported.vyn` and
  `e_73_private_method_imported_member.vyn`: `import slice;` → `import span;`,
  `slice<int32>` → `span<int32>`, comments updated.
- Docs: `docs/Standard_Modules/Slice.md` → `Span.md` (title/type/module names),
  `docs/Standard_Modules/Vector.md` section 8, `examples/test_d3_slice.vyn` →
  `test_d3_span.vyn` (type/module/function names, `subslice` kept).
- Tooling: `selfhost/update_golden.sh` and `update_golden.ps1` accept
  provenance reasons `A<n>[a-z]` (so `A4b` is valid).
- `std/` has no `slice` module/type left (`git ls-files std` has `std/span.vyn`,
  no `std/slice.vyn`).  Old ignored `std/slice.obj` was removed.  `std/span.vyn`
  was compiled in a temp directory so no `.vym`/`.obj` was written into `std/`.

### Measured

- Temp compile of `std/span.vyn`: Win64 `.vym` 545 B + `.obj` 306 B, Linux
  `.vym` 545 B + `.obj` 488 B, both exit 0.
- Win64 probe `span<int32>` (`--llvm`): exit 0; 10 MSVC method `define`s
  (`?0span_int32_t_@...`, `?len@...`, `?n_secret@...`, `?n_guarded@...`,
  `?len_revealed@...`, non-const/const `?operator[]@...`, `?subslice@...`)
  plus `takes`/`makes`/`slen`/`sub`; 0 `declare` span; `clang -c` exit 0.
- Linux probe `span<int32>` (`--llvm`): exit 0; 10 Itanium `define`s
  (`_ZN4spanIiEC2Ev`, `_ZN4spanIiEC2EPim`, `_ZN4spanIiEC2ES0_`,
  `_ZN4spanIiE3lenEv`, `...E8n_secretEv`, `...E9n_guardedEv`,
  `...E12len_revealedEv`, `_ZN4spanIiEixEm`, `_ZNK4spanIiEixEm`,
  `_ZN4spanIiE8subsliceEmm`); 0 `declare` span; `clang -c` exit 0; asm
  `-O2`: `takes` reads len in `%rsi`, `makes` returns `%rax`/`%rdx`,
  `slen` returns `%rsi` → `span<int32>` is usable directly from asm, no
  mirror needed.
- Golden win64: 1 196 fixtures / 14 157 checks / 0 failures (unchanged).
- Golden linux: 1 212 fixtures / 14 341 checks / 0 failures; re-blessed 16
  records for `e_72`/`e_73` (`manifest.txt` provenance `expected:A4b`,
  `updated_reason=A4b`); both fixtures now report `module 'span' not found`.
- `theory/std8_layout.py --expect fixed` (run from `theory/` with a temp copy
  of `std/` as `IRIS_VYN_STD`): exit 2 — it stops building the 10 std modules
  because its `MODULES` still lists `slice` (now `std/span.vyn`).  Iris needs
  `MODULES` `slice`→`span`, the probe switched to `span<int32>`, and a
  `fixed` mode for `sf2:*` (not edited from this repo — handover note).  The
  ABI gates remain unchanged.
- `o0_audit.ps1 -Check`: CHECK OK; coverage **57.82 %** (`logical=49150`,
  `unsafe_lines=20732`, `unverified_lines=1063`; std 45.16 %, selfhost
  58.26 %) — unchanged.
- `audit_unsafe.ps1` (corpus): `sites=447 files=1212 failed=434
  diagnostics=434 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=4`;
  `-MirAfterHir -AllowEmpty`: `sites=35 C1=35`, unchanged.
- Iris ABI gates: `abi_fixtures_linux.py` 30/30, `abi_crosslink_linux.py`
  30/30, `abi_l2_linux.py` 21/21, `abi_fixtures.py` 0/30 baseline;
  `o6a_abi` 87/87, `o6a_interop` 13/13, `o6b_m1`/`o6b_m3` PASS.
- Seed/compiler unchanged: `check_repro.ps1` REPRO PASS — 91 artifacts, stage 1
  Win64 `C817AB32...` (27 497 984 B); `build.sh --self-link --git-hash
  b6d238ab6689` PASS (stage1 == stage2 == self-link), Linux stage 1
  `AB9CE28F...` (1 739 312 B).  These hashes differ from A4's
  `558F7C67...`/`C6612A73...` because A4's build was stamped `-GitHash
  e2b4fe7` while this build stamps HEAD `b6d238a`; `rt.obj`/`rt.o` unchanged.

## I4 in 0.7.1 — pin three holes (no compiler change)

Branch `0.7.1`.  I4 records the three holes left after I3b/A4b as named
limits with fixtures; it does not change the compiler, codegen, seed or
runtime.

### Decisions

- **Nested mutable borrow through a different binding stays rejected**
  (`spec/ownership.md` §7.5.1).  O2 replaced the `has_mutable` boolean with
  the counter `mutable_depth` (`mir_builder.vyn:48`), but B1 at each
  binding still compares `> 0` (`:1412`): `int32& a = x; { int32& b = x; }`
  is refused with `cannot create a second mutable reference to 'x'`.
  `mutable_depth` only reaches 2 through an O5 reborrow
  (`reborrow_into:1728`, `mutable_depth = mut + 1` at `:1764`), which is
  the same exclusive borrow and is accepted.  Fixture
  `mir/lifetime/i4_nested_mutable_pin.vyn` pins both.  Real borrow graph
  is `I9` (0.7.5; see the I9 section below).
- **`check_store` keeps its `unsafe` guard on purpose**
  (`spec/ownership.md` §7.1).  `mir_builder.vyn:2476` (guard `:2477`) is
  bypassed inside `unsafe`.  The only reachable shape is the interpreter's
  out-parameter store `mir/interpreter.vyn:348-350` (`lenptr.p = &dec_len;`
  inside `unsafe`); removing the guard would reject the runtime itself,
  while `check_store` is dead by construction for any program that reaches
  MIR (`mir_builder.vyn:2469-2476`).  Kept; not made reachable in 0.7.1;
  `I9` reconsiders.
- **C2 stays a named debt** (`spec/ownership.md` §7.5.2): `unsafe` still
  turns off the fixed-array bounds check (`codegen/emitter.vyn:1276`,
  guard `:1278`, call `:5017`).  Fixture `codegen/i4_c2_bounds_pin.vyn`:
  `safe_read` has `icmp uge` + `__vyn_panic` for every index, while
  `unsafe_write` (array store inside `unsafe`) has none.  The driver
  links it and the binary exits 0 (`safe_read(1) - 20 = 0`).  Fix in
  `I10` (0.7.5).

### Fixtures / golden

- New fixtures: `selfhost/corpus/mir/lifetime/i4_nested_mutable_pin.vyn`,
  `selfhost/corpus/codegen/i4_c2_bounds_pin.vyn`.
- Golden win64: `records: +23`, `corpus.txt: +2 fixture(s)`,
  `manifest.txt: provenance -> expected:I4`, `updated_reason=I4`; diff only
  adds records (no old record edited).
- Golden linux: same `+23` records added, `GOLDEN UPDATED (2 fixture(s), I4)`.
- Diagnostic measured directly on the nested fixture:
  `i4_nested_mutable_pin.vyn:12:9: error: cannot create a second mutable
  reference to 'x' — only one mutable borrow at a time`.

### Measured

- Golden win64: **1 198 fixtures / 14 182 checks / 0 failures**
  (`CHECK_GOLDEN_EXIT=0`).
- Golden linux: **1 214 fixtures / 14 366 checks / 0 failures**
  (`GOLDEN_EXIT=0`; 4 expected link segfaults unchanged).
- `audit_unsafe.ps1` (corpus): `sites=448 files=1214 failed=435
  diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=5` (C2 went
  4 -> 5 from the new `unsafe_write` fixture; all other classes unchanged).
- `audit_unsafe.ps1 -MirAfterHir -AllowEmpty`: `sites=35 files=1214
  failed=435 diagnostics=435 errors=0 crashed=0 A=0 B1=0 B2=0 C1=35 C2=0`
  (unchanged count).
- `o0_audit.ps1 -Check`: CHECK OK; coverage **57.82 %** (`logical=49150`,
  `unsafe_lines=20732`, `unverified_lines=1063`; std 45.16 %, selfhost
  58.26 %) — unchanged.
- Seed/compiler/`rt.*` unchanged (Win64 `92122FE9...`, Linux
  `abbb3971...`; `rt.obj` `DAFD7D23...` 11 743 B, `rt.o` `89D366E4...`
  13 744 B); no rebuild/repro run needed.

## I5 in 0.7.1 — std ↔ docs map (docs only)

Documentation and notes only; no module, API, compiler, seed or runtime change.

### Decisions

- **`alloc` and `arena` are user-facing** -> new pages
  `docs/Standard_Modules/Alloc.md` and `docs/Standard_Modules/Arena.md`
  (method tables taken from `std/alloc.vyn` and `std/arena.vyn`; the examples
  use the real short import `import alloc;` / `import arena;`).
- **`rt` and `start` are internal runtime** -> no page; documented as such in
  the new `std/README.md` map.  `std/rt.vyn` is the Vyn port of
  `lib/vynrt.c` (`__vyn_*` symbols; built to `rt.obj`/`rt.o`), and
  `std/start.vyn` provides the C `main()` forwarding to `vyn_main()`.
  Declaring them internal avoids turning them into a public API promise.
- **`std/README.md`** carries the 14-module table: 12 modules covered by 11
  pages (9 existing + Alloc + Arena; `hash_map` and `hash_set` share
  `HashMap_HashSet.md`), `rt`/`start` internal notes.  It also warns that
  the import spelling is `import span;`, not `import vyn.span;` (the
  `vyn.` prefix is not a module path in this parser).

### Ownership pages

- `docs/Ownership/Unsafe_and_Casts.md` section 1 now links to
  `Unsafe_vs_Unverified.md` in one sentence.
- `docs/Ownership/Unsafe_vs_Unverified.md` links back to
  `Unsafe_and_Casts.md` (section 10, also a Markdown link) and to
  `std/README.md`, so the two pages link in both directions.
- `Unsafe_vs_Unverified.md`:
  - status header notes 0.7.1 shipped gates: golden Win64 1 198 fixtures /
    14 182 checks / 0 failures, Linux 1 214 / 14 366 / 0; audit corpus
    `sites=448` (`A=426`, `B1=31`, `B2=0`, `C1=0`, `C2=5`), MIR-after-HIR
    `sites=35` (`C1=35`); the three I4 pinned limits.
  - section 4 heading/body: provenance note is **after 0.7.1** (0.7.2 / I8),
    not in 0.7.0 or 0.7.1.
  - section 9 table split into Version / Status / What you get: 0.7.0
    shipped; 0.7.1 shipped (I3b `C1` breaking, A1–A4b + I4, `unverified fn`
    I7 not shipped and not committed); 0.7.2 planned; later 0.7.x planned;
    0.8 planned; shipped gate numbers repeated below the table.
  - section 10: `check_store` (guard `:2477`, I4 kept on purpose for
    `mir/interpreter.vyn:348-350`, dead by construction), Markdown links to
    `Unsafe_and_Casts.md` and `std/README.md`.
- `docs/Standard_Modules/Expected.md` section 5b clarifies that the
  provenance note for values through `unverified { }` is 0.7.2 / I8, not
  0.7.1 (the shipped `discard` provenance side-table is 0.7.0 and unchanged).
- `spec/ownership.md` O5 checklist: `std/slice` -> `std/span` (noting the
  old name predates A4b).

### Measured / gates

- No build gate needed (docs/README only; `std/*.vyn` untouched).
- Checklist by inspection: 14/14 modules have a page or internal note;
  both ownership pages link each other; no page promises provenance notes
  in 0.7.1; `git diff --check` clean for the touched docs (no trailing
  whitespace added).
- Seed/compiler/`rt.*` unchanged (`std/rt.vyn` and `std/start.vyn` were not
  edited on purpose).

## L1 in 0.7.1 — run the 56-fixture Loki pack

Evaluation only: the frozen pack at `D:/project/vyn/fixtures/proposed-upstream/`
was not modified, and no fixture was copied into `selfhost/corpus/`. Full
per-fixture table and reason groups: `selfhost/L1_LOKI_RESULTS.md`.

### Inputs and method

- `FREEZE.sha256` verified in WSL: **58/58 OK** (56 fixtures + manifest +
  README). Pack: 56 fixtures / 28 delta IDs; 28 `ok` (24 checker, 3 runtime,
  1 lowering) and 28 `reject` (24 checker, 3 runtime, 1 lowering).
- Copied the pack into the workspace temp directory; ran the 0.7.1 stage1
  Win64 driver (`--mir`, then `--llvm` and `-c -o <temp>.obj` when accepted)
  with `-I <temp copy> -I <std copy with span>`.
- `--run` was tried on four accepted fixtures; all report
  `VynInterpret v0.2: function 'main' not found`, because none of the fixtures
  defines `main` (the Loki README already notes a runtime harness needs an
  entry point).

### Result

- **56/56 fixtures produced a result; 0 crashes, 0 timeouts, 0 harness
  errors.** All exits were 0 or 1. Measured re-run: **2 238 ms total**
  (average 40.0 ms/fixture, max 140 ms; driver stage1 Win64 SHA-256
  `558F7C67…`, started 2026-12-27 13:06:31 +07:00); includes `--mir` plus
  `--llvm`/`-c` for the 6 accepted fixtures, excludes `--run`. Result fields
  were identical to the first run.
- **Accepted: 6** — `D-M1-2_ok`, `D-M3-5_ok`, `D-M5-3_ok` (expected ok) and
  `D-M2-1_bad`, `D-M3-5_bad`, `D-M5-3_bad` (expected reject). All six exit 0
  for `--mir`, `--llvm` and `-c`, and produce an object.
- **Rejected: 50** — every reject is a 0.7.1 diagnostic. No Loki `Lxxxx`
  code, `LOKI-TRAP` message or `UnsupportedFeature` lowering error exists
  in 0.7.1, so a rejection is a 0.7.1 result, not a pass on the fixture's
  expected error code.
- Breakdown: ok 28 -> 3 accepted / 25 rejected (checker 2/22, runtime 1/2,
  lowering 0/1); reject 28 -> 3 accepted / 25 rejected (checker 2/22,
  runtime 1/2, lowering 0/1).

### Findings to carry back to Loki

- `D-M2-1_bad` (checker, `L0101`): accepted — missing checker rejection on
  0.7.1.
- `D-M3-5_bad` (checker, `L0140`): accepted — `unverified { return x; }`
  still suppresses the dangling-reference rejection on 0.7.1.
- `D-M5-3_bad` (runtime, `L0190`): accepted and compiled; the runtime
  trap cannot be observed because the fixture has no `main` and 0.7.1 has no
  `L0190` runtime abort.
- Rejection groups (50): `undeclared identifier 'make'` 19; `expected ',' in
  attribute argument list` 9; `binding a reference to a temporary value
  (dangling reference)` 5; `expected field or method declaration in struct
  body` 4; `undeclared identifier 'use'` 3; `undeclared identifier 'v8'` 2;
  unknown attribute `vyn::outlives` 2; `expected ';' after expression` 2; and
  one each for return-local reference, unknown attribute `vyn::requires`,
  `unknown_fn`, and `expected field or method name`.

### Gates / unchanged

- No compiler, std, seed, golden or `rt.*` change; no build gate needed.
- Frozen Loki pack untouched; all copies/objects stayed under the temp
  directory.
- Report committed as `selfhost/L1_LOKI_RESULTS.md`; `PLAN.md` and
  `CHANGELOG.md` updated for L1.

## I6 in 0.7.1 — release 0.7.1

- **Version bump**: `selfhost/app/buildinfo.vyn:19` → `"0.7.1"`; `selfhost/build.ps1:52`
  default `-Version = "0.7.1"` (comments `:23`/`:40`); `selfhost/build.sh:71`
  `version="0.7.1"` (help `:56`); `selfhost/bootstrap/README.md:133`.  Driver reports
  `vyn 0.7.1 (46ea1107a9c5)`.
- **Docs**: `CHANGELOG.md` section 0.7.1 (release 2026-12-27, breaking old→new + migrate
  for I3b/C1, A1, A2, A3, A4, A4b, release gate numbers); `README.md` (golden 1 198/14 182
  Win64, 1 214/14 366 Linux; 0.7.1 hand-off; status and 0.7.2+ roadmap);
  `docs/Interoperability/Cpp_Interoperability.md` (0.7.1 still not C++-compatible);
  `PLAN.md` (status, §3–§9).
- **Gates run on the 0.7.1 working tree (HEAD `46ea110`, GitHash `46ea1107a9c5`)**:
  - G1 Win64: `pwsh -NoProfile -File selfhost/build.ps1 -SelfLink -Golden` **PASS**;
    stage1 == stage2 == self-link SHA-256
    `945516B954C5F4993113E5008096D92D191B9B2E31EF27B009B8E83C2A922A70`, 27 497 984 B;
    golden **1 198 fixtures / 14 182 checks / 0 failures**; `BOOTSTRAP PASS`.
  - G1b Linux (WSL Debian): `selfhost/build.sh --temp-root /tmp/i6_g1b --self-link --golden`
    **PASS**; stage1 == stage2 == self-link SHA-256
    `F579A399CBB51031A82D2B5F8778195CA9AE3D9AC7652A0531377389AED29A94`, 1 739 312 B;
    golden **1 214 fixtures / 14 366 checks / 0 failures** (same 4 expected link segfaults);
    `BOOTSTRAP PASS`.
  - G2 repro: `check_repro.ps1` **REPRO PASS** — 91 artifacts (46 object, 42 `.vym`,
    3 executable), stage 1 SHA `945516B9…`, 27 497 984 B.
  - G3: `o0_audit.ps1 -Check` **CHECK OK**; coverage **57.82%** (`logical=49150`,
    `unsafe_lines=20732`, `unverified_lines=1063`; std 45.16%, selfhost 58.26%);
    negative corpus `listed=12 accepted=6 rejected=6 rejected-wrong=0`.
  - G4: `o6a_abi.ps1` PASS **87/87** `mismatches=0`; `o6a_interop.ps1` PASS **13/13**.
  - G4b: `o6b_m1.ps1` PASS `constants=40 structs=11 triple=x86_64-unknown-linux-gnu
    elf=ok win64_default=ok`; `o6b_m3.ps1` PASS `layout_constants=62 structs=29 globals=61
    thunks=3 mangle=17 interop_lines=20`.
  - G5: Iris `std8_layout.py --expect bug` and `--expect fixed` exit 2 at the module build
    step (Iris still has `MODULES` `slice`; read-only, hand-off).  G5b:
    `abi_fixtures_linux.py` **30/30**, `abi_crosslink_linux.py` **30/30**,
    `abi_l2_linux.py` **21/21**.  G5c: `abi_fixtures.py` **0/30** (known baseline).
  - G6: `audit_unsafe.ps1` corpus (no `-VymDir`): `sites=448 files=1214 failed=435
    diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=5`; `-MirAfterHir
    -AllowEmpty`: `sites=35 files=1214 failed=435 diagnostics=435 errors=0 crashed=0 A=0
    B1=0 B2=0 C1=35 C2=0`.
  - G7: L1 56/56, 0 crash; recheck with the 0.7.1 release driver (SHA `945516B9…`) gives the
    same classification and the same 6 accepted; timing **1 554 ms** total / 27.8 ms avg /
    98 ms max.  `selfhost/L1_LOKI_RESULTS.md` keeps its first measurement (driver SHA
    `558F7C67…`, 2 238 ms / 40.0 ms avg / 140 ms max).
  - G10: outside 0.7.1 (`X1` at 0.7.11); comparison table rows remain `chưa đo`.
- **Unchanged**: no compiler source, std, seed, golden, `rt.*`, corpus or frozen Loki pack
  change in I6; no new golden records.
- **Release**: annotated tag `0.7.1` on the release commit (local only; not pushed).
## P1 in 0.7.2 — LLVM `default<O2>` codegen optimisation

Implementation: `selfhost/codegen/codegen.vyn` adds `LlvmC.run_passes` calling
`LLVMRunPasses` with `default<O2>` inside `ObjEmit.emit_text_for` (after
target data layout, before `LLVMTargetMachineEmitToFile`; a pass error returns
exit code 7). `selfhost/codegen/emitter.vyn` promotes variadic arguments after
the fixed parameters (C default argument promotions): `i1` -> `i32` zext,
`i8`/`i16` -> `i32` zext/sext (unsigned), `float` -> `double` fpext.
A narrow pipeline (`function(mem2reg,loop-mssa(licm),loop-unroll,instcombine,gvn)`)
was tested and rejected: slower and unstable on the fixture-42 UB case under
`llc -O2`; `default<O2>` gives parity with `native_cpp`.
Build/link harness changes: `llvm-config --libs x86 passes` in
`build.ps1`, `build.sh`, `bootstrap_smoke.ps1`, `build_smoke.ps1`,
`build_object_smoke.ps1`, `build_link_smoke.ps1` and
`Linker.collect_self_link` (both branches). `update_golden.ps1/.sh` accept
reason `P[0-9]+[a-z]?` and `-CorpusOnly`/`--corpus-only` for scoped
re-blessing. No parser/HIR/ABI/layout change.

### Gates and golden

- **Win64 toolchain**: clang/LLVM/opt/llc 21.1.6, MSVC Incremental Linker
  14.51.36248.0. Stage 1 driver
  `D:\AppData\Local\Temp\opencode\p1build7\h95_bootstrap_20261227_165545_909_18984\stage1\vyn_selfhost.exe`
  SHA-256 `B9C4FAAAD643CE68A35682C98240D8136A883A377A01C6188E4D4E4C800736B2`,
  38 891 008 B; `rt.obj` `39E1BF8D0983DD6BC925D6DEFE136A41F60234E5A7FF28A9DDAE66DA70F9391D`,
  11 411 B.
- **Win64 gate**:
  `pwsh -NoProfile -File selfhost/build.ps1 -TempRoot D:\AppData\Local\Temp\opencode\p1build7 -SelfLink -Golden`
  **PASS**: stage1 == stage2 == self-link `B9C4FAAA…`; golden **1 198 fixture
  / 14 182 check / 0 lỗi**; `BOOTSTRAP PASS`.
- **Win64 re-bless** (`provenance=expected:P1`, 723 fixtures marked):
  `compile/objects.tsv` 723 records; `dump/llvm.txt` for
  `199_operator_binary` and `226_structured_binding_mixed` (`compile/c.txt`
  unchanged); `link` for
  `41_struct_arrow_nullptr`, `42_struct_arrow_read`,
  `43_struct_arrow_nested`, `172_ptr_arith`. Manifest runtime/updated fields
  updated (`updated_reason=P1`).
- **Win64 seed**: `selfhost/bootstrap/vyn-stage0.exe` refreshed from stage 1
  (`B9C4FAAA…`, 38 891 008 B); `vyn-stage0.sha256` updated. Seed reports
  `vyn 0.7.1 (4f62847a2931)`.
- **Win64 repro**: `pwsh -NoProfile -File selfhost/check_repro.ps1 -TempRoot D:\AppData\Local\Temp\opencode\p1repro -Keep`
  **REPRO PASS** — 91 artifacts (46 object, 42 `.vym`, 3 executable); stage 1
  SHA-256 `B9C4FAAA…`, 38 891 008 B.
- **Linux toolchain (WSL Debian)**: clang/LLVM 21.1.8, glibc 2.36-9+deb12u14.
  Stage 1 driver
  `/tmp/p1_build4/h97_bootstrap_wbpNyh/stage1/vyn_selfhost` SHA-256
  `08711BB0E5D6AFA902F958F98919BB642F7AC4C6A830078EBA84C4D39725F130`,
  1 367 128 B; `rt.o` `1674ba5bd9f67718be61d5a2da4145d268b73adc98fa183d935989b795fc4ef2`,
  12 368 B.
- **Linux gate**: `bash selfhost/build.sh --temp-root /tmp/p1_gate_final
  --self-link --golden` **PASS**: stage1 == stage2 == self-link
  `08711BB0…`; golden **1 214 fixture / 14 366 check / 0 lỗi**;
  `BOOTSTRAP PASS`. (The earlier combined `--golden` run exposed the four
  Linux records below before re-bless.)
- **Linux re-bless** (`provenance=expected:P1`, 767 fixtures marked):
  `compile/objects.tsv` 767 records; `dump/llvm.txt` for
  `199`/`226` (`compile/c.txt` unchanged); `link` for `41/42/43/172`, plus `165_printf_multi` and
  `226_structured_binding_mixed` (`stdout`), `168_ptr_arg` and
  `171_variadic_zero` (`diag`). Manifest runtime/updated fields updated
  (`updated_reason=P1`).
- **Linux seed**: `selfhost/bootstrap/linux/vyn-stage0` refreshed from stage 1
  (`08711bb0…`, 1 367 128 B); `vyn-stage0.sha256` updated; seed reports
  `vyn 0.7.1 (4f62847a2931)`.
- **Behaviour old -> new** (full text in `CHANGELOG.md` 0.7.2):
  Linux `165` `3 hi 0.000000` -> `3 hi 1.500000`; Linux `226`
  `7 0.00 1` -> `7 2.50 1`; Win64 `41/42/43` exit
  `-1073741819` -> `-2147483645` and Linux `139` -> `176` (UB trap);
  Win64/Linux `172` exit `-1073741819`/`139` -> `0`; Linux `168/171`
  linker diagnostic offsets changed. No source syntax/diagnostic change.
- **Deviation from PLAN §6**: "không re-bless golden hành vi" could not be kept
  for the UB/vararg/linker-offset records above; all were re-blessed with
  `expected:P1` and documented old -> new.

### Benchmark (P1 before/after, Win64)

Method: `D:\AppData\Local\Temp\opencode\p1bench_all.py`, 7 interleaved
rounds (high priority), N=100 000 000 per workload, all checksums matched
(`12750000000` for native_host/native_cpp, `12326261514825405568` for
host_to_cpp/cpp_to_host). Compiler/linker: clang 21.1.6 target
x86_64-pc-windows-msvc, `-O2 -std=c++17`, MSVC linker 14.51.36248.0; driver
stage 1 `B9C4FAAA…`, `rt.obj` `39E1BF8D…`. P1 executables:
`bench_vyn_p1.exe` `6C28BC28AE06D9DDF1F22C7C2A3C5D298F318386BC0FFAE6BF64D33102D5F75B`
(215 040 B); `bench_vcpp_p1.exe`
`5E30DFFCBA39F398A6AD3B28555820FAEBC5310A2DA0D6E5211A8FCFC69683A1`
(215 552 B). Median ms (min–max in parentheses):

| Arm | native_host | native_cpp | host_to_cpp | cpp_to_host | startup |
|---|---:|---:|---:|---:|---:|
| Vyn `extern "C"` 0.7.1 | 174,80 (171,37–177,30) | 94,43 (93,92–96,98) | 150,54 (146,03–155,19) | 55,07 (52,74–56,85) | 14,87 |
| Vyn `extern "C"` P1 | **95,61** (94,17–96,78) | 95,63 (94,44–96,11) | **49,47** (46,50–50,33) | **49,01** (46,30–49,97) | 14,89 |
| Vyn C++ ABI (vtable) 0.7.1 | 174,52 (169,95–175,46) | 94,70 (93,59–98,20) | 177,75 (173,34–182,68) | 111,32 (108,23–113,42) | 15,22 |
| Vyn C++ ABI (vtable) P1 | **95,79** (93,76–97,35) | 95,25 (94,34–96,24) | **103,82** (95,83–109,47) | **102,80** (96,27–104,94) | 16,27 |
| C++ thuần vtable baseline | 94,70 (94,36–95,73) | 94,92 (94,52–96,59) | 104,14 (100,53–106,50) | 102,74 (99,17–107,54) | 16,23 |

Ratios (median of per-round ratios): P1 `extern "C"` native_host/native_cpp
**1,0057** (target ≤ ~1,25); host_to_cpp/native_cpp **0,5182** (target ≤ ~1,3);
Vyn C++ ABI P1 cpp_to_host / C++ pure vtable **0,9759** (target ≤ ~1,05).
Before -> after: `native_host` 174,80 -> 95,61 ms (1,83× nhanh hơn);
`extern "C"` `host_to_cpp` 150,54 -> 49,47 ms (3,04×); Vyn C++ ABI
`cpp_to_host` 111,32 -> 102,80 ms (tỉ lệ so C++ vtable 1,076 -> 0,976).
Full JSON (all 8 arms, per-round runs and SHA-256) is in the scratch temp
`D:\AppData\Local\Temp\opencode\p1bench_final\all_final.json`; X1 will
publish the re-measured table in `docs/BENCHMARKS.md`.

## I11 in 0.7.2 — source-level C++ ABI and two-way C++ binding

Implementation (on top of `3e6a52e`):

- `selfhost/codegen/emitter.vyn`: standard MSVC mangling (name/type backref
  tables, template-id and template-scope components, free `?f@@YA...`, member
  access/virtual `Q/A/I` and `U/E/M`, `QEAA`/`QEBA` const, ctor/dtor
  `??0Name@@QEAA@...@Z` / `??1Name@@...`, pointer-to-struct `PEAV`/`PEAU`,
  hidden-return `?A`). Win64 aggregate by-value now uses the aggregate
  classifier with platform-0 branches: 1/2/4/8-byte structs in an integer
  register (including structs with float/double fields), larger returns via
  hidden `ptr sret`, larger parameters as a plain `ptr`, and polymorphic or
  ctor/dtor classes returned via hidden `ptr sret` at any size. Linux Itanium
  keeps its sysv path and adds `C1`/`D1` aliases to the emitted `C2`/`D2`
  bodies (`emit_itanium_ctor_dtor_aliases`, alias signature without
  `sret/byval/align` through `emit_sysv_fn_param_types`) and `D0`
  declarations for imported virtual destructors
  (`emit_itanium_virtual_dtor_decls`).
- `selfhost/parsing/parser.vyn`: `parse_extern_cpp` accepts a block or a
  single declaration after `extern "C++"` (struct/class/enum/using/free
  function/member/ctor/dtor; `;` declaration only becomes an LLVM `declare`).
  Invalid `extern` now reports `expected 'C' or 'C++' after 'extern'`.
- `selfhost/hir/hir.vyn`, `hir_builder.vyn`: `HFunction.sym_name` (a free
  function imported as `module::name` mangles as `name`), `HStruct.is_class`;
  pool sizes HFunction 184 -> 192, HStruct 72 -> 80.
- `selfhost/mir/mir.vyn`, `mir_builder.vyn`: `MFunction.sym_name`,
  `is_private`, `is_protected`, `MStruct.is_class`; MFunction 176 -> 200,
  MStruct 88 -> 96; `mir/selfedgeprobe.vyn` updated to 200.
- `selfhost/parsing/module_io.vyn` and `selfhost/app/pipeline.vyn`:
  `ModMethod.is_virtual`/`is_override`/`is_pure_virtual` (record 136 -> 160,
  suffix `#v`/`#o`/`#u` written before `#c`/`#n`, reader strips them and
  older records keep their byte layout); `merge_unit` restores the flags.
- Docs: `docs/Interoperability/Cpp_Interoperability.md` rewritten for the
  0.7.2 state; `spec/deferred.md` §2.3 records I11.
- Official fixture: `selfhost/abi/i11_binding_vyn.vyn`,
  `i11_binding_cpp.cpp`, `i11_binding_expected.txt`, driven by
  `selfhost/i11_binding.ps1`.

Deviation from PLAN §6: automatic C++ header parsing (`import cpp`) and the
`cpp::` namespace are not implemented; source-level binding uses explicit
`extern "C++"` declarations (no mirror C++ file for Vyn and no hand-written
thunk). `I1d-11` was already fixed by O6a (see `spec/deferred.md` §2.3).
`S11`, `union`, const overloads and virtual bases remain out of scope.

### Toolchains

- **Win64**: clang/LLVM/opt/llc 21.1.6; MSVC `cl.exe` 19.51.36248 x64 and
  `link.exe` 14.51.36248.0. Stage 1 driver
  `D:\AppData\Local\Temp\opencode\i11_fp1\h95_bootstrap_20261227_231827_111_8332\stage1\vyn_selfhost.exe`
  SHA-256 `B353B293ED19A0CC7AF546012B3A9B889146CA85F404CA8817F1D0730F2E01BE`,
  38 928 896 B; `rt.obj`
  `39E1BF8D0983DD6BC925D6DEFE136A41F60234E5A7FF28A9DDAE66DA70F9391D`,
  11 411 B.
- **Linux (WSL Debian)**: clang 21.1.8, g++ 12.2.0, glibc 2.36-9+deb12u14.
  Stage 1 driver
  `/mnt/d/AppData/Local/Temp/opencode/i11_fp_linux2/h97_bootstrap_W91KKY/stage1/vyn_selfhost`
  SHA-256
  `43716671cb687cabb14d0a14ff52822633b034b5a7c33c56e2d90c6ccd38d4d3`,
  1 393 032 B; `rt.o`
  `1674ba5bd9f67718be61d5a2da4145d268b73adc98fa183d935989b795fc4ef2`,
  12 368 B.

### Fixed point and seed

- **Win64**: `build.ps1 -Stage0 <previous P1 seed B9C4FAAA...> -SelfLink`
  PASS: stage1 == stage2 == self-link `B353B293...` (38 928 896 B).
- **Linux**: the first bootstrap from the P1 seed differed only in
  `OBJ interpreter`; using that I11 stage 1 as `--stage0` rebuilt itself:
  stage1 == stage2 == self-link `43716671...` (1 393 032 B).
- **Seed** refreshed from stage 1: Win64
  `selfhost/bootstrap/vyn-stage0.exe` = `B353B293...` (38 928 896 B),
  Linux `selfhost/bootstrap/linux/vyn-stage0` = `43716671...`
  (1 393 032 B); both `.sha256` and `selfhost/bootstrap/README.md` updated.
  Both seeds report `vyn 0.7.1 (3e6a52ef4a07)`.

### Gates

- `selfhost/i11_binding.ps1` **PASS** on `win64-clang++`, `win64-msvc`
  (`cl.exe` + `link.exe`), `linux-clang++`, `linux-g++`: stdout matches
  `i11_binding_expected.txt` (7 lines ending `binding: PASS`), and
  `llvm-nm` checks both directions of the mangled symbols
  (`?host_step@@YA_K_K@Z` on Win64, `_Z9host_stepm` on Linux).
- Existing gates with the I11 stage 1: `o6a_abi` **PASS 87/87**,
  `o6a_interop` **PASS 13/13**, `o6b_m3` Linux **PASS**
  (`layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
  interop_lines=20`); module import probe Win64+Linux **PASS**.

### Golden

- **Win64 re-bless** (`provenance=expected:I11`, 586 fixtures):
  `compile/objects.tsv` +0 ~552, `dump/llvm.txt` +0 ~584,
  `link/stdout.txt` +1 and `link/stderr.txt` +1 (`226`),
  `link/nondet.txt` 1 -> 0; records +2 ~1136 -0; manifest
  `updated_reason=I11`, `nondet=0`. `check_golden.ps1` **PASS**:
  **1 198 fixture / 14 184 check / 0 failures** (P1 had 14 182; the two new
  checks are `226` link stdout/stderr).
- **Linux re-bless** (`provenance=expected:I11`, 38 fixtures):
  `dump/llvm.txt` +0 ~37, `compile/objects.tsv` +0 ~37 (records +0 ~74 -0);
  `c`/`o`/`run`/`link` unchanged; manifest `updated_reason=I11`.
  `check_golden.sh` **PASS**: **1 214 fixture / 14 366 check / 0 failures**.
- **Behaviour old -> new**: all Win64 non-`extern "C"` symbols change to the
  standard MSVC mangling (e.g. `?add@@YHHH@Z` -> `?add@@YAHHH@Z`,
  `?0Logger@@AEXAAVH@Z` -> `??0Logger@@QEAA@H@Z`); 0.7.1 objects must be
  rebuilt. Linux adds `C1`/`D1` aliases and `D0` declarations and drops
  the module prefix from imported free functions. Win64
  `226_structured_binding_mixed` was in `link/nondet.txt` and had no link
  record; it is now deterministic with stdout `7 0.00 1`, exit 7, empty
  stderr, and was removed from `nondet` (`nondet=0`). Full old -> new and
  migration notes are in `CHANGELOG.md` 0.7.2.

## X1 in 0.7.2 — benchmark harness and comparison table (Win64)

Harness added under `bench/` (sources for six arms + `bench/run_bench.py`);
everything it builds goes to `--work` (default temp). The published table is
`docs/BENCHMARKS.md`; the numbers below are the single official run of
`bench/run_bench.py --rounds 7 --n 100000000` on the committed tree
`be244a5` (`vyn 0.7.1 (be244a5e22aa)`).

- **Driver / runtime**: stage 1
  `D:\\AppData\\Local\\Temp\\opencode\\i11_final_win\\h95_bootstrap_20261228_002232_631_28084\\stage1\\vyn_selfhost.exe`
  SHA-256 `BEFFF9E7F804A8768E704092752F127302D7C40D8D048FE26F151A090F2000CA`;
  `rt.obj` SHA-256 `39E1BF8D0983DD6BC925D6DEFE136A41F60234E5A7FF28A9DDAE66DA70F9391D`.
- **Machine / toolchains**: Windows 11 Home Single Language 10.0.26300, Intel
  Core i3-1215U (6 C / 8 T, 1.20 GHz); clang++ 21.1.6 (`-target
  x86_64-pc-windows-msvc -O2 -std=c++17`), MSVC `link.exe` 14.51.36248.0;
  rustc/cargo 1.97.1, `cxx`/`cxx-build` 1.0.206 (offline); Zig 0.13.0; Python
  3.15.0. Full JSON in the scratch temp
  `D:\\AppData\\Local\\Temp\\opencode\\x1_bench.json` (not committed).
- **Runtime medians (ms, 7 interleaved rounds, n = 100M; min/max in
  `docs/BENCHMARKS.md`)**:
  - Vyn `extern "C"`: `native_host` 93.503, `native_cpp` 94.354,
    `host_to_cpp` 50.100, `cpp_to_host` 49.902; ratios 0.9942 / 0.5248.
  - Vyn C++ ABI vtable: 97.488 / 92.462 / 104.444 / 102.833; ratios 1.0261 /
    1.1213; cross 0.9964 (`cpp_to_host` vs C++ vtable) and 0.9975
    (`host_to_cpp`).
  - C++ pure vtable (internal baseline): 94.346 / 93.496 / 101.778 / 101.137.
  - Rust FFI: 94.230 / 93.619 / 47.926 / 48.220 (ratios 0.9937 / 0.5142;
    `host_to_cpp` / Vyn C 0.9656).
  - Rust `cxx`: 94.814 / 94.698 / 50.393 / 50.655 (ratios 1.0113 / 0.5386).
  - Zig: 117.614 / 94.123 / 48.772 / 48.980 (ratios 1.2297 / 0.5095;
    `host_to_cpp` / Vyn C 0.9672).
  - Startup wall median: 19.0–22.4 ms across arms.
  - Checksums identical on all arms and rounds: `12750000000` and
    `12326261514825405568`.
- **Build + link (ms, median of 5 unless noted; exe bytes)**:
  Vyn `extern "C"` 589.0 clean / 145.3 incr / 97.8 link / 215 040 B;
  Vyn C++ ABI vtable 622.6 / 164.3 / 102.9 / 215 552 B;
  C++ vtable 582.7 / 165.2 / 103.5 / 145 408 B;
  Rust FFI 648.1 / 231.0 / 99.7 / 144 896 B (first clean run cold 5 796.5 ms);
  Rust `cxx` 14 128.4 (one `cargo build --release --offline`) / 1 329.2 incr /
  no separate link step / 137 216 B;
  Zig 873.2 / 277.3 / 107.4 / 144 896 B (first clean run cold 3 629.8 ms).
- **Glue**: Vyn `extern "C"` 4 lines (1 `extern "C"` declaration + 3 exports);
  Vyn C++ ABI 3-line interface + 5-line C++ mirror + 2 `extern "C"` shims;
  Rust FFI 3 `#[no_mangle] extern "C"` exports + 1 `extern "C"` block;
  Rust `cxx` 13-line bridge + 14-line `build.rs`; Zig `@cImport` 3 lines + 3
  `callconv(.C)` exports + 14-line header.
- **Not measured**: Linux x64 / Itanium columns stay `chưa đo`. The C++ pure
  vtable arm is an internal baseline, not a PLAN.md §1.2 pair. The preliminary
  0.7.1 numbers in PLAN.md §6 are out-of-tree context only.
- **Code changes during X1**: `bench/run_bench.py` `exe_path` now resolves the
  executable inside the arm's work directory (it was one level too high), and
  three leftover `// incr` comment lines were removed from
  `bench/rust_cxx/src/main.rs`.

## Release 0.7.2 — version bump, seed refresh, gates (2026-12-28)

- **Version bump**: `selfhost/app/buildinfo.vyn:19`, `selfhost/build.ps1:52`,
  `selfhost/build.sh:71` → `0.7.2` (plus `selfhost/bootstrap/README.md`
  example `vyn 0.7.2 (<short git hash>)`); the built driver reports
  `vyn 0.7.2 (54f4f06b2251)`.
- **Seed refresh**: Win64 stage1 == stage2 == self-link
  `25A2E611FA7125BB3EF56E710CEFE48FB3CEECA9F096F2B4B7EEBCC87FBFC9FA`
  (38 928 896 B); Linux stage1 == stage2 == self-link
  `691501FCBC9CC216FC64E64CD72F3637DD7D04EADA1D8EB1E457467D1265C2F7`
  (1 393 032 B). Copied into `selfhost/bootstrap/vyn-stage0.exe`,
  `selfhost/bootstrap/linux/vyn-stage0`, both `.sha256` files (lowercase)
  and `selfhost/bootstrap/README.md`.
- **Win64 gates** (bump tree on the new seed): `build.ps1 -SelfLink -Golden`
  bootstrap PASS, self-link SHA `25A2E611…`, golden **1 198 fixtures /
  14 184 checks / 0 failures**; `check_repro.ps1` **REPRO PASS**;
  `o6a_abi` **87/87**; `o6a_interop` **13/13**; `i11_binding` **PASS**
  4 toolchains (win64-clang++, win64-msvc, linux-clang++, linux-g++);
  `audit_unsafe` `mode=audit-unsafe sites=448 files=1214 failed=435
  diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=5`.
- **Linux gates**: `build.sh --self-link --golden` bootstrap PASS, self-link
  SHA `691501FC…`, golden **1 214 fixtures / 14 366 checks / 0 failures**
  (the `runtime differs` warning is only hash case — false positive);
  `o6b_m1` **PASS** `constants=40 structs=11 triple=x86_64-unknown-linux-gnu
  elf=ok win64_default=ok`; `o6b_m3` **PASS** `layout_constants=62
  structs=29 globals=61 thunks=3 mangle=17 interop_lines=20
  triple=x86_64-unknown-linux-gnu`.
- **o0_audit rebaseline**: P1/I11 added 55 selfhost `unsafe` blocks; std
  unchanged at 76; lexed blocks 2035 -> 2090, selfhost 1959 -> 2014; coverage
  56.57 % -> 57.86 % (logical=49749, unsafe_lines=20962,
  unverified_lines=1072). Old -> new note is in `selfhost/o0_audit.ps1`;
  `-Check` now prints CHECK OK.
- **Release**: commit, push branch `0.7.1`, annotated tag `0.7.2`, GitHub
  Release via `gh` (2026-12-28). Tags `0.7.1` = `92cbc01` and `0.7.0` =
  `3cb3c78` unchanged.

## Z1 in 0.7.3 — Linux x64 benchmarks on GitHub Actions CI/CD

- **bench harness (`Z1a`)**: `bench/run_bench.py` gained a Linux branch
  (`--platform auto|win64|linux`) while keeping every workload, checksum and
  output field identical: clang++ `-O2 -std=c++17` (no MSVC target), no
  `.exe` suffix, Vyn `--target itanium` + `-c -o host.o` (Linux stage 1 +
  `rt.o`), Rust FFI `libhost.a` + `-lpthread -ldl -lm`, Rust `cxx` native
  Linux (`CC/CXX=clang++`, cargo network mode), Zig
  `-target x86_64-linux-gnu`; `--runtime` accepts `rt.obj` and `rt.o`.
  The Win64 branch also passes `-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH`
  (clang 21 with MSVC STL 14.52 on the runner) and the matching `CXXFLAGS`
  for `cxx`.
- **workflow (`Z1b` + fix `76c2baf`)**: `.github/workflows/bench.yml` has
  `workflow_dispatch` + `push`/`pull_request` on `bench/**` and itself, two
  jobs:
  - `bench-linux` (`ubuntu-latest`, Ubuntu 26.04): apt `llvm-21-dev` +
    `clang-21` 21.1.8 (`LLVM_ROOT=/usr/lib/llvm-21`, passed via `--clang`);
    the upstream LLVM 21.1.6 Linux release ships static libs as bitcode that
    `ld.bfd` rejects (`file format not recognized`).
  - `bench-win64` (`windows-latest`, Windows Server 2025): LLVM 21.1.6
    archive, cached as `llvm-21.1.6-full-Windows-v1`.
  Both bootstrap stage 1 + runtime from the seed and run
  `python bench/run_bench.py --rounds 7 --n 100000000`, uploading JSON,
  runner info and bootstrap log as artifacts `bench-linux-x64` /
  `bench-win64`.
- **official run `52285308117`** (commit `76c2baf`, driver
  `vyn 0.7.2 (76c2baf0b0e0)`, before the 0.7.3 version bump): both jobs
  succeeded, checksum `12750000000` / `12326261514825405568` matched on both
  platforms. Runners: `ubuntu26 20261214.36.1` (kernel 7.0.0-1024-azure,
  EPYC 7763 4 vCPU, clang 21.1.8 Ubuntu package, g++ 15.2.0, ld 2.46,
  rustc/cargo 1.100.1, Zig 0.13.0, Python 3.14.4) and `win25-vs2026
  20261213.340.1` (Windows Server 2025 Datacenter 26100, EPYC 9V74 2
  cores / 4 logical, clang 21.1.6, rustc/cargo 1.100.1, Zig 0.13.0, Python
  3.12.10). `_meta` stage 1 SHAs: Linux `C1382F1E…` / `rt.o`
  `1674BA5B…`; Win64 `9B5BD6E6…` / `rt.obj` `39E1BF8D…`.
- **results (`Z1c`)**: full tables (environment, runtime min/max/median,
  build+link, size, glue, summary §6, reproduce §8 via workflow +
  `gh run download`) are in `docs/BENCHMARKS.md`; §1.2 in `PLAN.md` has
  both Linux x64 and Win64-CI columns and the run source. The 0.7.2 local
  Win64 table stays under "Previous milestones" for reference only; CI VM
  numbers are compared only within the CI tables.

## Release 0.7.3 — version bump, seed refresh, gates (2026-12-28)

- **Version bump**: `selfhost/app/buildinfo.vyn:19`,
  `selfhost/build.ps1:52`, `selfhost/build.sh:71` → `0.7.3` (plus
  `selfhost/bootstrap/README.md`); the built driver reports
  `vyn 0.7.3 (531a1e208147)` (parent commit of the seed, same convention as
  earlier releases).
- **Seed refresh**: Win64 stage1 == stage2 == self-link
  `E67CD99E6B263DD93239010AE2726BA3504D91D1DFA62055DC1FDF78FAB450B8`
  (38 928 896 B); Linux stage1 == stage2 == self-link
  `39D1268BFB37D3F78791C39EAAB0778A1B9921C3DE5F809D9F407D00B515D093`
  (1 393 032 B). Copied into `selfhost/bootstrap/vyn-stage0.exe`,
  `selfhost/bootstrap/linux/vyn-stage0`, both `.sha256` files (lowercase)
  and `selfhost/bootstrap/README.md`; rebuilt with the new seeds on both
  platforms to confirm fixed point.
- **Win64 gates** (bump tree on the new seed): `build.ps1 -SelfLink -Golden`
  bootstrap PASS, self-link SHA `E67CD99E…`, golden **1 198 fixtures /
  14 184 checks / 0 failures**; `check_repro.ps1` **REPRO PASS** (91
  artifacts: 46 object, 42 `.vym`, 3 executable; stage 1 SHA
  `E67CD99E…`); `o6a_abi` **87/87**; `o6a_interop` **13/13**;
  `i11_binding` **PASS** 4 toolchains (win64-clang++, win64-msvc,
  linux-clang++, linux-g++); `audit_unsafe` `mode=audit-unsafe sites=448
  files=1214 failed=435 diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0
  C1=0 C2=5`.
- **Linux gates**: `build.sh --self-link --golden` bootstrap PASS, self-link
  SHA `39D1268B…`, golden **1 214 fixtures / 14 366 checks / 0 failures**
  (the `runtime differs` warning is only hash case — false positive);
  `o6b_m1` **PASS** `constants=40 structs=11
  triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok`; `o6b_m3`
  **PASS** `layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
  interop_lines=20`.
- **o0_audit** (unchanged from 0.7.2): `-Check` **CHECK OK**, coverage
  **57.86 %** (logical=49749, unsafe_lines=20962, unverified_lines=1072),
  blocks 2 090 = selfhost 2 014 + std 76.
- **Unchanged**: parser/HIR/ABI/layout and language behavior; golden and
  `rt.*` byte-identical (`rt.obj` `39E1BF8D…`, `rt.o` `1674BA5B…`).
- **Release**: commit, push `main`, annotated tag `0.7.3`, GitHub Release
  `0.7.3` with Win64/Linux compiler assets (2026-12-28). Tags `0.7.2`
  (deref `721b150`), `0.7.1` = `92cbc01` and `0.7.0` = `3cb3c78`
  unchanged.

## I8 in 0.7.4 — provenance notes for `unverified` and `--warn-unverified-escape`

- **Scope**: complete `I8` (`spec/ownership.md` §7.6) — provenance notes for
  values that pass through `unverified { }` (side-table, callee summaries,
  full dataflow list) plus an opt-in escape lint. No syntax, semantics,
  borrow-checking, exit-code or golden change; the flag only controls display.
- **HIR side-table** (`selfhost/hir/hir_builder.vyn`): fields `pv_*` allocated
  from the HIR arena in `setup`; no field was added to `HExpr`/`HStmt`/
  `AExpr`/`AStmt`/`BorrowState`/`ActiveRef` or parser pools. `prov_analyze()`
  runs at the end of `build()` (before `dump_provenance`), only when the unit
  contains an `unverified` block (kind 15); block id is the HStmt pool index.
  Events key on `(fn, name, line)`; aliases follow ident→ident assignment and
  block escapes; callee summaries are iterated to a fixed point (≤ 8 rounds)
  so a call inherits the callee's unverified lines. All blocks on the chain
  are listed oldest-first, nested blocks outer→inner. Cast, field access,
  element access, pointer and a call without a summary clear the marks (no
  guessing). Marks are collected on every build; the flag only prints.
- **MIR diagnostic side-table** (`selfhost/mir/mir_builder.vyn`): `dsubj_` and
  `dfn_` grow with the existing diagnostic arrays; `diag_subject(line, col,
  msg, subj)` records the borrow subject, and `diag_subject(i)`/`diag_fn(i)`
  expose subject and current function name. The five B1 diagnostics in
  `check_borrow`/`check_assign_borrow` pass the subject name.
- **Pipeline** (`selfhost/app/pipeline.vyn`, `cli.vyn`, `main.vyn`): the CLI
  parses `--warn-unverified-escape` (default off) and passes it through
  `Cg.set_warn_unverified_escape` to `HirBuilder`; `hir_stage` prints the
  warnings before the error check (exit code unchanged), `mir_stage` prints
  the provenance notes after each error only when `--audit-provenance` is on.
  Note format:

  ```text
  note: this value passed through an `unverified` block at <file>:<line>
  note: the ownership assumptions made there are the programmer's responsibility
  ```

  Warning format (opt-in): `<file>:<line>:<col>: warning: a value escapes an
  `unverified` block; the ownership assumptions made there are the
  programmer's responsibility`. With the flag off there is no warning and no
  note; the HIR dump and exit code are byte-for-byte identical either way.

### Fixtures / gate

- `selfhost/i8/` (outside the corpus, so no golden re-bless):
  `notes_dataflow.vyn` (two sequential blocks + nested outer→inner),
  `notes_summary.vyn` (callee summary line in the caller note),
  `no_note_cast.vyn`, `no_note_member.vyn`, `no_note_element.vyn`,
  `no_note_call.vyn`, `lint_ok.vyn` (return + assignment escapes).
- `selfhost/i8_provenance.ps1 -Driver <stage1>` separates stdout/stderr via
  temp files (strips ANSI) and checks: dataflow/nested note order and the
  responsibility note; summary callee; no note after cast/member/element/call;
  `--audit-provenance` only adds notes (exit code and non-note output equal,
  silent on a clean compile); `--warn-unverified-escape` emits exactly the two
  expected warnings at the marked lines, exits 0, leaves HIR unchanged and is
  additive on a rejected file. Result:
  `I8 provenance: dataflow_notes=2 summary_notes=1 lint_warnings=2` /
  `I8 PROVENANCE PASS` (4 consecutive runs).
- `o4_provenance.ps1` still `O4 PROVENANCE PASS` (`discard_lines=2`,
  `chain='b <- a <- r'`, `expr=1`, `drop_exit=1`).
- `o0_audit.ps1 -Check` **CHECK OK** after the I8 rebaseline: coverage
  **58.00 %** (logical=50648, unsafe_lines=21270, unverified_lines=1072),
  blocks 2 150 = selfhost 2 074 + std 76 (+60 `unsafe` side-table accessors
  in `hir_builder.vyn`).
- `audit_unsafe.ps1 -Driver <stage1>` (corpus) unchanged:
  `sites=448 files=1214 failed=435 diagnostics=435 errors=0 crashed=0 A=426
  B1=31 B2=0 C1=0 C2=5`.
- Win64 bootstrap on the I8 commit (pre-bump): stage1 == stage2 == self-link
  `0E26CA7B35386ED7F7408BFE6B69F474E50E1890ED3059233336C40B14EB74A5`
  (38 940 672 B).

## Release 0.7.4

- **Bump**: `selfhost/app/buildinfo.vyn:19`, `selfhost/build.ps1:52` (plus
  comment) and `selfhost/build.sh:71` (plus usage comment) now stamp `0.7.4`.
- **Seeds refreshed from the 0.7.4 tree on `dbf41cf`** (both report
  `vyn 0.7.4 (dbf41cf5f0a9)`):
  - Win64 `selfhost/bootstrap/vyn-stage0.exe`:
    `9110A9CC8788203B3710DE797762C0567EB7206E12E8BDAA3BC5473FF7987E47`
    (38 940 672 B).
  - Linux `selfhost/bootstrap/linux/vyn-stage0`:
    `442267DC5811EDD68E6B6E18CA7DB6251BF329E73DC7B21771739A501DF17E1D`
    (1 403 448 B).
  - `.sha256` files and `selfhost/bootstrap/README.md` updated.
- **Final gates on the bump tree with the new seeds**:
  - Win64 `build.ps1 -SelfLink -Golden`: bootstrap PASS, stage1 == stage2 ==
    self-link `9110A9CC…`, golden **1 198 fixtures / 14 184 checks / 0
    failures**.
  - Linux `build.sh --self-link --golden`: bootstrap PASS, stage1 == stage2
    == self-link `442267DC…`, golden **1 214 fixtures / 14 366 checks / 0
    failures** (the `runtime differs` warning is only hash case — false
    positive).
  - `check_repro.ps1`: **REPRO PASS** (91 artifacts: 46 object + 42 `.vym` +
    3 executable; stage 1 `9110A9CC…`).
  - `i8_provenance.ps1`: **I8 PROVENANCE PASS** (`dataflow_notes=2
    summary_notes=1 lint_warnings=2`); `o4_provenance.ps1`: **O4 PROVENANCE
    PASS**.
  - `o6a_abi` **87/87**; `o6a_interop` **13/13**; `o6b_m1` **PASS**
    (`constants=40 structs=11 triple=x86_64-unknown-linux-gnu elf=ok
    win64_default=ok`); `o6b_m3` **PASS** (`layout_constants=62 structs=29
    globals=61 thunks=3 mangle=17 interop_lines=20`); `i11_binding` **PASS**
    4 toolchains (win64-clang++, win64-msvc, linux-clang++, linux-g++).
  - `audit_unsafe.ps1` (corpus): `sites=448 files=1214 failed=435
    diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0 C1=0 C2=5`;
    `o0_audit.ps1 -Check` **CHECK OK** (coverage **58.00 %**, logical=50648,
    unsafe_lines=21270, unverified_lines=1072, blocks 2 150 = selfhost 2 074 +
    std 76).
- **Unchanged**: parser/HIR/ABI/layout and language behavior; golden and
  `rt.*` byte-identical (`rt.obj` `39E1BF8D…`, `rt.o` `1674BA5B…`).
  Tags `0.7.3` = `009079a`, `0.7.2` (deref `721b150`), `0.7.1` = `92cbc01`
  and `0.7.0` = `3cb3c78` unchanged.
- **Release**: commit, push `main`, annotated tag `0.7.4`, GitHub Release
  `0.7.4` with Win64/Linux compiler assets (2026-12-28).

## I9 in 0.7.5 — borrow graph

- **Scope**: replace the `mutable_depth` / `has_mutable` counters with a real
  borrow graph (`spec/ownership.md` §3.3.2, §7.5.1, `docs/Ownership/Borrowing_and_Lifetimes.md`
  §6); `check_store` keeps the `unsafe` guard (§7.1); no C2 change (I10); parser message
  `unverified fn` untouched (I7).
- **Design** (`selfhost/mir/mir_builder.vyn`): side-tables `bg_root_`, `bg_mut_`,
  `bg_parent_`, `bg_scope_`, `bg_live_`, `bg_n_`, `bg_cap_` (nodes),
  `pending_node_`, `ar_node_` (ActiveRef -> node); no new fields in `BorrowState`
  (layout 24 B; the two counter fields write 0 and are never read) or `ActiveRef`;
  every new `unsafe` block has `// I9: ...`.
  - `check_borrow_p(name, is_mut, parent, line, col)` (wrapper `check_borrow`):
    resets `pending_node_ = -1`; shared vs mutable always conflict on the same root;
    mutable vs mutable reborrow through an active ref is accepted only when every
    live mutable node is the parent or an ancestor (`bg_is_ancestor`), rejecting
    sibling/descendant; an independent mutable borrow (`parent = -1`) is accepted
    only when every live mutable node sits in an enclosing borrow scope
    (`bg_scope_ < bsc_n_`), rejecting same scope; a call returning a reference
    (`init_kind == 12 && rr_ok_`) from a plain variable now goes through
    `check_borrow_p` (stricter) instead of the old `reborrow_into` bypass.
  - `add_borrow_node` allocates a live node; `register_borrower` appends `ar_node_`
    and consumes `pending_node_`; `release_active_ref` marks the node dead via
    `ar_node_`; `release_borrows_in_scope` unchanged; `reborrow_into` delegates
    to `check_borrow_p`; `build_function` resets `bg_n_` and `pending_node_`.
  - Trace/audit compatibility: `mutable_depth` / `shared_count` in
    `--audit-unsafe` lines are derived from `bg_live_count(root, 0/1)`;
    `borrow_total()` counts live nodes; trace format unchanged.
- **Fixtures**:
  - `i4_nested_mutable_pin.vyn`: rewritten; `nested_mut_rejected` ->
    `nested_mut_accepted` (exit 0), reborrow depth-two unchanged.
  - new `i9_borrow_graph.vyn`: nested mutable accepted, reborrow chain accepted,
    shared nested accepted, same-scope mut reject (52:5), call-ref conflict reject
    (58:5), sibling reborrow reject (66:9), cross-scope shared/mut reject (74:9).
  - `o2_borrow_accounting_mut.vyn`: `nested_mut_accounting`; inner `b = x`
    accepted, `x = 2` reject 13:5; trace `borrow 'x' mutable_depth=1` -> `2` ->
    `release ...=1` -> scope 1 -> 1 ok -> `release ...=0` -> scope 0 -> 0 ok.
  - `o3_unverified_accounting.vyn`: `mut_rejected_inner` uses `const int32& b = x;`.
  - `o3_unverified_borrow.vyn`: `second_mut` puts `a`/`b`/`y` in one scope
    under `unverified`, comment I9.
  - `h10_H19_ref_to_temp.vyn`: `place_forms` split into two sequential blocks so
    the two ref declarations are no longer same-scope siblings; temporary error lines
    unchanged (9/15).
  - `o2_accounting.ps1`: expects `mutable_depth=2` borrow / `=1` release and
    rejects `cannot assign to 'x'` at 13:5; PASS (42 files, 186 borrow lines,
    60 scope lines).
- **Golden re-bless** `expected:I9` (Win64 + Linux): the 6 fixtures above changed
  their records (33 records updated + 10 new for `i9_borrow_graph.vyn` on each
  platform; `corpus.txt` +1 each). Full checks after re-bless: Win64 **1 199
  fixtures / 14 195 checks / 0 failures**; Linux **1 215 fixtures / 14 377 checks /
  0 failures**.
- **Gates**:
  - `o0_audit.ps1 -Check`: **CHECK OK** after rebaseline to `blocks=2147`
    (selfhost 2071 + std 76, -3), coverage **58.01 %** (logical=50735,
    unsafe_lines=21302, unverified_lines=1072), negative corpus 12/6/6/0.
  - `i8_provenance.ps1`: **I8 PROVENANCE PASS** (`dataflow_notes=2
    summary_notes=1 lint_warnings=2`); `o4_provenance.ps1`: **O4 PROVENANCE
    PASS** (`discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1`).
  - `audit_unsafe.ps1 -Driver <stage1>` (corpus, no `-VymDir`): `sites=448
    files=1215 failed=435 diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0
    C1=0 C2=5` (only `files` +1 from the new fixture).
  - `o5_borrow.ps1`: all I9-scope checks pass — 4 fixtures (NLL/reborrow/const
    shared/const overload negative), `o2_accounting.ps1` PASS, R-false-accept
    6/12 (rejected-wrong 0), R-ref 53/59 accepted (with a combined selfhost+std
    VymDir; the 6 refusals are the intentionally-invalid `selfhost/i8/` negative
    fixtures). Two pre-existing stale gate expectations remain, unrelated to I9:
    the positive const-overload check expects the 0.7.0 mangle
    `?get@Box@@YAAVAAV@Z` (current MSVC mangle since I11/0.7.2 is
    `?get@Box@@QEAAAEAHXZ` / `?get@Box@@QEBAAEBHXZ`, verified on the 0.7.4 seed
    too), and R-ref does not exclude `selfhost/i8/` negative fixtures. Recorded
    in the Y1 queue in `PLAN.md`; the gate script is not changed in 0.7.5.
  - Win64 bootstrap on final I9 source: stage1 == stage2 == self-link
    `DB2B7BC89501D9D489E0AB6C71C2DF904AFD1256E620B1708C1E0C58987E4CF7`
    (38 942 208 B).
  - Linux bootstrap on final I9 source: stage1 == stage2 == self-link
    `3FBF61B56F4A8657D2E6CCAD0319B0FDE6858A1F2B40CEF71A07F080934FC876`
    (1 407 976 B).
- **Docs**: `spec/ownership.md` (header, §3.3.2, §7.1, §7.5/§7.5.1, §7.7 row,
  §8 checklist), `docs/Ownership/Borrowing_and_Lifetimes.md` (sections 5-6),
  `PLAN.md` (rev 11), `CHANGELOG.md` (0.7.5 draft, I9 breaking).
- **Unchanged**: C2 (`I10`), `unverified fn` / parser message (`I7`), C1, `rt.*`
  (`rt.obj`/`rt.o` byte-identical), no version bump/tag/seed.

## I10 in 0.7.5 — C2 closed

- **Scope**: close C2 (`spec/ownership.md` §7.5.2): `unsafe` no longer suppresses the
  runtime bounds check on static arrays; after 0.7.5 `unsafe` grants only `A`. No parser
  or `unverified fn` change (I7), no `check_store` change (kept for the interpreter).
  Breaking: out-of-bounds static array indexing in `unsafe` now panics at runtime.
- **Code** (`selfhost/codegen/emitter.vyn`):
  - `emit_bounds_check` (now `:1367`, single call `:5420` in the `base.type.array_size > 0`
    branch `:5415`) no longer has the `if (this.cur_in_unsafe_ != 0) { ... audit_site("C2", ...);
    return; }` early return; it always emits `icmp` + `__vyn_panic` for static array indexing.
  - Removed the `Emitter.cur_in_unsafe_` field and its three assignments (`setup`,
    `lower_inst`, the per-function reset). `audit_site` remains defined (no call site now,
    so no `C2` audit line is ever produced); `set_audit`/`audit_`/`audit_file_` unchanged
    (still used by `main.vyn`).
- **Fixtures**:
  - `codegen/i4_c2_bounds_pin.vyn`: header comment updated for I10; expectations change —
    both `safe_read` and `unsafe_write` now carry the bounds check (`icmp` +
    `__vyn_panic`), LLVM 2505 -> 2811 B.
  - `codegen/26_array_unsafe.vyn`: unchanged source (`int32 a[3]; unsafe { a[5] = 1; }`);
    LLVM 335 -> 670 B, object 361 -> 823 B; linked exe now panics at runtime
    `index out of bounds (line 4)` and aborts — golden link exit `-1073740791` Win64
    (empty stdout/stderr in the golden capture since `puts` buffering is not flushed before
    `abort`) and `134` Linux (43-byte stderr with the message).
  - `mir/cfg/05_assign_array_element.vyn`: fixture is `#pragma vyn cnumber` and wraps the
    array declaration plus the two element stores in one `unsafe` block; only the LLVM
    record changes (442 -> 1298 B) — the `-c` object stays at the 335 B baseline and the
    C/HIR/MIR dumps are unchanged.
  - No other fixture changed (pre-check over all 1 199 Win64 checks reported exactly these
    7 failures: 3 LLVM, 2 object, 2 link stdout/stderr for `26_array_unsafe.vyn`).
- **Golden re-bless** `expected:I10` (Win64 + Linux): 3 fixtures — `26_array_unsafe.vyn`
  (4 records: llvm, object.tsv, link/stdout, link/stderr), `i4_c2_bounds_pin.vyn` (2:
  llvm, object.tsv), `05_assign_array_element.vyn` (1: llvm) — same record
  counts on both platforms. Full checks after re-bless: Win64 **1 199 fixtures / 14 195
  checks / 0 failures**; Linux **1 215 fixtures / 14 377 checks / 0 failures**.
- **Bootstrap** (codegen change: the 0.7.4 seed compiled the source's own `unsafe` array
  accesses without checks, so one round from the 0.7.4 seed fails F2 on
  `interpreter`/`codegen` objects — expected, not a regression; the first-round stage1
  carries the new source semantics and is used as stage0 for the fixpoint round):
  - Win64: round 1 `i10_build/h95_bootstrap_20261228_233839_778_29188` (F2 disagree on
    `interpreter`/`codegen`), round 2 from that stage1
    `i10_build2/h95_bootstrap_20261228_233936_450_8056`: stage1 == stage2 == self-link
    `3046F43743AB57450ADDA26011839D6EDEC2497F200E3CE4EFD58A2B9945EDBD` (38 941 184 B).
  - Linux: round 1 `/tmp/i10_build/h97_bootstrap_FpM6gq` (same F2 pattern on
    `module_io`/`interpreter`/`codegen`), round 2 `/tmp/i10_build2/h97_bootstrap_Ki8vAN`:
    stage1 == stage2 == self-link
    `4DB6A9E288D747FBD8C4CEE8478C887F902B5643B419BE5A3CB3ED8EA42A3655` (1 407 976 B).
  - Seed refresh is part of the 0.7.5 release bump, not this commit.
- **Gates** (Win64):
  - `o0_audit.ps1 -Check`: **CHECK OK**; blocks unchanged `2147` (selfhost 2071 + std 76;
    I10 touched no `unsafe` block), logical 50 735 -> 50 725 (-10 lines removed),
    unsafe_lines 21 302, unverified_lines 1 072, coverage 58.00 % (>= 57.86 % floor; the
    baseline comment records I10). Negative corpus 12/6/6/0 unchanged.
  - `audit_unsafe.ps1 -Driver <stage1>` (corpus, no `-VymDir`): `mode=audit-unsafe
    sites=443 files=1215 failed=435 diagnostics=435 errors=0 crashed=0 A=426 B1=31 B2=0
    C1=0 C2=0` — the 5 `C2` sites are gone; every other class/count identical.
  - `i8_provenance.ps1`: **PASS** (`dataflow_notes=2 summary_notes=1 lint_warnings=2`);
    `o4_provenance.ps1`: **PASS** (`discard_lines=2 chain='b <- a <- r' expr=1
    drop_exit=1`); `o2_accounting.ps1`: **PASS** (42 files, 186 borrow lines, 60 scope
    lines).
- **Docs**: `spec/ownership.md` (header, §2.6, §6.2, §7.1 capability table `unsafe = A`,
  §7.5.2 closed, §7.7 row, §8 checklist), `docs/Ownership/Unsafe_vs_Unverified.md`
  (status, capability table, §3 `C2`, §5 history, §6 migration row, §9 table, §10
  anchors), `PLAN.md` (rev 12), `CHANGELOG.md` (0.7.5 draft: I10 breaking + migrate).
- **Unchanged**: `unverified fn` / parser message (`I7`), C1, `rt.*` (`rt.obj`/`rt.o`
  byte-identical), no version bump/tag/seed.

## I7 in 0.7.5 — `unverified fn` effect on function signatures

- **Scope**: `unverified fn` was rejected by the parser (`planned for 0.7.1 / I7` internal
  message, `spec/ownership.md` §7.1). I7 makes `unverified` a function-level effect: it
  suppresses B1 diagnostics for the whole body, like `unverified { body }`, and does not
  grant A, does not change B2/C1/C2, and does not add a field to `AFunction` (272 B) or
  `HFunction` (184 B). No version bump/tag/seed.
- **Design** (desugar in `selfhost/parsing/parser.vyn`):
  - New `wrap_unverified_body(body, line, col)` (`:1750`): builds an AST stmt kind 18
    (`unverified`) whose `a` operand is the original body block, then builds a new compound
    block kind 1 (`sstart = <kind 18 index>`, `sn = 1`, `line`/`col` from the `unverified`
    token) and returns its index. `wrap_fn_body_unverified(idx, line, col)` (`:1765`) reads
    `fpool_[idx]` through two new `unsafe` blocks, wraps `f.body`, and writes it back.
  - **Bug found and fixed during I7**: the first version returned the kind-18 node itself
    as the function body root. HIR and MIR `build_fn` read `sp[body].sstart` expecting a
    compound block, so HIR/MIR dumps showed only an empty `block` (the body silently
    disappeared). The fix adds the outer compound block kind 1 (the wrapper), so the root
    stays a block and the body survives: verified on free fn, method `Box::bump`,
    `export unverified`, ctor/dtor/operator/virtual method (AST dumps do not print struct
    methods, but HIR/MIR/LLVM show them fully).
  - Accepted forms: `unverified fn f(...)`, `unverified <type> f(...)`, `export unverified
    fn ...`, `export unverified <type> ...` (`parse_top` `:5795`, `parse_export` `:5608`),
    and struct members `unverified` method / ctor / dtor / operator / virtual method
    (`parse_struct_members` `:4625`, call sites `:4659`, `:4697`, `:4735`, `:4767`, `:4789`).
    `unverified` field still rejected (`expected a method after 'unverified' in struct
    body`); `unverified;` rejected (`expected 'fn' or a return type after 'unverified'`);
    `unverified class S {}` rejected. Local fn inside a body is still rejected by the
    parser with the new message (fixture `parser/err/i7_unverified_fn_local.vyn`);
    `unverified template ...` / `template <typename T> unverified ...` are not supported
    yet (parser says `expected 'fn' or a return type after 'unverified'`).
  - HIR kind 15 / MIR `st_unverified`: the desugared kind 18 is the exact node of the
    block form, so `in_unverified()` (B1 suppression), B2 bookkeeping, C1 move guard, C2
    bounds check and A enforcement are unchanged. `unverified fn` still needs `unsafe` for
    raw pointers/casts (`i7_unverified_fn_no_a.vyn`: 3 A errors).
- **Fixtures**:
  - `selfhost/corpus/mir/lifetime/i7_unverified_fn.vyn` (positive: free `unverified fn`,
    struct method `Box::bump`, `export unverified fn`, ctor, dtor, operator, virtual method).
  - `selfhost/corpus/mir/lifetime/i7_unverified_fn_no_a.vyn` (negative: raw pointer /
    C-style cast / nullptr inside `unverified fn` still rejected, 3 A diagnostics).
  - `selfhost/corpus/parser/err/i7_unverified_fn_local.vyn` (local fn: new parser message).
  - `selfhost/corpus/parser/err/o3_unverified_fn.vyn` re-blessed: message changed from the
    old planned-for-0.7.1 text to the new parser message (2 errors `1:19`/`1:21`).
- **Golden re-bless** `expected:I7` (Win64 + Linux): +3 corpus fixtures, records `+30 ~5
  -0` per platform. Full checks after re-bless: Win64 **1 202 fixtures / 14 228 checks /
  0 failures**; Linux **1 218 fixtures / 14 410 checks / 0 failures** (`GOLDEN_WIN64_EXIT=0`,
  `GOLDEN_LINUX_EXIT=0`; Linux `26_array_unsafe.vyn` abort `core dumped` expected).
- **Bootstrap**: the parser change needs only one round from the I10 stage1 seed (the
  seed already has the same lexer and can parse the new syntax; F2 objects identical):
  - Win64: `i7_build2/h95_bootstrap_20261229_145642_849_11308` — stage1 == stage2 ==
    self-link `D9D90E8D5AD2C5C5B10B43B8509B6CD3AE3A4A961E4FA89FF81867E02D96E627`
    (38 943 232 B). (An earlier working build `i7_build/h95_bootstrap_20261229_004526_439_23208`
    gave `D8B0958E…`, 38 944 256 B, before the final parser comment/cleanup.)
  - Linux: `/tmp/i7_build/h97_bootstrap_xXH4Eu` — stage1 == stage2 == self-link
    `770EB18AF9E8BC92B56CC2F332F88C80BD4944B2FF28FE1761C18BF409AE2FBF` (1 408 096 B).
  - `std-vym` (6 modules) built on both platforms.
  - Seed refresh is part of the 0.7.5 release bump, not this commit.
- **Gates** (Win64, driver = `i7_build2` stage1):
  - `o0_audit.ps1 -Check`: **CHECK OK** after rebaseline; blocks `2149` (selfhost 2 073 +
    std 76; the two new `unsafe` blocks are the `fpool_[idx]` read/write in
    `wrap_fn_body_unverified`), logical 50 805, unsafe_lines 21 334, unverified_lines
    1 072, coverage 58.01 % (>= 57.86 % floor; baseline comment records I7). Negative
    corpus 12/6/6/0 unchanged.
  - `audit_unsafe.ps1 -Driver <stage1>` (corpus, no `-VymDir`): `mode=audit-unsafe
    sites=449 files=1218 failed=437 diagnostics=437 errors=0 crashed=0 A=426 B1=37 B2=0
    C1=0 C2=0` (B1 +6 from the 3 new fixtures; before I7: `sites=443 files=1215
    failed=435 B1=31`).
  - `i8_provenance.ps1`: **PASS** (`dataflow_notes=2 summary_notes=1 lint_warnings=2`);
    `o4_provenance.ps1`: **PASS** (`discard_lines=2 chain='b <- a <- r' expr=1
    drop_exit=1`); `o2_accounting.ps1`: **PASS** (`files=44 borrow_lines=201
    scope_lines=65`).
- **Docs**: `spec/ownership.md` (header, §7.1 parser paragraph, §7.7 I7 row + paragraph,
  §8 checklist), `docs/Ownership/Unsafe_vs_Unverified.md` (status, §7 bullet, §9 row +
  shipped gates), `PLAN.md` (rev 13, 0.7.5 tables, §6 I7 + Z2, §7 G1/G1b/G3/G6),
  `CHANGELOG.md` (0.7.5 Added: `unverified fn`), this file.
- **Unchanged**: A/B1/B2/C1/C2, `AFunction` 272 B / `HFunction` 184 B, `rt.*`
  (`rt.obj`/`rt.o` byte-identical), no version bump/tag/seed.

## I9-fix + Z2 in 0.7.5 — memory-safety audit and lifetime/borrow fixes

- **Scope**: Z2 audit suite (user-requested, after I7) plus the memory-safety fixes it
  exposed (grouped as `I9-fix` under the 0.7.5 rules, PLAN.md §6). No version
  bump/tag/seed.
- **Audit suite** (outside the golden corpus so golden counts only change via pin fixtures):
  - `selfhost/z2/` — 59 fixtures: parser `p*`, types/HIR `t*`, A raw ops `a*`, B1 borrow
    `b*`, I9 borrow graph `i*`, C1 move `c*`, I7 `unverified` `u*`, I10 bounds `n01`,
    `expected` must-use `e*`, known gaps `g*`/`t05`/`t07`.
  - `selfhost/z2/manifest.txt` — 6 TAB-separated columns: id / file / mode / expect /
    expect_detail / note. Modes: `hir` (`--hir`), `mir` (`--mir`), `llvm` (`--llvm`),
    `c` (`-c -o obj`).
  - `selfhost/z2_audit.ps1` — parameters `-Driver` (required), `-Root`,
    `-VymDir` (auto-detected at `runDir/std-vym` or next to the driver). Fails before
    running any driver on duplicate ids or duplicate `(file, mode)` rows; checks every
    `.vyn` in `selfhost/z2/` is listed; `ok` = exit 0 and every `;;`-separated regex
    matches the output (mode `c` also requires a non-empty object file); `err` = exit != 0,
    every `file:line:col: error: msg` diagnostic line must match exactly one
    `line:col:regex` expectation, the diagnostic `file` must be the row's fixture, every
    expectation must be matched, and warnings or unknown error/crash lines fail (mode `c`
    requires no object file); `gap` = known Y1 gap, only the recorded `exit=N` is checked
    (a changed exit fails so the manifest can be updated); prints GAP lines and
    `Z2 audit: <rows> rows, <pass> pass, <fail> fail, <gap> gap (known Y1)`, exit 1 on any
    FAIL.
- **Fixes** (`selfhost/mir/mir_builder.vyn`, commit `I9-fix:`):
  1. `check_ref_binding`: place-kind list checked `10` (Ternary) instead of `13` (Member);
     now `k == 6 || k == 7 || k == 12 || k == 13`. `int32& a = s.x;` accepted again,
     `int32& r = c ? x : y;` rejected `binding a reference to a temporary value
     (dangling reference)`.
  2. New `is_byval_param` (reads `hu.fns[cur_fn_].pstart/pn` + `hp[].type.is_ref/ptr_depth`,
     no table/stride change) and `check_return`: a by-value parameter is Local (kind 3);
     for `T&` (`isref != 0`) walk Index/Member base to the root IdentRef and apply the
     Local/by-value-param synthesis. Catches `return s.x;`, `return a[0];`,
     `int32& id(int32 x) { return x; }`; `char* msg() { return d.msg; }` (raw pointer,
     `selfhost/common/diagnostic.vyn:229`) stays accepted thanks to `isref != 0`.
  3. `ex_call` move on bare ident calls `check_assign_borrow` before `mark_moved_out`:
     `move(x)` while `x` is borrowed is rejected `cannot assign to 'x' — it is immutably
     borrowed`. (B1 guard, suppressed in `unverified`.)
  4. `st_decl` new branch `ik == 12 || ik == 13`: walk Index/Member base to the root
     IdentRef and run `find_active_ref_l`/`reborrow_into_l`/`check_borrow_l`/
     `register_borrower_l`, so two references to the same element/member place conflict
     (`cannot create a second mutable reference to 'a' — only one mutable borrow at a
     time`); shared refs and `const int32& first = cv[0]` (std vector) still pass.
- **Pin fixtures**: `selfhost/corpus/mir/lifetime/i9fix_member_ref_bind.vyn` (positive
  member bind) and `i9fix_lifetime_gaps.vyn` (negative, 6 diagnostics). Golden re-bless
  `-Reason I9 -Fixture "i9fix_*"` on Win64 and Linux (+2 fixtures, +20 records each;
  `provenance=expected:I9`).
- **Bootstrap** (after I9-fix; no codegen change since I10):
  - Win64: round 1 from the 0.7.4 seed `h95_bootstrap_20261229_190040_235_9984` failed F2
    on `diagnostic` (the 0.7.4 seed lacks the `isref != 0` guard, so its own
    `diagnostic.vyn` build differs); round 2 from that stage1
    `h95_bootstrap_20261229_190157_968_26060` PASS; self-link
    `C09F36C971195E3C1AD04A0FE9609E1F165048A701061ED1C58F54FAD45413C6` (38 944 256 B).
    Final `-SelfLink -Golden` round `h95_bootstrap_20261229_190301_441_26752` identical.
  - Linux: `/tmp/z2_linux_build/h97_bootstrap_rBqudd` (stage0 = I10 Linux stage1):
    stage1 == stage2 == self-link
    `B8285D956C2CD181F9AFCF9A10DAA1BC715006A84B00331230E9F0A647C5751A` (1 408 160 B);
    `std-vym` 6 modules built.
- **Gates** (Win64, driver = `190301` stage1):
  - `z2_audit.ps1`: 105 rows, 96 pass, 0 fail, 9 gap.
  - `o0_audit.ps1 -Check`: **CHECK OK**; blocks `2161` (selfhost 2085 + std 76; +12
    unsafe blocks in the I9-fix code), logical 50 933, unsafe_lines 21 379,
    unverified_lines 1 072, coverage 58.03 %; negative corpus 12/6/6/0 unchanged.
  - `audit_unsafe.ps1 -Driver <stage1>` (corpus): `sites=449 files=1220 failed=438
    diagnostics=438 errors=0 crashed=0 A=426 B1=37 B2=0 C1=0 C2=0` (+2 pin fixtures: one
    more failed input; no new audit site).
  - `i8_provenance.ps1` PASS (dataflow_notes=2 summary_notes=1 lint_warnings=2);
    `o4_provenance.ps1` PASS (discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1);
    `o2_accounting.ps1` PASS (files=46 borrow_lines=210 scope_lines=68).
  - Golden after re-bless: Win64 1 204 fixtures / 14 250 checks / 0 failures; Linux
    1 220 fixtures / 14 432 checks / 0 failures (`GOLDEN_LINUX_EXIT=0`).
- **Gaps queued for Y1** (`PLAN.md` §6; fixtures `selfhost/z2/g*`, `t05`/`t07`):
  implicit bool->int32 (`g01`), float literal->int32 (`g02`), non-const `T&` bound to a
  rvalue returned by `get(1)` (`g03`), move across a loop backedge (`g04`), reference
  field in struct (accepted; LLVM emits a mismatched store) (`g05`), constant division by
  zero not diagnosed (`g06`), array field rejected by parser (`g07`), `break`/`continue`
  outside a loop accepted (empty `ret void` body) (`t05`/`t07`), parser EOF error
  reported at `0:0` (`p02`).
- **Unchanged**: A/B1/B2/C1/C2 semantics, `AFunction` 272 B / `HFunction` 184 B,
  `rt.obj`/`rt.o` byte-identical, no version bump/tag/seed.

## Z2.1 in 0.7.5 - lifetime fixes from the independent Z2 audit

- **Scope**: the High/Medium lifetime findings from the Gemini/Antigravity audit of Z2
  (grouped as `Z2.1` under the 0.7.5 rules, PLAN.md 6). No version bump/tag/seed.
- **Fixes** (`selfhost/mir/mir_builder.vyn`, current tree):
  1. `sc_ext_` side-table per scope (allocated with `sc_*`, resized and zeroed in
     `declare`) + `local_ext`/`mark_local_ext`: a reference local initialized from an
     external place (reference/pointer parameter, `this`, dereference, pointer field)
     aliases storage that outlives the frame.
  2. `check_return` bare ident: the local is classified before a same-named parameter
     (the old `loc && !par` let a local shadowing a reference parameter dangle), and a
     local with `local_ext` escapes instead of being treated as Local.
  3. `place_is_external` (walk Index/Member, stop at a base with `ptr_depth > 0`; root
     IdentRef local `local_ext` / param `!is_byval_param`; `this`; `*p`; call returning
     ref/ptr), `place_is_temp` (chain root is a call returning by value or another
     non-place), `synth_ret_danger` (3 = local/by-value parameter, 5 = temporary place,
     0 = may escape; handles ternary recursively and chains when `allow_chain`).
  4. `check_ref_binding`: `place_is_temp` clears `place` for `make().x`; `check_return`
     chain/ternary synthesis rejects with the new message `returning a reference to a
     temporary value (dangling reference)` (kind 5, no `MExpr` field change).
  5. `st_decl`: after `declare`, `place_is_external(ii)` marks `local_ext` (Med8 FP:
     `int32& r = x; return r;` accepted; `int32& r = p.x;` with local `p` still rejected).
  6. `s.p[0]` through a pointer field of a by-value struct stops the chain at
     `ptr_depth > 0` and is accepted again (Med7 FP).
- **Pin fixture**: `selfhost/corpus/mir/lifetime/z21_lifetime_gaps.vyn` (negative + positive,
  10 new records); golden Win64/Linux re-bless `-Reason I9` (+1 fixture).
- **Bootstrap**: Win64 stage1 == stage2 == self-link
  `1618A27A0B45A43A4697BE7B59F395C6863D97650BDFF504D21B572CE2D04244` (38 946 816 B); Linux
  `/tmp/z21_linux_build/h97_bootstrap_Ko4EPN`: stage1 == stage2 == self-link
  `709C00F5AB13EAA4AAC7512E0BB8BC5295C6BF200CC09D21BCDD393B930D3CFC` (1 412 544 B).
- **Gates** (Win64, driver = same stage1):
  - `o0_audit.ps1 -Check`: **CHECK OK**; blocks 2 177 (selfhost 2 101 + std 76), logical
    51 167, unsafe_lines 21 472, unverified_lines 1 072, coverage 58.04 %.
  - `audit_unsafe.ps1` corpus: `sites=450 files=1221 failed=439 diagnostics=439 errors=0
    crashed=0 A=427 B1=37 B2=0 C1=0 C2=0`.
  - `z2_audit.ps1`: 105 rows, 96 pass, 0 fail, 9 gap; `i8_provenance.ps1` PASS
    (dataflow_notes=2 summary_notes=1 lint_warnings=2); `o4_provenance.ps1` PASS
    (discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1); `o2_accounting.ps1` PASS
    (files=47 borrow_lines=213 scope_lines=69).
  - Golden: Win64 1 205 fixtures / 14 261 checks / 0 failures; Linux 1 221 fixtures /
    14 443 checks / 0 failures.
- **Unchanged**: A/B1/B2/C1/C2 semantics, `AFunction` 272 B / `HFunction` 184 B,
  `rt.obj`/`rt.o` byte-identical, no version bump/tag/seed.

## Z2.2 in 0.7.5 - borrow/alias fixes from the independent Z2 audit

- **Scope**: the High/Medium borrow/alias findings from the Gemini/Antigravity audit of Z2
  (grouped as `Z2.2` under the 0.7.5 rules, PLAN.md 6). No version bump/tag/seed.
- **Fixes** (`selfhost/mir/mir_builder.vyn`, `selfhost/hir/hir_builder.vyn`, current tree):
  1. `ex_assign` walks `place_root_var(li)` and calls `check_assign_borrow`: assigning or
     compound-assigning a member/element of a borrowed variable is rejected (`cannot assign
     to 'p' — it is mutably borrowed`).
  2. Call-site checks in `ex_call` for reference parameters: each reference argument is
     checked with `check_call_borrow_l` (skipped for an active reference, which is a
     reborrow), and each pair of reference arguments where at least one is mutable is
     checked with `check_call_alias_l` + `place_same` + `expr_same` + `canon_root_l`
     (`cannot pass 'x' as multiple references when at least one is mutable`; `cannot pass
     'x' by mutable reference — it is already borrowed mutably` / `... by reference — it is
     already borrowed mutably`). A non-const method call passes its receiver as a mutable
     reference, so `p.bump()` on a borrowed `p` is rejected too (Med12). All of this runs
     inside `unsafe`; `unverified` only emits a B1 audit site.
  3. Cast/deref does not launder an alias: `check_return` strips a cast (kind 19) only when
     the result is a reference; `check_ref_binding` accepts only places (ident/this/member/
     index/deref/call returning ref/cast of a place), so `&x` cannot bind to `int32*&`;
     `st_decl` place branch (`ik == 8 || 12 || 13 || 19`) uses `place_root_var` and
     `check_bind_strict_l` for ik 8/19; `place_is_temp` strips cast kind 19.
  4. `move(r)` on a reference consumes the reference **handle** `r`: `r` becomes moved-out
     (`use of moved-out variable 'r'`), `x` stays valid (Med9).
  5. A user-defined `move` shadows the builtin: HIR requires `count_fns("move") == 0 &&
     find_template("move") < 0`; MIR `is_move` requires `find_hfn_l(sval_l, an) < 0`.
  6. Compiler-synthesized destructor calls (scope exit/return, `name_is_dtor`) are not user
     call sites: they skip the call-site borrow/alias checks, and `scan_expr_uses` ignores
     destructor arguments so NLL-lite does not stretch a reference's last use to the end of
     the scope (fixes corpus 236/237/238/248/249).
  7. No duplicate diagnostic: when a call-site check reported a conflict for a reference
     argument, binding the call's reference result does not report the conflict again
     (`i04_call_ref_conflict_err` and `i9_borrow_graph` emit one error, at 7:19 / 58:19).
- **Language rules pinned in Z2.2**: mutable call argument is allowed while only immutable
  references to the same variable are alive (valid corpus `248_std_unique_ptr.vyn`:
  `io::println("{} {} {}", r.get(), cr, rr)`); a const+mutable pair on the same place is still
  rejected by `check_call_alias_l`, and mutable/const aliasing in bindings/assignments stays
  strict. Documented in `spec/ownership.md` 3.5.
- **Pin fixtures**: new `selfhost/corpus/mir/lifetime/z22_borrow_gaps.vyn` (negative +
  positive); `selfhost/corpus/hir/move/30_builtin_beats_user_function.vyn` updated to the
  Z2.2 rule (user-defined `move` wins, exit 0); `selfhost/corpus/mir/lifetime/i9_borrow_graph.vyn`
  now reports the call-site error at 58:19 as well; `selfhost/z2/manifest.txt` `i04` rows use
  the 7:19 message. Golden Win64/Linux re-bless `-Reason I9` for `30_builtin_beats_user_function.vyn`,
  `i9_borrow_graph.vyn`, `z22_borrow_gaps.vyn`: Win64 1 206 / 14 272 / 0, Linux 1 222 / 14 454 / 0.
- **Bootstrap**: Win64 stage1 == stage2 == self-link
  `9E2036E8BDE2866768211F8881EB1A01B9465AAE0886D29250C73092F19386B5` (38 958 080 B); Linux
  `/tmp/z22_linux_build/h97_bootstrap_N8liYw`: stage1 == stage2 == self-link
  `23B7713DC294C6A468EF43D458D1D60771C5ABDED0368191B003752E4D0E2333` (1 421 224 B).
- **Gates** (Win64, driver = same stage1):
  - `o0_audit.ps1 -Check`: **CHECK OK** after rebaseline; blocks 2 207 (selfhost 2 131 + std
    76), logical 51 580, unsafe_lines 21 582, unverified_lines 1 072, coverage 58.16 %.
  - `audit_unsafe.ps1` corpus: `sites=457 files=1222 failed=439 diagnostics=439 errors=0
    crashed=0 A=428 B1=43 B2=0 C1=0 C2=0`.
  - `z2_audit.ps1`: 105 rows, 96 pass, 0 fail, 9 gap; `i8_provenance.ps1` PASS
    (dataflow_notes=2 summary_notes=1 lint_warnings=2); `o4_provenance.ps1` PASS
    (discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1); `o2_accounting.ps1` PASS
    (files=48 borrow_lines=231 scope_lines=75).
  - Golden: Win64 1 206 fixtures / 14 272 checks / 0 failures; Linux 1 222 fixtures / 14 454 checks / 0 failures.
- **Unchanged**: A/B1/B2/C1/C2 semantics, `AFunction` 272 B / `HFunction` 184 B,
  `rt.obj`/`rt.o` byte-identical, no version bump/tag/seed. Low14 (whole-root borrowing)
  and Low15 (HIR abort hides MIR borrow diagnostics) are queued in `Y1` (PLAN.md 6).



## Z2.3 in 0.7.5 - const/rvalue reference binding fixes from the independent Z2 audit

- **Scope**: the High/Medium const/rvalue findings from the Gemini/Antigravity audit of Z2
  (grouped as `Z2.3` under the 0.7.5 rules, PLAN.md 6). No version bump/tag/seed.
- **Fixes** (`selfhost/mir/mir_builder.vyn`, current tree):
  1. A mutable reference cannot bind to a const place (const local, const array element,
     const member, `const T&` parameter): `check_const_bind_l` emits `cannot bind a mutable
     reference to a const value` (in `unverified` an audit B1 site `mutable reference bound
     to a const value`). `st_decl` runs it for a non-const ref binding whose init is a
     non-temporary place; `ex_call` runs it for a non-const reference parameter.
  2. A non-const reference parameter rejects a temporary rvalue (`set(1)`,
     `take(make_p().x)`, `p.bump_by(1)`, `int32& r = get(1);`): `expr_is_rvalue_arg_l` +
     `check_rvalue_ref_l` emit `cannot bind a temporary value to a non-const reference`
     (audit B1 `mutable reference bound to a temporary value`). The receiver `this` of a
     method is exempt from the rvalue rule (`make_p().bump()` stays valid) but still gets
     the const check. `const T&` parameters still accept const places and rvalues.
  3. MIR overload resolution now ranks same-name same-arity HIR candidates against the
     argument types (`rank_hfn_call_l`, first wins ties) and `find_hfn_l(name, an, argstart)`
     picks the best candidate, so `f(int32&)` / `f(const int32&)` resolves as in HIR
     instead of always taking the first candidate.
- **Pin fixtures**: new `selfhost/corpus/mir/lifetime/z23_const_rvalue_ref.vyn` (8 negative
  cases + positive cases); `selfhost/z2/manifest.txt` `g03_call_ref_rvalue_err/hir` moves
  from gap to `err` at 5:19 with `cannot bind a temporary value to a non-const reference`.
  Golden Win64/Linux re-bless `-Reason I9` (+1 fixture, +10 records): Win64 1 207 fixtures /
  14 283 checks / 0 failures; Linux 1 223 fixtures / 14 465 checks / 0 failures.
- **Bootstrap**: Win64 stage1 == stage2 == self-link
  `35CEDE1A6382946C20EDF3BA4266851B4307352B00AD6895EA624CA4A651A4A9` (38 960 640 B); Linux
  `/tmp/z23_linux_build/h97_bootstrap_C2BWJl`: stage1 == stage2 == self-link
  `58C91B7C98E683756EE26B868DD4309E97D38FEB3C59C0EDD1526B3C49691AA2` (1 425 576 B).
- **Gates** (Win64, driver = same stage1):
  - `o0_audit.ps1 -Check`: **CHECK OK** after rebaseline; blocks 2 214 (selfhost 2 138 + std
    76), logical 51 759, unsafe_lines 21 619, unverified_lines 1 072, coverage 58.23 %.
  - `audit_unsafe.ps1` corpus: `sites=457 files=1223 failed=440 diagnostics=440 errors=0
    crashed=0 A=428 B1=43 B2=0 C1=0 C2=0`.
  - `z2_audit.ps1`: 105 rows, 97 pass, 0 fail, 8 gap; `i8_provenance.ps1` PASS
    (dataflow_notes=2 summary_notes=1 lint_warnings=2); `o4_provenance.ps1` PASS
    (discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1); `o2_accounting.ps1` PASS
    (files=49 borrow_lines=248 scope_lines=80).
  - Golden: Win64 1 207 fixtures / 14 283 checks / 0 failures; Linux 1 223 fixtures /
    14 465 checks / 0 failures.
- **Unchanged**: A/B1/B2/C1/C2 semantics, `AFunction` 272 B / `HFunction` 184 B,
  `rt.obj`/`rt.o` byte-identical, no version bump/tag/seed. `const int32& a = 1;` still
  reports `binding a reference to a temporary value (dangling reference)` (existing
  `check_ref_binding` behaviour).

## Z2.4 in 0.7.5 - Z2 audit runner, manifest and docs hardening (independent Z2 audit)

- **Scope**: Med13 + Low16 + Low17 from the Gemini/Antigravity audit of Z2. No compiler,
  golden or bootstrap changes; no version bump/tag/seed.
- **Runner hardening** (`selfhost/z2_audit.ps1`):
  - fails before running any driver on duplicate `id` or duplicate `(file, mode)`;
  - `expect=err` compares the diagnostic `file` field with the row's fixture (relative
    or absolute path) and fails on warnings or non-diagnostic lines that look like
    error/crash text (`c` mode: any non-diagnostic line; `hir`/`mir`/`llvm`: dump lines
    printed before the error are allowed);
  - `expect_detail` is split on `;;` instead of `||` so regexes can use alternation;
  - mode `c` requires a non-empty object file when `ok` and no object file when `err`;
  - self-test (temporary manifest edits, restored): duplicate id, duplicate (file, mode),
    wrong expected line and wrong output pin all exit 1.
  - 31 `ok` hir/mir/llvm rows pin the complete driver output (`\A...\z`); 4 `c` rows leave
    the detail empty and are checked by the object-file rule.
- **Manifest** (`selfhost/z2/manifest.txt`): `a04/llvm`, `b09/llvm`, `n01/llvm` renamed to
  `a04_raw_ops_unsafe_ok/llvm`, `b09_member_ref_bind_ok/llvm`,
  `n01_bounds_unsafe_llvm_ok/llvm`. `p02_unclosed_brace/hir` moved from `err` to `gap`
  (`exit=1`, note Y1 parser EOF reported at 0:0). Notes for `c03`/`c04` now state that
  builtin `move` only accepts identifiers, so `move(42)`/`move(s.v)` falls through to
  ordinary lookup and reports `undeclared identifier 'move'`.
- **Docs (Low17)**: removed the duplicated `- **Tài liệu**:` line in `CHANGELOG.md` (I7)
  and the stray backticks in the Z2.2 gate line; `spec/ownership.md` section 3.5 now
  states that the by-value parameter root IdentRef goes through the `ek == 6` branch and
  records the `s.p[0]` false positive as accepted via stopping the chain at a base with
  `ptr_depth > 0`.
- **Result**: `z2_audit.ps1 -Driver <stage1> -VymDir <std-vym>` -> **105 rows, 96 pass,
  0 fail, 9 gap (known Y1)** (8 gaps + `p02`). `o0_audit.ps1 -Check` CHECK OK (blocks
  2 214 unchanged). Golden Win64 1 207 fixtures / 14 283 checks / 0 failures, Linux 1 223
  fixtures / 14 465 checks / 0 failures; bootstrap Win64 `35CEDE1A...` / Linux
  `58C91B7C...` unchanged.

## Z2.5 in 0.7.5 - second-round audit compiler fixes (6 findings) + review round 3 follow-ups

- **Scope**: the 6 compiler findings of the second-round independent audit (Luna/Codex and
  Gemini/Antigravity) plus the follow-up findings from the third review round (borrow probe
  `&x`, function-scoped pointer origin, `this`/pointer receiver, pointer place forms,
  const through pointer base, const return in `unverified`). Grouped as `Z2.5` under the
  0.7.5 rules, PLAN.md 6. No version bump/tag/seed.
- **Fixes** (`selfhost/mir/mir_builder.vyn` + `selfhost/hir/hir_builder.vyn`):
  1. Const-drop return: `hir_expr_const` + `build_return` (HIR) and `expr_const_l` +
     `check_return` (MIR) reject returning a const place/value as `T&`
     (`cannot return a mutable reference to a const value`), looking through casts,
     ternaries, members and elements; `const T&` returns still accept const places.
  2. Parent/child alias at call sites: `place_contains_l` + `place_overlap_l` reject
     `g(p, p.x)`, `g(p.x, p)`, `p.m(p.x)`, `g(p.q, p.q.z)` when at least one side is
     mutable; sibling members (`g(p.x, p.y)`) stay accepted.
  3. Raw pointer deref alias: `ptr_origin_root_l` + `place_root_var_origin` trace `*p`
     back to the pointee's origin variable and strict-check its live borrows (`int32& a = x;
     unsafe { int32* p = &x; int32& b = *p; }` rejected; `*p = 2` still accepted through
     non-origin `place_root_var`).
  4. Ternary cast return: `synth_ret_danger`/`check_return` strip casts in ternaries so
     `return c ? (int32&)x : y;` is rejected at MIR instead of leaking to `--llvm`.
  5. Cast rvalue argument: `expr_is_rvalue_arg_l` treats a reference cast `(int32&)x` as an
     rvalue, so `set((int32&)x)` / `set((int32&)const_param)` are rejected.
  6. Const through cast at binding: `st_decl` + `expr_const_l` reject
     `const int32 x = 1; unsafe { int32& r = (int32&)x; }`.
- **Review round 3 follow-ups**:
  - `check_borrow_probe` + `keep` parameter of `check_borrow_p`: the `&x` probe creates no
    borrow node and prints no trace (`check_borrow`/`reborrow_into` pass `keep=1`), so
    `int32* p = &y; int32& b = *p;` and `set(*p)` are accepted while a live `int32& a = x`
    still conflicts.
  - `fn_inst_start_` + binding-id comparison (`MExpr.b` of `ex_ident`/`ex_this`, stores
    only after `init_pos`): `ptr_origin_root_l` scans only the current function and matches the
    exact binding, so a same-name `p` in an earlier function/block no longer masks the alias.
  - `check_call_alias_l` falls back to `'this'` when `name_l == 0` and `ex_call` unwraps
    an arrow-member receiver to its base pointer for a `this` parameter: `this.m(this.x)`,
    `g(this.x, this.x)`, `pp->m(pp->x)` are rejected.
  - `place_root_var_core` resolves `p[0]`/`p->x` through `ptr_origin_root_l`, handles
    ternary `c ? p : q` branches and chains up to 64 pointers; `place_is_ptr_deref_l` makes
    `st_decl` use `check_bind_strict_l` for pointer-deref places (`p[0]`, `p->x`,
    `*(c ? p : q)`, >16-link pointer chains).
  - `expr_const_l`/`hir_expr_const` stop at a base with `ptr_depth > 0`: a const struct's
    pointer member (`s.p[0]`, `s.q->v`) is not const, while `const Q* p` -> `p->v` is still
    rejected.
  - `build_return` adds `unverified_depth_ == 0` so the HIR const-drop check is suppressed in
    `unverified` like the MIR check (`int32& f(const int32& p) { unverified { return p; } }`).
- **Pin fixtures**: golden corpus `selfhost/corpus/mir/lifetime/z25_audit_round2.vyn` (9 MIR
  errors + positive cases); `selfhost/z2/z25_*` (8 first-round fixtures +
  `z25_deref_probe_ok`, `z25_const_ptr_deref_ok`, `z25_unverified_const_return_ok`,
  `z25_ptr_deref_scope_alias_err`, `z25_this_place_alias_err`, `z25_ptr_place_alias_err`,
  `z25_ptr_chain_alias_err`, `z25_ptr_receiver_alias_err`); manifest 146 rows.
- **Bootstrap**: Win64 stage1 == stage2 == self-link
  `454E0EA842DC89FF7C43FE2F29E4283AA14FB1E9480FB193813B289D0E4DA15E` (38 963 200 B); Linux
  `/tmp/z25_linux_final2/h97_bootstrap_NWF1Bd`: stage1 == stage2 == self-link
  `ED30A33FED808B7D46CF8033EAD479EB5C17EBB42E94C897BF6C7CE4DAAF5BD2` (1 426 136 B).
- **Gates** (Win64, driver = same stage1):
  - `o0_audit.ps1 -Check`: **CHECK OK** after rebaseline; blocks 2 233 (selfhost 2 157 + std
    76), logical 52 059, unsafe_lines 21 692, unverified_lines 1 072, coverage 58.33 %.
  - `audit_unsafe.ps1` corpus: sites=497 files=1224 failed=435 diagnostics=435 errors=0 crashed=0 A=473 B1=24 B2=0 C1=0 C2=0
  - `z2_audit.ps1`: 142 rows, 133 pass, 0 fail, 9 gap; `i8_provenance.ps1` PASS
    (dataflow_notes=2 summary_notes=1 lint_warnings=2); `o4_provenance.ps1` PASS
    (discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1); `o2_accounting.ps1` PASS
    (files=50 borrow_lines=253 scope_lines=82).
  - Golden: Win64 1 208 fixtures / 14 294 checks / 0 failures; Linux 1 224 fixtures /
    14 476 checks / 0 failures (re-bless `-Reason I9 -Fixture "z25_audit_round2.vyn"`).
- **Unchanged**: A/B1/B2/C1/C2 semantics, `AFunction` 272 B / `HFunction` 184 B,
  `rt.obj`/`rt.o` byte-identical, no version bump/tag/seed.

## Z2.6 in 0.7.5 - Z2 manifest/runner notes cleanup

- **Scope**: documentation and manifest cleanup after the second audit round. No
  compiler, golden or bootstrap changes; no version bump/tag/seed.
- **Runner notes** (`selfhost/I_NOTES.md`): the Z2 section now describes the hardened
  `z2_audit.ps1` from Z2.4: pre-run failure on duplicate ids / (file, mode) rows;
  `;;`-separated regexes; `err` fails on warnings or unknown error/crash lines, requires
  the diagnostic `file` to match the row fixture, and checks no object file in mode `c`;
  `c ok` requires a non-empty object file; no more "warnings ignored".
- **Manifest** (`selfhost/z2/manifest.txt`): line 4 header now says
  `c ok detail empty (object checked); c err giữ line:col:regex`; id
  `g03_call_ref_rvalue_gap/hir` renamed to `g03_call_ref_rvalue_err/hir` (fixture name
  `g03_call_ref_rvalue_gap.vyn` unchanged; id references updated).
- **Result**: `z2_audit.ps1 -Driver <stage1> -VymDir <std-vym>` -> **142 rows, 133 pass,
  0 fail, 9 gap (known Y1)**. Golden Win64 1 208 fixtures / 14 294 checks / 0 failures,
  Linux 1 224 / 14 476 / 0; bootstrap Win64 `454E0EA8...` / Linux `ED30A33F...`
  unchanged.

## Z2.7 in 0.7.5 - third audit round fixes (8 findings in MIR/HIR lifetime checks)

- **Scope**: fix the 8 findings of the independent round-3 audit (Gemini/Antigravity;
  7 soundness bugs + 1 false positive), all reproduced locally with the official driver
  before touching the code. No change to the Z2.2 call-site mut-vs-shared rule, to the
  Y1 gaps, or to ABI/rt.*; no version bump/tag/seed.
- **Call-site alias through pointer/member/deref/ternary places** (`mir_builder.vyn`,
  `origins_into`/`ptr_origins_l`/`place_origins_l`/`place_overlap_l`/`place_overlap_deref_l`
  + normalized place paths `path_overlap_l`/`path_reverse_steps_l`): each place is
  reduced to the **union of all its origins** (canonical variable root / `this`, through
  deref, member/index and every ternary branch, transparent casts; path stored root->leaf)
  and every pair of origins is compared for overlap. Fixes `f(x, *p)`, `f(p[0], *p)`,
  `g(s, ps->x)`, `g(p.q, p.q.z)`, `set(*p, x)`, `set(*p, y)`, `ay = 3; b = 4;` on a
  ternary pointer. Distinct ternary roots (`c ? &w : &x` vs `c ? &y : &z`) stay accepted.
- **Pointer receiver** (`ex_call` + `place_overlap_deref_l`): `pp->m(...)` now takes the
  receiver pointee `*pp` (deref depth 1) as `this`, so `pp->m(s)`, `pq->n(p.q.z)`,
  `pq->n(pq2->q.z)` are rejected; it no longer confuses the pointee with the variable `pp`,
  so the false positive `pp->m(pp)` (passing the pointer variable itself to `S*&`) is
  accepted again.
- **Const pointee through casts/deref/index** (`ptr_const_l`/`expr_const_l` +
  `hir_ptr_const`/`hir_expr_const`): const tracking no longer stops at a base with
  `ptr_depth > 0` when the expression walks through casts, ternary, deref and indexing;
  `*(int32*)s.p` and `((int32*)s.p)[0]` on a `const int32*` field are rejected for `T&`
  (mutable pointer fields and const returns stay accepted).
- **Depth limits**: pointer origin/place chains now resolve up to 256 links (was 64), so a
  66-link chain still reaches `x`; const cast/ternary chains now run to depth 128 (was
  32) in both MIR and HIR, so 33-level casts and 34-level ternaries are still rejected.
- **Pin fixtures**: golden corpus `selfhost/corpus/mir/lifetime/z27_audit_round3.vyn`
  (7 MIR diagnostics + positive cases; HIR-stage const-return cases live in the z27
  fixtures so HIR does not abort before the MIR checks run); 9 fixtures `selfhost/z2/z27_*`
  (8 negative + `z27_ptr_receiver_param_ok.vyn` positive); manifest 165 lines / 161 rows
  = **152 pass, 0 fail, 9 gap (known Y1)**.
- **Golden** (re-bless `-Reason I9 -Fixture "z27_audit_round3.vyn"`): Win64 **1 209
  fixtures / 14 305 checks / 0 failures**; Linux **1 225 / 14 487 / 0**.
- **Bootstrap** (official, stage0 = previous 0.7.5 stage1): Win64 stage1 == stage2 ==
  self-link `A593D0A058CA610BD71AFD4C470A1855DD5247D7A2F1A1EFD436F8539D77B79C`
  (38 966 272 B); Linux `D9F7AA8650CB150867D6F24CD29DAA4ECC8D4D44693639172C25DD4E867C610D`
  (1 435 016 B).
- **Gates** (Win64, driver = same stage1):
  - `o0_audit.ps1 -Check`: CHECK OK after rebaseline; blocks 2 259 (selfhost 2 183 + std 76),
    logical 52 431, unsafe_lines 21 806, unverified_lines 1 072, coverage 58.41 %.
  - `z2_audit.ps1`: 161 rows, 152 pass, 0 fail, 9 gap.
  - `i8_provenance.ps1` PASS (dataflow_notes=2 summary_notes=1 lint_warnings=2);
    `o4_provenance.ps1` PASS (discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1);
    `o2_accounting.ps1` PASS (files=51 borrow_lines=261 scope_lines=85).
  - `audit_unsafe.ps1`: sites=592 files=1225 failed=436 diagnostics=436 errors=0 crashed=0 A=568 B1=24 B2=0 C1=0 C2=0
- **Unchanged**: Z2.2 call-site rules, Low14/Low15 and Y1 gaps, `rt.obj`/`rt.o`,
  `AFunction` 272 B / `HFunction` 184 B, no version bump/tag/seed.

## Z2.8 in 0.7.5 - fourth audit round fixes (8 soundness findings + 3 follow-up false positives)

- **Scope**: fix the fourth-round audit findings (Gemini/Antigravity), all reproduced
  locally with the official driver before touching the code. No change to the Z2.2
  call-site mut-vs-shared rule, to the Y1 gaps, or to ABI/rt.*; no version bump/tag/seed.
- **Canonical pointer roots / double pointers** (`path_add_canon_roots_l`,
  `check_call_borrow_roots_l`, `bind_ref_source_l`): places reached through a double
  pointer (`**pp`) now resolve to the same canonical root as the aliased variable, so
  `g(x, **pp)`, `int32& b = **pp` (second mutable reference) and `(*pp)->m(s)` are
  rejected. `st_decl` uses `bind_ref_source_l` for all three binding branches.
- **Multi-origin references** (`release_early`): a reference whose place has several
  origins releases every adjacent borrow of the same `ref_var`, so re-borrowing either
  ternary branch (`int32& ax = x` / `int32& ay = y` after `int32& b = *p`) is rejected
  instead of a false positive.
- **Origin base offsets / ternary receivers** (`origins_var_l`/`origins_into`, base
  offset plus deref mode 1): receiver places through pointer expressions and both
  ternary branches are checked (const receiver `pp->mc(c ? s : t)` is rejected when
  the callee mutates the other branch).
- **Const through multi-origin/ternary places** (`mconst_c = expr_const_l(mi_c, 0)`):
  a const reference bound from a ternary pointer stays const at call sites
  (`gc(b, x)` / `gc(b, y)` rejected).
- **Pointer subscript vs member paths** (`place_path_l` kind 12 skips the index step
  when base and index are both 0): `p[0]` shares the path of `*p`, so `gp(p[0], s.x)`,
  `gp(p[0], p->x)` and `g((*p).x, p[0].x)` are rejected.
- **Wide ternary roots** (place path layout: roots `p[0]/p[1+2i]`, steps
  `p[129]/p[130+2i]`, overflow `p[386]`; root dedup cap 64, step cap 128;
  `path_overlap_l` new offsets + conservative overflow): a 17-root ternary
  (`g(*p, x17)`) is still rejected instead of being cut at 16 roots.
- **Deep cast chains returning a local** (`check_return` guard 4096 instead of 64;
  `synth_ret_danger` loop guard 4096): a 65-cast chain returning a local `x` is
  rejected as a dangling reference.
- **Const pointee through pointer casts/arithmetic** (`ptr_const_l`/`expr_const_l`
  rewritten as iterative walks using `cs_pstk_`/`cs_stk_` stacks 1024*8, guard 100000,
  stack overflow conservatively returns true; binary `+`/`-` unwrap operands with
  `ptr_depth > 0`; HIR `hir_ptr_const`/`hir_expr_const` iterative with `he_stk_`/
  `hp_stk_`): `*(int32*)s.p`, `((int32*)s.p)[0]`, `((Q*)t.q)->x` and
  `*((int32*)s.p + 1)` stay const in call arguments and returns; deep cast/ternary
  chains on mutable references (`z28_deep_const_mut_ok`) stay accepted.
- **Receiver self-pair false positive** (`ex_call` skips the receiver/argument pair when
  `d1 == 1 && expr_same(e1, e2, 0) && hp[pstart_c + pi2].type.ptr_depth > 0`):
  `pp->p(pp)` after `pp = &t` and `h.p->p(h.p)` are accepted again.
- **Pin fixtures**: corpus `selfhost/corpus/mir/lifetime/z28_audit_round4.vyn` (11
  MIR diagnostics + positive cases) and 7 fixtures `selfhost/z2/z28_*` (5 negative:
  `z28_double_ptr_alias_err`, `z28_const_ptr_bind_err`, `z28_const_ptr_arith_ret_err`,
  `z28_ternary_wide_err`, `z28_ret_local_casts_err`; 2 positive:
  `z28_recv_ptr_param_ok`, `z28_deep_const_mut_ok`); manifest 180 lines / 176 rows =
  **167 pass, 0 fail, 9 gap (known Y1)**.
- **Golden** (re-bless `-Reason I9 -Fixture "z28_audit_round4.vyn"`): Win64 **1 210
  fixtures / 14 316 checks / 0 failures**; Linux **1 226 / 14 498 / 0**.
- **Bootstrap** (official, stage0 = previous 0.7.5 stage1): Win64 stage1 == stage2 ==
  self-link `4D95A7C7D3C88EF54A4F7371B3C0511B52B05EF72454EB4BB54BEDA211AA31BB`
  (38 967 808 B); Linux `713418E68EE6B8A5B3466ED95B178A101ADCCE516564F049A7B88474E72F92A7`
  (1 435 288 B).
- **Gates** (Win64, driver = same stage1):
  - `o0_audit.ps1 -Check`: CHECK OK after rebaseline; blocks 2 283 (selfhost 2 207 + std 76),
    logical 52 703, unsafe_lines 21 869, unverified_lines 1 072, coverage 58.51 %.
  - `z2_audit.ps1`: 176 rows, 167 pass, 0 fail, 9 gap.
  - `i8_provenance.ps1` PASS (dataflow_notes=2 summary_notes=1 lint_warnings=2);
    `o4_provenance.ps1` PASS (discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1);
    `o2_accounting.ps1` PASS (files=52 borrow_lines=261 scope_lines=85).
  - `audit_unsafe.ps1`: sites=725 files=1226 failed=437 diagnostics=437 errors=0 crashed=0 A=701 B1=24 B2=0 C1=0 C2=0
- **Unchanged**: Z2.2 call-site rules, Low14/Low15 and Y1 gaps, `rt.obj`/`rt.o`,
  `AFunction` 272 B / `HFunction` 184 B, no version bump/tag/seed.


## Z2.9 in 0.7.5 - fifth audit round fixes (12 findings)

- **Scope**: fix the fifth-round audit findings (Gemini/Antigravity), all reproduced locally
  with the official driver before touching the code (f09 did not reproduce and was not
  changed). No change to the Z2.2 call-site mut-vs-shared rule, to the Y1 gaps, or to
  ABI/rt.*; no version bump/tag/seed.
- **Shadowed reference early release** (`release_early` stops at the current scope/binding
  instead of walking back across `ars_`): releasing an inner shadowing `r` no longer
  releases the outer `r` of the same name, so `x = 99` and `int32& s = x` after the block
  are rejected (`cannot assign to 'x' — it is mutably borrowed`, `cannot create a second
  mutable reference to 'x' — only one mutable borrow at a time`).
- **Self-referential field with `skip_pair`** (`ex_call` only skips the receiver/argument
  pair when the receiver is a pointer that cannot contain the argument): `s.self->p(s.self)`
  after `s.self = &s` is rejected (`cannot pass 's' as multiple references when at least one
  is mutable`).
- **65-root ternary silently dropped** (`origins_add_l` sets the `p[386]` overflow flag
  when the 64-root cap is exceeded): `q = c ? p : &x65` over 64 roots is rejected again
  (`cannot pass 'x1' as multiple references...`).
- **Nested const shadow reborrow O(4^N)** (`bind_ref_source_l` and the multi-origin helpers
  only match the innermost binding in the same scope): 16 nested `const int32& r = r;` now
  run in linear time instead of hanging/exhausting memory.
- **Shadowed-reference false positive** (`path_add_canon_roots_l`,
  `check_call_borrow_roots_l`, `bind_ref_source_l` use the innermost binding):
  `reborrow_shadow` / `call_shadow` where inner `r` shadows outer `r` (y disjoint from x)
  are accepted again.
- **Pointer arithmetic erases alias** (`origins_into`/`place_root_var_core` unwrap binary
  `+`/`-`): `g(x, *(p + 0))`, `g(*(p + 0), *(p + 0))` and `int32& b = *(p + 0)` are
  rejected.
- **Const pointee lost through deref/index after a cast** (`ptr_const_l`/`expr_const_l` +
  HIR `hir_ptr_const`/`hir_expr_const` unwrap deref/index): `*(int32**)pp` and
  `((int32**)pp)[0]` stay const in returns (`cannot return a mutable reference to a const
  value`, HIR+MIR) and call arguments (`cannot bind a mutable reference to a const value`,
  MIR).
- **Pointer reassignment not updating origins** (`origins_var_l` + `var_orig_` track both
  `*pp = &y` and `p = &y`): `g(y, *p)` after `*pp = &y`/`p = &y` and `int32& b = *p` after
  `*pp = &y` are rejected.
- **`this` is its own borrow origin** (`origins_into`/`place_root_var_core` add `this`;
  `st_decl`/`this_name_` track the binding): `int32& a = this.x; int32& b = this.x`,
  `this.x = 99`, `this.m(a)` and `S& r1 = this; S& r2 = this` are rejected.
- **Compound assignment / `++`/`--`** (HIR `build_assign` compound branch + `build_unary`
  const check; MIR `ex_unary` uses `place_root_var`, `ex_assign` sets `in_assign_lhs_` only
  for plain `=`, `st_exprstmt` checks UAM for compound): `x += 1`/`++x` on const or
  moved-out variables are rejected, `++s.x` on a borrowed member reports `cannot assign to
  's' — it is mutably borrowed`.
- **Temporary and indirect-local returns escaping as dangling** (`synth_ret_danger`/
  `check_return` handle literals, binaries, by-value calls and non-reference ternaries;
  `st_exprstmt` updates the lifetime for member/deref/ternary LHS): `return 1` and
  `return c ? make_int() : p` report `returning a reference to a temporary value (dangling
  reference)`; `*pp = &x; return *p` and `s.p = &x; return s.p[0]` report `returning a
  reference to a local variable (dangling reference)`.
- **Pin fixtures**: corpus `selfhost/corpus/mir/lifetime/z29_audit_round5.vyn` (24 MIR
  diagnostics + positive cases) and 13 fixtures `selfhost/z2/z29_*` (11 negative:
  `z29_release_shadow_err`, `z29_self_ref_field_err`, `z29_ternary_65_err`,
  `z29_ptr_arith_alias_err`, `z29_const_cast_return_err`, `z29_const_cast_call_err`,
  `z29_indirect_ptr_reassign_err`, `z29_this_borrow_err`, `z29_const_compound_err`,
  `z29_inc_borrowed_member_err`, `z29_ret_temp_indirect_err`; 2 positive:
  `z29_reborrow_shadow_const_ok`, `z29_shadowed_ref_ok`); manifest 206 lines / 202 rows =
  **193 pass, 0 fail, 9 gap (known Y1)**.
- **Golden** (re-bless `-Reason I9`: `11_compound_assign_no_reinit.vyn` modes
  `ast,hir,mir,llvm,c`, `274_own_type_pointer.vyn` mode `mir`, `z29_audit_round5.vyn` full
  modes): Win64 **1 211 fixtures / 14 327 checks / 0 failures**; Linux **1 227 / 14 509 / 0**.
- **Bootstrap** (official, stage0 = previous 0.7.5 stage1): Win64 stage1 == stage2 ==
  self-link `6F9C572A92738D510A921DC77D7F3ACD76C42EA1CB0B3D93855CE3EA8A4932B4`
  (38 970 880 B); Linux `7648036C753DC43A655EB2ADD605CB2BB676A259C5E5EE745A6A94428B3AF8BB`
  (1 439 512 B).
- **Gates** (Win64, driver = same stage1):
  - `o0_audit.ps1 -Check`: CHECK OK without rebaseline; blocks 2 309 (selfhost 2 233 + std 76),
    logical 53 029, unsafe_lines 21 965, unverified_lines 1 072, coverage 58.58 %.
  - `z2_audit.ps1`: 202 rows, 193 pass, 0 fail, 9 gap.
  - `i8_provenance.ps1` PASS (dataflow_notes=2 summary_notes=1 lint_warnings=2);
    `o4_provenance.ps1` PASS (discard_lines=2 chain='b <- a <- r' expr=1 drop_exit=1);
    `o2_accounting.ps1` PASS (files=53 borrow_lines=280 scope_lines=90).
  - `audit_unsafe.ps1`: sites=806 files=1227 failed=444 diagnostics=444 errors=0 crashed=0 A=783 B1=23 B2=0 C1=0 C2=0
- **Unchanged**: Z2.2 call-site rules, Low14/Low15 and Y1 gaps, `rt.obj`/`rt.o`,
  `AFunction` 272 B / `HFunction` 184 B, no version bump/tag/seed.

## Release 0.7.5

- **Bump**: `selfhost/app/buildinfo.vyn:19`, `selfhost/build.ps1:52` (plus
  comment) and `selfhost/build.sh:71` (plus usage comment) now stamp `0.7.5`.
- **Seeds refreshed from the 0.7.5 tree on `ed9a74d`** (built with the Z2.9
  stage 1 compilers as stage 0; both report `vyn 0.7.5 (ed9a74d5dfb2)`):
  - Win64 `selfhost/bootstrap/vyn-stage0.exe`:
    `0330376BF861682DD995956238546813361F05F8E0A76FA86E30391D16839822`
    (38 970 880 B).
  - Linux `selfhost/bootstrap/linux/vyn-stage0`:
    `809F673F66EADED6E0BFFB351E51D7985A7EF2D1F529A90B434A430D19DC4D63`
    (1 439 512 B).
  - `.sha256` files and `selfhost/bootstrap/README.md` updated.
- **Final gates on the bump tree with the new seeds**:
  - Win64 `build.ps1 -SelfLink -Golden`: bootstrap PASS, stage1 == stage2 ==
    self-link `0330376B…`, golden **1 211 fixtures / 14 327 checks / 0
    failures**.
  - Linux `build.sh --self-link --golden`: bootstrap PASS, stage1 == stage2
    == self-link `809F673F…`, golden **1 227 fixtures / 14 509 checks / 0
    failures**.
  - `check_repro.ps1`: **REPRO PASS** (91 artifacts: 46 object + 42 `.vym` +
    3 executable; stage 1 `0330376B…`).
  - `i8_provenance.ps1`: **I8 PROVENANCE PASS** (`dataflow_notes=2
    summary_notes=1 lint_warnings=2`); `o4_provenance.ps1`: **O4 PROVENANCE
    PASS`; `o2_accounting.ps1`: **O2 ACCOUNTING PASS** (`files=53
    borrow_lines=280 scope_lines=90`).
  - `o6a_abi` **87/87**; `o6a_interop` **13/13**; `o6b_m1` **PASS**
    (`constants=40 structs=11 triple=x86_64-unknown-linux-gnu elf=ok
    win64_default=ok`); `o6b_m3` **PASS** (`layout_constants=62 structs=29
    globals=61 thunks=3 mangle=17 interop_lines=20`); `i11_binding` **PASS**
    4 toolchains (win64-clang++, win64-msvc, linux-clang++, linux-g++).
  - `audit_unsafe.ps1` (corpus): `sites=806 files=1227 failed=444
    diagnostics=444 errors=0 crashed=0 A=783 B1=23 B2=0 C1=0 C2=0`;
    `o0_audit.ps1 -Check` **CHECK OK** (coverage **58.58 %**, logical=53029,
    unsafe_lines=21965, unverified_lines=1072, blocks 2 309 = selfhost 2 233 +
    std 76; no rebaseline); `z2_audit.ps1`: **202 rows, 193 pass, 0 fail, 9 gap
    (known Y1)**.
- **Unchanged**: parser/ABI/layout and golden compared with Z2.9; tags
  `0.7.4` = `1531aad`, `0.7.3` = `009079a`, `0.7.2` (deref `721b150`),
  `0.7.1` = `92cbc01` and `0.7.0` = `3cb3c78` unchanged.
- **Release**: commit, push `main`, annotated tag `0.7.5`, GitHub Release
  `0.7.5` with Win64/Linux compiler assets (2026-12-31).

## W1 in 0.7.6 — static LLVM for the Linux release

- **Goal**: the Linux release compiler links the static LLVM archives (as Win64
  already does) so `vyn` runs without a system `libLLVM.so`; the shared link
  stays available as an opt-in (`--llvm-shared`) for distro packaging.  No
  parser/HIR/MIR/ABI/layout, semantics or `rt.*` change.
- **Toolchain used**: Debian WSL, LLVM 21.1.8 at `/usr/lib/llvm-21` (static ELF
  archives; `/opt/llvm-21.1.6-clean` is LLVM bitcode LTO and GNU ld rejects it
  with `file format not recognized`).  Installed `zlib1g-dev` and
  `libzstd-dev` for the static archives' system dependencies.
- **Harness (`selfhost/build.sh`)**: default `llvm-config --link-static --libs
  x86 passes` + `--link-static --system-libs`; `--llvm-shared` selects
  `--link-shared` (plus `-Wl,-rpath,<libdir>` when `--shared-mode` is
  `shared`) and exports `VYN_LLVM_SHARED=1`.  Link extras are
  `-no-pie -Wl,--gc-sections -Wl,--as-needed -Wl,-s`; version default 0.7.6.
- **Self-link (`selfhost/codegen/codegen.vyn`)**: Linux `collect_self_link()`
  reads `VYN_LLVM_SHARED=1`; otherwise static, with the same
  `-no-pie -Wl,--gc-sections -Wl,--as-needed -Wl,-s` order as the harness so
  stage 1 == stage 2 == self-link.
- **`--as-needed`**: Debian's static `libLLVMSupport.a` carries `Z3Solver.cpp.o`
  (and libxml2 references), which drags `libz3.so.4` and `libxml2.so.2` into
  the link without `--as-needed`; with it the NEEDED list is only
  `libm.so.6`, `libz.so.1`, `libzstd.so.1`, `libstdc++.so.6`,
  `libgcc_s.so.1`, `libc.so.6`, `ld-linux-x86-64.so.2` — no `libLLVM.so*`,
  `libz3`, `libxml2`.
- **Sizes (Linux x64, same objects)**:
  - 0.7.5 release shared binary: `1 439 512 B` (tar.gz `666 149 B`);
  - static before strip/gc: `62 567 000 B` (same objects,
    `--gc-sections --as-needed`, no `-s`);
  - static release binary (`--gc-sections --as-needed -s`): `42 903 808 B`
    (−19 663 192 B vs the unstripped static link).
- **Bootstrap (static, Linux)**: stage1 == stage2 == self-link
  `CE44E141FAB9795E342FA10A17F74F12635C1F067CBF7A5B30CBC633FBB8C49E`
  (42 903 808 B), reports `vyn 0.7.6 (14db72ed5efc)`; `--self-link` build
  63 s, full `--self-link --golden` 472 s.  Golden Linux **1 227 fixtures /
  14 509 checks / 0 failures** (minus the bogus runtime-hash warning fixed by
  `W1-fix`).
- **Shared branch (optional, `--llvm-shared --self-link`)**: PASS, stage1 ==
  stage2 == self-link `9D92041E270F2873DF2B5F49D9CDF6F8F0DF77697E7E395F594E5EEBD9502FC1`
  (1 329 840 B), 51 s; `ldd` shows `libLLVM.so.21.1 => /usr/lib/llvm-21/lib/libLLVM.so.21.1`.
- **Seed Linux**: `selfhost/bootstrap/linux/vyn-stage0` refreshed to the static
  stage 1 (`CE44E141…`, 42 903 808 B, mode 755);
  `selfhost/bootstrap/linux/vyn-stage0.sha256` =
  `ce44e141fab9795e342fa10a17f74f12635c1f067cbf7a5b30cbc633fbb8c49e  vyn-stage0`.
- **License**: `LICENSE-LLVM.txt` at the repo root (from
  `llvm-project/release/21.x`, Apache-2.0 with LLVM Exceptions, 15 420 B CRLF)
  bundled into the Linux/Win64 release packages and listed in `PACKAGE.txt`.
- **Update-golden reason regex**: `selfhost/update_golden.ps1` and
  `selfhost/update_golden.sh` now accept `W<n>`, `B<n>` and an optional
  `-fix` suffix (tested `W1`, `W1-fix`, `B0`, `B0-fix` accepted; `Q1`,
  `W1-bad` rejected).

## W1-fix in 0.7.6 — `check_golden.sh` runtime hash comparison

- **Bug**: `selfhost/check_golden.sh` uppercased the `rt.o` SHA-256
  (`have_rt`) and compared it with `runtime_sha256` from the manifest
  verbatim; the Linux manifest stores it lowercase
  (`1674ba5b…`), so every Linux run printed
  `warning: runtime differs from the frozen one (… vs …)` even when `rt.o`
  matched.  No golden check failed — the warning was spurious.
- **Fix**: uppercase the manifest value before comparing
  (`want_rt_upper=$(printf '%s' "$want_rt" | tr '[:lower:]' '[:upper:]')`).
  Targeted run `--modes lex --filter '01_*' --parallel 1`: **42 fixtures,
  checks 42, failures 0**, no warning.  No fixture/golden/rt change.
- **Commit**: separate `W1-fix` commit (P10) with `CHANGELOG.md`.

## Release 0.7.6

- **Bump**: `selfhost/app/buildinfo.vyn:19`, `selfhost/build.ps1:52` (plus
  comment) and `selfhost/build.sh:71` (plus usage/comment) now stamp `0.7.6`;
  `update_golden.ps1`/`.sh` accept `W<n>`, `B<n>` and an optional `-fix`.
- **W1 — static LLVM on Linux** (2027-01-01): `selfhost/build.sh` links the
  static LLVM archives by default (`--link-static`,
  `-Wl,--gc-sections -Wl,--as-needed -Wl,-s`), `--llvm-shared` keeps the
  shared link for distro packages; the driver's Linux self-link reads
  `VYN_LLVM_SHARED=1`; `ldd` shows only `libm`, `libz`, `libzstd`,
  `libstdc++`, `libgcc_s`, `libc`, `ld-linux` (no `libLLVM.so*`,
  `libz3`, `libxml2`); `LICENSE-LLVM.txt` added.
- **W1-fix**: `check_golden.sh` uppercases the manifest runtime hash before
  comparing (no more spurious `runtime differs` warning on Linux).
- **Seeds**: Win64 `selfhost/bootstrap/vyn-stage0.exe` unchanged (0.7.5)
  `0330376B…` (38 970 880 B); Linux `selfhost/bootstrap/linux/vyn-stage0`
  refreshed to the static stage 1
  `CE44E141FAB9795E342FA10A17F74F12635C1F067CBF7A5B30CBC633FBB8C49E`
  (42 903 808 B, `vyn 0.7.6 (14db72ed5efc)`); `.sha256` +
  `selfhost/bootstrap/README.md` updated.
- **Gates on the 0.7.6 tree**:
  - Linux `build.sh --self-link --golden` (static): **BOOTSTRAP PASS**,
    stage1 == stage2 == self-link `CE44E141…` (42 903 808 B), golden
    **1 227 fixtures / 14 509 checks / 0 failures**; shared branch
    `--llvm-shared --self-link`: PASS, 1 329 840 B (`libLLVM.so.21.1`).
  - Win64 `build.ps1 -SelfLink -Golden` (seed unchanged): **BOOTSTRAP PASS**,
    stage1 == stage2 == self-link
    `660C3514354717DE6BEF376506433BFE60EAA8D157F66DD208E1962D3701905C`
    (38 970 880 B), golden **1 211 fixtures / 14 327 checks / 0 failures**.
  - `o6a_abi` **PASS 87/87** (`target=x86_64-pc-windows-msvc`);
    `o6a_interop` **PASS 13/13**; `o6b_m1` **PASS**
    (`constants=40 structs=11 triple=x86_64-unknown-linux-gnu elf=ok
    win64_default=ok`); `o6b_m3` **PASS**
    (`layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
    interop_lines=20`); `i11_binding` **PASS 4 toolchains**
    (win64-clang++, win64-msvc, linux-clang++, linux-g++);
    `check_repro.ps1` **REPRO PASS** (91 artifacts: 46 object, 42 `.vym`,
    3 executable; stage1 == stage2 == self-link
    `72387915F370DB850E9D73E9B4F220805F886CA61F6E5F51BE87BD412E867C59`,
    38 970 880 B, built with `-GitHash 0d2a010fc2c1`).
- **Packages**: `vyn-0.7.6-linux-x64.tar.gz` `17 645 015 B` (0.7.5:
  666 149 B) and `vyn-0.7.6-win64.zip` `17 857 734 B` (0.7.5: 17 849 606 B),
  SHA-256 `8A3DC55933F96C7D1A44A8F5A07BC76105C45EAEA6196C4E68F860A042350F40` /
  `BDD40899B667167C133D4112089B362D1A147378A080E912E632704C67E0EC54`;
  each 49 files with `LICENSE-LLVM.txt` and the updated `PACKAGE.txt`; the
  Linux package compiler reports `vyn 0.7.6 (14db72ed5efc)`, has no
  `libLLVM`/`libz3`/`libxml2` in `ldd`, and compiles/runs `hello.vyn`
  standalone.
- **Unchanged**: parser/HIR/MIR/ABI/layout, semantics, `rt.o`/`rt.obj`;
  golden Win64/Linux; tags `0.7.5` = `3ac7a5f`, `0.7.4`, `0.7.3`, `0.7.2`,
  `0.7.1`, `0.7.0` unchanged.
- **Release**: commit, push `main`, annotated tag `0.7.6`, GitHub Release
  `0.7.6` with Linux/Win64 compiler assets (2027-01-01).

## W2 in 0.7.7 — linker fallback and direct lld

- **Goal** (PLAN §6 W2): reduce the linker dependency.  Prefer `VYN_LINKER`,
  discover a bundled/system `lld-link`/`ld.lld` before `clang++`, and build
  COFF/ELF link lines directly so `find_linker`/`link_text` (and
  `--self-link`) do not require `clang++` just to link.  Document the
  remaining CRT/system linker requirement and `VYN_LINKER`.
- **Driver** (`selfhost/codegen/codegen.vyn`, `selfhost/app/main.vyn`):
  - `find_linker()` order: `VYN_LINKER`; bundled `<driver_dir>/lld-link.exe`
    (Windows) or `<driver_dir>/ld.lld` (Linux); system `lld-link`
    (`where lld-link 2>nul`) or `ld.lld` / `ld.lld-22..14` (Linux, only when
    the system CRT objects are present); then `clang++`; then `clang` (Linux
    also `cc`/`gcc`).  `main.vyn` calls `lk.set_argv0(argv0)` so the bundled
    lookup knows the driver directory; `linker_probe()` now appends
    `2>nul`/`2>/dev/null` so `where` does not leak `INFO: Could not find
    files` before the driver message.
  - Linker kind (`lkind_`): 0 compiler driver, 1 `lld-link` (direct COFF),
    2 `ld.lld`/`ld.lld-*` (direct ELF).
  - Direct COFF line: `"<linker>" /nologo /Brepro /subsystem:console
    /out:"<exe>" "<obj>" <hobjs> <mods> "<rt>" [extras] /defaultlib:libcmt
    /defaultlib:oldnames`; extras keep quoted paths, drop `-Wl,/Brepro`
    (already passed), turn `-Wl,<rest>` into `<rest>` and `-l<name>` into
    `/defaultlib:<name>`.
  - Direct ELF line: `"<linker>" --hash-style=gnu --build-id
    --eh-frame-hdr -m elf_x86_64 -dynamic-linker "<dyn>" -no-pie -o "<exe>"
    "<crt1>" "<crti>" "<crtbegin>" -L<gcc_dir> -L<crt_dir> -L/usr/lib64
    -L/lib -L/usr/lib "<obj>" <hobjs> <mods> "<rt>" [extras] -lm
    --as-needed -lstdc++ --no-as-needed -lgcc --as-needed -lgcc_s
    --no-as-needed -lc -lgcc "<crtend>" "<crtn>"`; extras keep quoted paths,
    drop `-no-pie`, turn `-Wl,-rpath,<dir>` into quoted `-rpath=<dir>`, and
    turn `-Wl,<rest>` commas into spaces.
  - Linux CRT discovery: `crt1.o`/`crti.o`/`crtn.o` in
    `/usr/lib/x86_64-linux-gnu`, `/lib/x86_64-linux-gnu`, `/usr/lib64`,
    `/lib64`, `/usr/lib`, `/lib`; `crtbegin.o`/`crtend.o` from
    `gcc|cc|clang|clang++ -print-file-name=crtbegin.o` then
    `/usr/lib/gcc/x86_64-linux-gnu/{22..10}/crtbegin.o`; dynamic linker
    `/lib64/ld-linux-x86-64.so.2`, `/lib/x86_64-linux-gnu/...`,
    `/usr/lib64/...`, `/usr/lib/x86_64-linux-gnu/...`.  Missing CRT/dynamic
    linker exits 2 with an explicit message suggesting `VYN_LINKER` as a
    compiler driver.
  - Headers with direct lld: a separate compiler (`clang++`/`clang` on
    Windows; `clang++`/`clang`/`g++`/`gcc` on Linux) compiles `import c`/`import
    cpp` headers; missing compiler exits 2 with `cannot locate a C/C++
    compiler (clang++/clang/gcc) to compile import c/cpp headers; set
    VYN_LINKER to a compiler driver or add clang++ to PATH`.  With a compiler
    driver as `VYN_LINKER` the old behavior is unchanged.
  - Missing linker error: `cannot locate a linker
    (lld-link/ld.lld/clang++); set VYN_LINKER or add one to PATH`.
  - `selfhost/codegen/linkdrive.vyn` comment updated for the new message;
    `selfhost/codegen/codegen.vyn` header comments document W2.
- **Limits and docs**: static LLVM does **not** remove the system linker/CRT
  requirement (Windows: MSVC CRT/SDK; Linux: libc/CRT +
  `ld-linux-x86-64.so.2`).  `lld-link.exe` is 68 974 080 bytes (~69 MB), so
  packages do not bundle lld; `VYN_LINKER` and installing lld are documented
  in `README.md` and `selfhost/bootstrap/README.md`.
- **Golden compatibility**: `check_golden.ps1/.sh`, `freeze_golden.ps1/.sh`
  and `update_golden.ps1/.sh` export `VYN_LINKER=<linker>`;
  `bootstrap_smoke.ps1` and `build_link_smoke.ps1` pin `VYN_LINKER=$clang`;
  `build.ps1 -Golden` passes `clang++.exe` (W2-fix).  Golden files are
  unchanged.
- **Checks added**: `selfhost/check_linker.ps1` (Win64) and
  `selfhost/check_linker.sh` (Linux) compile and run `164_printf_basic`,
  `244_import_c` and `243_import_cpp` with `VYN_LINKER` pointing at
  `lld-link`/`ld.lld` (header fixtures skipped when no header compiler);
  they print `SKIP` and exit 0 when no lld is installed.
- **Manual checks on the W2 tree**:
  - Win64 `VYN_LINKER=D:/Cpp/Clang/bin/lld-link.exe`: 164 prints
    `n = 42` (218 112 B), 244 exits 42, 243 exits 42; output path with
    spaces OK; `--self-link` with lld 39 003 136 B, `--version` OK,
    compiles/runs 164; PATH with only `lld-link` and System32: 164 OK and
    244 reports the missing header compiler; bundled `lld-link.exe` next
    to the driver with System32-only PATH: 164 OK; no linker at all:
    `cannot locate a linker (...)`.
  - Linux `VYN_LINKER=/usr/bin/ld.lld-21`: 164 17 136 B prints `n = 42`,
    244 exits 42 (17 208 B), 243 exits 42 (17 216 B); default discovery
    without `VYN_LINKER` picked `/usr/bin/ld.lld-21` and 164 prints
    `n = 42`; user-binary `ldd` only `libm`/`libc`/`ld-linux`;
    `VYN_LINKER=/usr/bin/clang++` 164 OK; `--self-link` with
    `ld.lld-21` (plus `LLVM_ROOT=/usr/lib/llvm-21`) 42 829 232 B,
    `--version` OK, compiles/runs 164; self-link `ldd` has no
    `libLLVM`.
  - `check_linker.ps1`: PASS 3/3 with `D:\Cpp\Clang\bin\lld-link.exe`;
    `check_linker.sh`: PASS 3/3 with `/usr/bin/ld.lld-20` (found by the
    script's glob; the driver itself picks 21).
- **Gates on the 0.7.7 tree**:
  - Win64 `build.ps1 -SelfLink -Golden`: **BOOTSTRAP PASS**, seed/stage1/stage2/self-link
    `C0136942…` (38 979 072 B, `vyn 0.7.7 (7f987ac4e6cb)`), golden
    **1 211 fixtures / 14 327 checks / 0 failures**.
  - Linux `build.sh --llvm-root /usr/lib/llvm-21 --self-link --golden`:
    **BOOTSTRAP PASS**, seed/stage1/stage2/self-link `9379B0FD…`
    (42 920 192 B), golden **1 227 fixtures / 14 509 checks / 0 failures**.
  - `check_linker.ps1` with the new seed: **PASS 3/3**
    (`D:\Cpp\Clang\bin\lld-link.exe`, header compiler `clang++.exe`);
    `check_linker.sh`: **PASS 3/3** (`ld.lld`).
  - `i11_binding`: **PASS 4 toolchains** (win64-clang++, win64-msvc,
    linux-clang++, linux-g++); `o6a_abi`: **PASS 87/87**
    (`target=x86_64-pc-windows-msvc`); `o6a_interop`: **PASS 13/13**;
    `o6b_m1`: **PASS** (`constants=40 structs=11
    triple=x86_64-unknown-linux-gnu elf=ok win64_default=ok`); `o6b_m3`:
    **PASS** (`layout_constants=62 structs=29 globals=61 thunks=3 mangle=17
    interop_lines=20`).
  - `check_repro.ps1 -GitHash 7f987ac4e6cb`: **REPRO PASS** (91 artifacts:
    46 object, 42 `.vym`, 3 executable; stage1 == stage2 == self-link
    `C0136942…`, 38 979 072 B).
  - Missing-linker diagnostic re-checked with the 0.7.7 seed and
    `PATH=C:\Windows\System32`: exit 1, `cannot locate a linker
    (lld-link/ld.lld/clang++); set VYN_LINKER or add one to PATH` (no
    `INFO:` line).

## W2-fix in 0.7.7 — pin VYN_LINKER after resolving LLVM root

- **Problem**: `selfhost/build.ps1` exported `VYN_LINKER = $clang` before
  `$clang` was assigned, so the variable could be empty and the driver fell
  back to `where clang++` (only matching the harness by PATH coincidence).
  Once W2 changed linker discovery, the golden `link` diagnostics could also
  pick up `clang.exe` instead of the frozen `clang++` name.
- **Fix** (separate commit, P10): move the export below the `$clang` assignment
  and existence check; `-Golden` passes `-Linker <llvm>/bin/clang++.exe` to
  `check_golden.ps1` (fallback `$clang`) so frozen `clang++: error` lines
  match.  `CHANGELOG.md` records the fix under `0.7.7 / Fixed`.
- **Fixture / golden**: unchanged.

## Release 0.7.7

- **Bump**: `selfhost/app/buildinfo.vyn:19`, `selfhost/build.ps1:52` (plus
  comment) and `selfhost/build.sh:79` (plus usage) stamp `0.7.7`.
- **Seeds**: Win64 `selfhost/bootstrap/vyn-stage0.exe`
  `C01369425B9053F620D6F40366E691C58CE56E9EBBD28F2C1DC6676C248FDA83`
  (38 979 072 B) and Linux `selfhost/bootstrap/linux/vyn-stage0`
  `9379B0FD8F3CF7810D5DA8045CA1E8EF99E87FCA11BB10DBA0D12377E2AE0247`
  (42 920 192 B), both reporting `vyn 0.7.7 (7f987ac4e6cb)`; `.sha256`
  files and `selfhost/bootstrap/README.md` updated.
- **Packages**: `vyn-0.7.7-linux-x64.tar.gz` `17 654 673 B` (0.7.6:
  17 645 015 B), SHA-256 `A967EAD295A5FD9E24DAD3CDE0789753612D22D1CCA2981779741C2A3042AEFA`;
  `vyn-0.7.7-win64.zip` `17 864 695 B` (0.7.6: 17 857 734 B), SHA-256
  `75194B5088D8C20DFAFD82D565A5E94791D7F0777FD0FD2CB8A3179CD3C4241A`; each
  49 files with `LICENSE-LLVM.txt` and updated `PACKAGE.txt`; verified
  standalone: Linux package reports `vyn 0.7.7 (7f987ac4e6cb)`, `ldd` has no
  `libLLVM`/`libz3`/`libxml2`, compiles/runs `hello.vyn` both with default
  discovery (`ld.lld-21`) and `VYN_LINKER=/usr/bin/ld.lld-21`; Win64 package
  reports `vyn 0.7.7 (7f987ac4e6cb)` and compiles/runs `hello.vyn` both with
  default discovery and `VYN_LINKER=lld-link`.
- **Unchanged**: parser/HIR/MIR/ABI/layout, semantics, `rt.o`/`rt.obj`;
  golden Win64/Linux; tags `0.7.6` = `cadfea3`, `0.7.5` = `3ac7a5f`,
  `0.7.4`, `0.7.3`, `0.7.2`, `0.7.1`, `0.7.0` unchanged.
- **Release**: commit, push `main`, annotated tag `0.7.7`, GitHub Release
  `0.7.7` with Linux/Win64 compiler assets (2027-01-01).
