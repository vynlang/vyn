# 🛡️ `unsafe` vs `unverified`

> **Status: shipped — Olympia/O3, updated in 0.7.1; 0.7.2–0.7.3 unchanged; 0.7.4 shipped `I8` (provenance notes + `--warn-unverified-escape`); 0.7.5 shipped 2026-12-31 — `I9`, `I10`, `I7` and `Z2` complete, updated 2026-12-31.** `unverified { }` is a real keyword and
> `unsafe` no longer switches ownership checking off: `unsafe` = `A` only from 0.7.5 (`I10`,
> C2 closed), `unverified` = `B1` message suppression + `B2` bookkeeping (`I3` + `I3b` in
> `PLAN.md`, 0.7.0). **0.7.1** (issue 0002) closed the MIR move guard hole: `C1` now runs
> inside `unsafe` too. **0.7.4** (`I8`) added the provenance note (§4) and the opt-in
> `--warn-unverified-escape` lint. **0.7.5** closes the last three holes: `I9` replaces the
> borrow counters with a real borrow graph (nested mutable borrows accepted, sibling reborrows
> rejected), `I10` (breaking) turns the runtime bounds check on for static arrays inside
> `unsafe` as well, and `I7` ships `unverified fn` as a function-level effect
> (parser desugars it to `block { unverified { body } }`, so the checks are the same as the
> block form). The future rows in §9 are plans; the 0.7.5 row is shipped.
>
> **Shipped checks (0.7.5, released 2026-12-31):** golden Win64 **1 211 fixtures / 14 327
> checks / 0 failures**, golden Linux **1 227 fixtures / 14 509 checks / 0 failures**; audit
> corpus `sites=806 files=1227 failed=444 diagnostics=444 errors=0 crashed=0` (`A=783`,
> `B1=23`, `B2=0`, `C1=0`, `C2=0`, see below). 0.7.4 (`I8`):
> golden Win64 **1 198 fixtures / 14 184 checks / 0 failures**, golden Linux **1 214 fixtures /
> 14 366 checks / 0 failures**; audit corpus `sites=448` (`A=426`, `B1=31`, `B2=0`, `C1=0`,
> `C2=5`), MIR-after-HIR `sites=35` (`C1=35`); `selfhost/i8_provenance.ps1` **PASS**. The one
> remaining pinned hole is `check_store`'s guard kept for the interpreter
> (`spec/ownership.md` §7.1); `I9` closed §7.5.1 and `I10` closed §7.5.2.
>
> **Versions on one page.** Every table column marked **0.6 (before O3)** describes the
> compiler before Olympia/O3. Columns marked **O3** describe the behaviour that shipped in
> Olympia/O3, with the 0.7.1 change to `C1` called out where it applies. Where columns differ,
> the row says so in words. The code now follows the latest columns; the *before O3* columns
> are kept so the breaking change stays readable.

---

## 0. The rule this page is built on

**The compiler must never claim more than it knows.**

That rule is the reason this page exists at all. A diagnostic that guesses where a value came
from is worse than no diagnostic: it moves the programmer's attention to the wrong line. So
every note described in §4 is attached only when the compiler can prove the path, and is
dropped silently when it cannot.

---

## 1. Two keywords, two different jobs

`unsafe` and `unverified` are **not two severity levels of the same escape hatch**. They answer
different questions, and neither implies the other.

| The question you are actually asking | Keyword |
| :--- | :--- |
| "I need a raw pointer / `nullptr` / deref / `reinterpret_cast` here." | `unsafe` |
| "I have an ownership contract I believe is valid, but Vyn cannot express or check it here." | `unverified` |
| "Both." | Nest them explicitly, one per job. |

### Decision tree

```
Do you need to touch memory the type system does not describe?
  (raw pointer arithmetic, nullptr, deref, reinterpret_cast)
  ├─ yes → unsafe { ... }
  │        (and if you ALSO need borrow-check relief, wrap that part
  │         in unverified { ... } inside it, explicitly)
  └─ no  → Do you have a valid ownership contract Vyn cannot check?
            (arena, FFI handle, refcounted storage, C callback)
            ├─ yes → unverified { ... }
            └─ no  → stay in safe code; do not use either keyword
```

The important consequence: **`unverified` never grants a raw pointer, and `unsafe` is not a
general-purpose "stop checking ownership" switch.** Before O3 it behaved like one in the
borrow checker — O3 removed that overloading (see §5).

### What nesting does, and does not, change

The two flags are **independent**, and either nesting order means the same thing — pick the
one that reads better:

- A keyword covers its **whole lexical extent**, including blocks nested inside it. An
  expression inside `unverified { unsafe { ... } }` is inside both, and so is one inside
  `unsafe { unverified { ... } }`.
- Nesting `unverified` in another `unverified` adds nothing: the inner region was already
  covered. You are not doubling the promise, and you are not doubling the risk either.
- `unsafe` anywhere up the lexical chain grants the raw operations; `unverified` never does.

---

## 2. `unverified` is a promise, not immunity

```vyn
unverified {
    // code
}
```

is the programmer saying: *"I understand the ownership assumptions here. They are mine to
prove, and I take responsibility for them."* It is a **trust boundary**: verification for a
specific set of checks moves from the compiler to the author, for a specific region.

It is **not** a claim that the values inside are safe, and it does not turn a value into an
unconditionally safe value once it leaves the block.

### What you are risking

`unverified` silences the **message**, not the machinery. Drop calls and destructors are still
emitted exactly as before, and code generation is unchanged. The compiler still tracks every
borrow that passes its checks; when a check would fail inside `unverified`, it suppresses that
diagnostic and does **not** register the rejected borrow — a borrow the compiler refused is
never counted later as if it were live. So if your promise is wrong, nothing stops the program:
you get a real **double-free** or **use-after-free** at runtime, or a confusing diagnostic later
in unrelated safe code. Either way the compiler will not point at the line where you broke the
rule. **This cost applies from 0.7.0, with or without any provenance note.**

### What stays true inside the block

- A reference may still escape the block. Escape is allowed; the invariants that keep it
  valid are the author's.
- If the invariants are wrong, the compiler may not report it at the line you broke. It
  reports nothing, or reports somewhere else — see §4.
- Everything in §3 keeps running.

---

## 3. What the compiler still protects inside `unverified`

A common and dangerous misconception: *"inside `unverified`, the compiler stops protecting me."*
It does not. The keyword suppresses **one** group of diagnostics.

| Capability | `safe` | `unsafe` (0.6, before O3) | `unsafe` (O3) | `unverified` (O3) |
| :--- | :--- | :--- | :--- | :--- |
| Raw pointer / `nullptr` / deref / `reinterpret_cast` | ✗ | ✓ | ✓ | ✗ |
| Borrow & lifetime messages (`B1`) | ✓ | **off** | **✓ runs** | **suppressed, message only** |
| Borrow bookkeeping that later checks rely on (`B2`) | ✓ | **off** | **✓ runs** | **still runs** |
| Use-after-move rejection (HIR check) | ✓ | ✓ | ✓ | ✓ |
| Use-after-move rejection (MIR move guard, `C1`) | ✓ | **off** | **off in 0.7.0; on from 0.7.1** (issue 0002) | ✓ |
| Runtime bounds check on fixed-size arrays (`C2`) | ✓ | **off** | **on from 0.7.5** (`I10`; off in 0.7.0–0.7.4) | still emitted |

Before O3, `unsafe` switched `B1` and `B2` off with an early return; that is the breaking
change in `PLAN.md` `I3b`. Code that relied on it must say `unverified { }` — and code that
relied on the bookkeeping being skipped cannot be converted at all (§6).

`A`, `B1`, `B2`, `C1` and `C2` are the labels `--audit-unsafe` prints per site (0.7.0). They are
audit labels, not language terms — the table above names what you observe, and only mentions a
label where the label is the useful handle. Inside `unverified`, drop and destructors are still
emitted, code generation is unchanged, bounds checks are still emitted, and the use-after-move
check still fires.

The table row for use-after-move names the first of the two checks, because that is the one you
normally see: `selfhost/hir/hir_builder.vyn:6317-6318`, which runs on the tree before any
lowering (`app/main.vyn:767`, `app/pipeline.vyn:1370` — the `compile()` entry that
`codegen/cgdrive.vyn:73` calls — and `mir/mirdrive.vyn:133`) and rejects the program there.
The audit label `C1` names a second check that runs later; it is not redundant, and it is not
only parity — see below.

### What the audit calls `C1`

The second move check lives in the lowering stage (`selfhost/mir/mir_builder.vyn:2822` and
`:3144`, with `mark_moved_out` at `:2244`). The first check builds the increment before the
body (`hir_builder.vyn:6137` vs `:6144`), so a move in the body is invisible to it. So
`selfhost/corpus/hir/move/39_for_var_out_of_scope.vyn` with the trailing
`int32 y = i;` replaced by `int32 y = 0;` still builds a complete tree (the `--hir` run prints
the whole thing) and then fails at `3:34: use of moved-out variable 'i'` — the second check is
the only one that rejects it.

In **0.7.0** that check was off inside `unsafe`, together with its bookkeeping (the guard read
`unsafe_depth_ == 0 || audit_ != 0`), so the loop below compiled inside `unsafe`:

```vyn
void f() {
    int32 i = 0;
    for (i = 0; i < 3; i = i + 1) {
        unsafe {
            move(i);
        }
    }
}
```

**0.7.1** (issue 0002, `I3b`) closed that hole: both guards no longer read `unsafe_depth_`, so
the same file is **rejected** at `3:28: use of moved-out variable 'i'` in a plain compile, in
`unverified` and in `unsafe` alike — and `--audit-unsafe` rejects it too (it no longer reports
a suppressed `C1` site inside `unsafe`, because `C1` is a real diagnostic there now). A use
written inside the block was always rejected, by the first check:
`int32 x = 1; unsafe { move(x); int32 y = x; }` gives `5:19`.

Practical meaning for you: `unverified` and `unsafe` both keep the move check and its
bookkeeping. A program that moves a value inside either block and then reads it in a `for`
increment is **rejected** at `3:28` — the fixture
`mir/lifetime/o3_move_c1_rejected.vyn` pins both the `unverified` and the `unsafe` form
(`unsafe` form added in 0.7.1) — a tightening, not a leniency, and the migration notes account
for it. Re-assigning a moved-out variable inside `unsafe` still re-initializes it
(`hir/move/47_unsafe_assign_reinitializes.vyn`), exactly as in safe code.

Do not rely on `unsafe` to make a move check or a bounds check lenient: in 0.7.1+ the move
guard runs everywhere, and in 0.7.5+ (`I10`) the runtime bounds check on fixed-size arrays runs
inside `unsafe` too. `unsafe` is **A** only — raw operations — nothing else.

---

## 4. The provenance note (0.7.4 / `I8` — shipped)

> **Shipped in 0.7.4 (`I8`).** `unverified { }` shipped in 0.7.0 with suppression only, 0.7.1
> added the `C1` fix only, and 0.7.2–0.7.3 did not change ownership. **0.7.4** adds the note
> described here and the opt-in `--warn-unverified-escape` lint: paths provable **directly**,
> inside one function, and paths through calls described by **callee summaries** (both part of
> `I8`); wider path shapes come later. If you are on 0.7.0–0.7.3, this whole section does not
> apply to you — §2 already told you the cost.

### What the compiler gives back

When a diagnostic in safe code involves a value that passed through an `unverified` block, the
compiler attaches a **note** to it — never a warning of its own, never an error of its own:

```text
error: cannot borrow `buf` as mutable — it is already immutably borrowed
note: this value passed through an `unverified` block at src/arena.vyn:42
note: the ownership assumptions made there are the programmer's responsibility
```

Rules that make the note trustworthy:

1. **Only when provable.** The first release attaches the note only for path shapes it can
   follow cheaply: direct identifier-to-identifier assignment within the same function,
   initialization from an expression containing the `unverified` block, direct escape from
   the block, and calls through a **callee summary** (part of `I8`). Field access, element
   access, calls without a summary, casts and pointers: **no note** — the compiler stays silent
   rather than guesses.
2. **All hops, in dataflow order.** If a value crossed several `unverified` blocks, every
   position is listed; the compiler does not pick the nearest one.
3. **A note is context, never a diagnostic.** It cannot fail a build on its own.
4. **Deterministic.** Provenance metadata is collected on every build; only the *display* is
   gated by a flag (`--audit-provenance` shows the notes attached to borrow diagnostics;
   `--warn-unverified-escape` shows the opt-in escape warnings below). That costs a little
   memory in every build, not only in flagged builds, and the cost is accepted so that two
   builds of the same input can never disagree.
5. **Silence is not a safety certificate.** No note means "not provable", not "came through
   safe code".

### The opt-in escape lint

`--warn-unverified-escape` is default-off and prints one warning per value that leaves an
`unverified` block (assignment to an outer variable, return of a value):

```text
src/arena.vyn:42:9: warning: a value escapes an `unverified` block; the ownership assumptions made there are the programmer's responsibility
```

The flag is additive: with it on or off the exit code, HIR output and every other diagnostic
are unchanged, and with it off no provenance warning is printed.

### When the note does not appear

A concrete shape, so you do not read rule 5 as boilerplate:

1. A value comes out of an `unverified` block in function `f`.
2. It is passed to `g`, and `g` has no callee summary (calls without a summary are not followed).
3. The compiler loses the path there.
4. Later, in safe code, a borrow diagnostic appears on that value.
5. **No note is printed** — the compiler cannot prove the path, and rule 1 forbids guessing.

The diagnostic is real, and it may well be the consequence of the assumptions you made in `f`.
With no note, your move is to audit the `unverified` blocks the value could have come through,
not to conclude that the value came from safe code.

---

## 5. What `unsafe` does (before and after O3)

Before O3, `unsafe` overloaded five independent capabilities (raw-pointer privilege; borrow and
lifetime diagnostics; borrow bookkeeping; MIR move-state guards; and runtime bounds-check
relaxation). Only the first is the reason the keyword exists; the rest was history being
grandfathered.

**O3 changed this** (`PLAN.md` `I3b`): `unsafe` keeps only the raw-pointer privilege.
Borrow and lifetime messages — `B1` — and borrow bookkeeping — `B2` — are no longer suppressed
by `unsafe`; code that relied on that must say `unverified { }`. **0.7.1** (issue 0002) also
turned the MIR move-state guard (`C1`) back on inside `unsafe` (see §3), and **0.7.5**
(`I10`, **breaking**) turned the runtime bounds check (`C2`) back on inside `unsafe` as well.
In 0.7.5+ `unsafe` grants `A` and nothing else.

Two of the old behaviours are worth knowing as a user (both true **before** O3; the second
lasted until 0.7.4 and is gone in 0.7.5):

- **Borrow checking was off inside `unsafe`** — not merely quieter: the bookkeeping that later
  diagnostics depend on was skipped too, which is why escaping a borrow out of an `unsafe` block
  could silently disarm a later check. After O3 the bookkeeping always runs; only the message is
  suppressed, and only inside `unverified`.
- **`unsafe` used to disable the runtime bounds check on fixed-size array indexing** (up to
  0.7.4; never part of the definition of `unsafe` — `codegen/emitter.vyn:1276`, guard `:1278`,
  reached from `:5017` in the `array_size > 0` branch at `:5015`; only fixed-size arrays were
  affected). **0.7.5 (`I10`, breaking) closed this**: `emit_bounds_check` always emits the
  `icmp` + `__vyn_panic` check, in safe code, `unsafe` and `unverified` alike, so an
  out-of-bounds index panics at runtime instead of touching memory outside the array.
  `unverified` never disabled the check.

---

## 6. Migrating code that already uses `unsafe`

Do not `sed` `unsafe` into `unverified`. The two keywords grant different things, and a block
that was written under the old rules may have been relying on the extra relaxation.

The audit (`--audit-unsafe`) ships with 0.7.0 (`I2`) and classifies each site; for `unsafe`
after O3 it no longer reports `B1`/`B2` (those labels now fire only inside `unverified`).
The audit prints one line per class that applies to a site — **a site can carry several**,
because the capabilities are independent. The classes are `A` raw operation, `B1` borrow
message, `B2` borrow bookkeeping, `C1` MIR move guard, `C2` bounds-check relaxation. Seeing `A`
on a site does not mean `B1` or `B2` is irrelevant there. The audit prints the classes, not a
recommendation — this table is the recommendation:

| What the site actually needs | What to write |
| :--- | :--- |
| Raw operation only (`A`) | keep `unsafe { }` |
| Borrow message only (`B1`) | convert to `unverified { }`, then **re-run the tests** |
| Raw operation **and** borrow relief | nest both, one per job, either order (§1) |
| Relied on the bookkeeping being skipped (`B2`) | **no keyword reproduces that** — it was a latent bug; fix the code |
| Relied on the move check being skipped inside `unsafe` (`C1`, 0.7.0) | **no keyword reproduces that** in 0.7.1 — the check runs in both `unsafe` and `unverified`; fix the move or re-initialize the variable |
| Relied on the bounds check being skipped inside `unsafe` (`C2`, 0.7.0–0.7.4) | **no keyword reproduces that** in 0.7.5 (`I10`) — the check runs in both `unsafe` and `unverified`; fix the index (or use a raw pointer deliberately, inside `unsafe`) |
| Only silencing a message you did not understand | do not convert; understand it first |

Why "only `B1`" is still worth converting: the bookkeeping stays on, so a borrow that escapes
the block remains visible to later checks **while the reference is live**. It is not a claim
that the borrow outlives the block: when the reference's own scope ends, the borrow is released
as usual. That is the benefit and the warning at once — a previously silent escape can now
report at a later line. That report is the compiler working, not `unverified` failing.

```vyn
// before O3: the borrow is taken inside unsafe, so it was never recorded
int32 x = 1;
unsafe {
    const int32& b = x;   // check_borrow returned early: no borrower registered
}
x = 2;                    // silent — compiled clean on 0.6
```

```vyn
// after O3: the same code with the contract stated instead
int32 x = 1;
unverified {
    const int32& b = x;   // bookkeeping runs; the borrow is recorded (the message is suppressed)
}
x = 2;                    // now reports: cannot assign to 'x' — it is immutably borrowed
```

That new error is exactly the class of report that shows up after migration. It is not
`unverified` misbehaving: with the old `unsafe`, the borrow was invisible to every later check,
which is the latent bug the migration exposes. (Measured: on 0.6 the first block compiled
clean; in O3 the second block compiles the borrow but reports `cannot assign to 'x' — it is
immutably borrowed` at `x = 2` — the same diagnostic as safe code, because `B2` bookkeeping
runs inside `unverified`.)

---

## 7. When not to use `unverified`

- You need a raw pointer, `nullptr`, pointer arithmetic, or `reinterpret_cast` → `unsafe`.
- You want the compiler to stop warning you about something you have not reasoned about.
  That is the case this keyword is designed to make visible, not to hide.
- You need a per-function marker on a public API. Since **0.7.5** (`I7`) you can write
  `unverified fn f(...)` (or `unverified <type> f(...)`, `export unverified ...`, and
  `unverified` method / constructor / destructor / operator / virtual inside a struct).
  The parser desugars the body into `block { unverified { body } }`, so it suppresses the same
  `B1` diagnostics as the block form and keeps `A`/`B2`/`C1`/`C2` unchanged — `unverified fn`
  does **not** grant `unsafe`. If the effect is only needed for one statement, the block form
  is narrower and preferred; `unverified fn` marks the whole body.
- **The ownership model can express your case.** Before reaching for the keyword, check the
  model: `expected<T, E>` for a fallible result, `optional<T>` for a maybe-value, a lifetime
  annotation when the only problem is that a borrow's validity is not visible to the caller.
  If a plain type says what you mean, use it: the compiler then checks it, instead of you.

---

## 8. A wrapper that legitimately needs `unverified`

> **Checked on the O3 compiler** (0.7.0): the snippet below compiles. It did not compile on
> 0.6, before the `unverified` keyword existed; everything except the wrapper — including the
> input checks — already compiled there.

```vyn
#pragma vyn cnumber

extern "C" void __vyn_panic(const char* msg, int line);

struct Arena {
    char* base;   // points at `cap` bytes of live storage, owned elsewhere
    long used;    // bytes handed out so far, kept in [0, cap]
    long cap;     // bytes the storage really holds

    // Reserves `n` bytes and returns a reference to the first one.
    // The arena never reallocates, so a returned reference stays valid as long
    // as the arena lives. Invariants — yours to keep, the compiler cannot check them:
    //   1. `base` points at `cap` bytes of live storage (non-null is checked).
    //   2. `base` is not freed while any returned reference is alive.
    //   3. Nothing else writes the reserved bytes while the reference is alive.
    //   4. The arena itself outlives every reference it handed out.
    //   5. `__vyn_panic` does not return.
    const char& alloc(long n) {
        // Reject what can be rejected. With n > 0 and used in [0, cap], the
        // bounds test below cannot overflow: it is `n > cap - used`.
        if (n <= 0) {
            unsafe { __vyn_panic("arena: n must be positive", 0); }
        }
        if (this.used < 0 || this.used > this.cap) {
            unsafe { __vyn_panic("arena: used out of range", 0); }
        }
        if (n > this.cap - this.used) {
            unsafe { __vyn_panic("arena overflow", 0); }
        }
        unverified {
            // SAFETY: (1)-(5) above. The pointer work below is `unsafe`; the
            // borrow contract is what `unverified` covers. One keyword per job.
            unsafe {
                if (this.base == nullptr) {
                    __vyn_panic("arena: base is null", 0);
                }
                const char& r = this.base[this.used];
                this.used = this.used + n;
                return r;
            }
        }
    }
};
```

Why this shape, and not a shorter one:

- `this.base[this.used]` is pointer indexing. Outside `unsafe` the compiler says *pointer
  indexing requires an `unsafe` block* — `unverified` does not lift that. Both keywords are
  present because there are two jobs.
- `n` is a **byte** count: the reference points at the first reserved byte, and `used` advances
  by `n`. If you need `n` objects, compute the byte count at the call site.
- The three input checks are part of the contract, not boilerplate: `n <= 0` would hand out a
  reference to nothing (or move `used` backwards); `used` outside `[0, cap]` means the struct
  was corrupted elsewhere; and `n > cap - used` is the overflow-free way to say
  `used + n > cap`. `used + n` is never computed directly.
- What the code **cannot** check is that `base` really points at `cap` live bytes: only the
  caller knows that. That is invariant 1, and `base == nullptr` is checked only because null is
  the one failure the struct can see.
- There is no `reserve` method here on purpose. A growing arena reallocates, and reallocating
  would invalidate every reference it already returned — an invariant this struct cannot
  enforce. If you add one, state that it may only be called while no reference is alive.
- `#pragma vyn cnumber` is required: `char` and `long` are C number types in Vyn, and fields
  using them do not parse without it.

Two things to notice. First, the reference **escapes** the block, which §2 says is allowed. The
bookkeeping registers the borrow while it is live, but it does not establish that the arena
outlives it — that relation is the invariant you wrote down. If the arena is destroyed while
the reference is still alive, the program can read freed storage: keep the arena longer than
every reference, or return a value instead of a reference.

Second, the `// SAFETY:` comment is not checked by the compiler; **your reviewers** check it. It
is the only thing they can check against.

---

## 9. What to expect, and when

| Version | Status | What you get |
| :--- | :--- | :--- |
| **0.7.0** | shipped | `--audit-unsafe` classification and `--audit-mir-after-hir-error`; `unverified { }` blocks, suppression limited to `B1`; **breaking**: `unsafe` loses `B1`/`B2`; this page goes *shipped* |
| **0.7.1** (issue 0002 = `I3b`; `A1`–`A4b`, `I4` on the same branch) | **shipped** | MIR move guard (`C1`) now runs inside `unsafe` too — **breaking** for code relying on the old hole; three remaining holes pinned by fixtures as named limits in `spec/ownership.md` §7.1/§7.5, compiler unchanged by `I4`; `unverified fn` (`I7`) not shipped in 0.7.1, scheduled for 0.7.5 |
| **0.7.2**, **0.7.3** | **shipped** | no ownership or `unverified` changes (optimized codegen, C++ ABI/bindings, benchmarks, Linux x64); `I8` moved to 0.7.4 |
| **0.7.4** (`I8`) | **shipped** | provenance notes for provable paths (side-table + callee summaries, dataflow order), opt-in `--warn-unverified-escape` lint; no syntax/semantics change |
| **0.7.5** (`I9`, `I10`, `I7`, `Z2`) | **shipped 2026-12-31** — tag `0.7.5` | "memory safety" close-out: borrow graph (`I9`) ✅, bounds checks always on in `unsafe` (`I10`, **breaking**) ✅, `unverified fn` effect on signatures (`I7`) ✅ — parser desugars `unverified fn` / `unverified <type>` / `export unverified` / struct member to `block { unverified { body } }`, audit suite `selfhost/z2/` + `z2_audit.ps1` (105 rows: 96 pass / 0 fail / 9 gaps → `Y1`) ✅ and `I9-fix` tightening lifetime/borrow (member/element/by-value dangling return, move while borrowed, element/member alias, ternary ref bind, member ref bind) ✅ |
| **later 0.7.x** | planned | wider provenance path shapes |
| **0.8** | planned | libraries only: no new syntax, no language design changes |

Shipped gates on 0.7.4: golden Win64 **1 198 fixtures / 14 184 checks / 0 failures**, golden
Linux **1 214 fixtures / 14 366 checks / 0 failures**; `audit_unsafe` corpus `sites=448`
(`A=426`, `B1=31`, `B2=0`, `C1=0`, `C2=5`), MIR-after-HIR error `sites=35` (`C1=35`);
`selfhost/i8_provenance.ps1` **PASS**.

Gates on 0.7.5 (released 2026-12-31): golden Win64 **1 211 fixtures / 14 327
checks / 0 failures**, golden Linux **1 227 fixtures / 14 509 checks / 0 failures**;
`audit_unsafe` corpus `sites=806 files=1227 failed=444 diagnostics=444 errors=0 crashed=0`
(`A=783`, `B1=23`, `B2=0`, `C1=0`, `C2=0`); `o0_audit.ps1 -Check` **CHECK OK**
(coverage **58.58 %**, `blocks=2309`); `z2_audit` **202 rows / 193 pass / 0 fail / 9 gaps**;
`selfhost/i8_provenance.ps1` **PASS**; `o4_provenance.ps1` **PASS**.

Two honest caveats:

- **0.7.0 did not wait for the notes.** It shipped with suppression only; adoption does not
  depend on `I8`.
- **A version in this table is a plan, not a commitment.** A package ships when its gate is
  green, and it may slip to a later 0.7.x. Do not schedule work that requires a feature this
  table places in a future release without checking `PLAN.md` first.

---

## 10. Where the rules live

- Normative semantics, capability table and schedule: `spec/ownership.md` §7 (§7.1 capabilities,
  §7.2 `unverified` semantics, §7.6 provenance, §7.7 schedule).
- Implementation anchors, with the guard line separated from the function that owns it:
  `hir/hir_builder.vyn:1363` `require_unsafe` (guard `:1364`);
  `mir/mir_builder.vyn:1358` `in_unverified`, `:3822` `st_unverified`;
  `:1368` `check_borrow` (reject branches `:1397`, `:1413`, `:1441`), `:1473`
  `check_assign_borrow` (`:1501`, `:1517`), `:2301` `check_return` (`:2353`, `:2382`, `:2402`),
  `:2427` `check_ref_binding` (`:2455`) — the four live `B1` diagnostics;
  `:1537` `register_borrower` (no guard), `:1572` `release_borrows_in_scope` — the bookkeeping;
  `:2822` (`ex_ident`) and `:3144` (`ex_call`) — MIR move guards, `mark_moved_out` `:2244`, with
  the HIR check at `hir_builder.vyn:6317-6318` (mark `:3528`); `:2476` `check_store` (guard
  `:2477`, `I4`: kept on purpose for the interpreter's `mir/interpreter.vyn:348-350`, dead by
  construction for programs that reach MIR); `codegen/emitter.vyn:1367` `emit_bounds_check`
  (always emits the check since `I10`; the old `C2` guard at `:1278` is gone), single call
  `:5420` (branch `:5415`).
- [`docs/Ownership/OOP_Safety.md`](OOP_Safety.md) — OOP view: owned values vs borrows, `this`, virtual dispatch, downcasts, and how `unsafe` / `unverified` affect OOP code
- [`docs/Ownership/Unsafe_and_Casts.md`](Unsafe_and_Casts.md) — what counts as a raw operation
  (`A`).
- [`std/README.md`](https://github.com/vynlang/vyn/blob/main/std/README.md) — module ↔ docs map (14 modules, 11 pages + `rt`/`start`
  internal).
