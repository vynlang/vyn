// E5 test: legacy .cpp extension is rejected by the CLI.
// This test verifies that passing a .cpp/.cc/.cxx/.c file to vyn
// reports an error directing the user to use the .vyn extension.
//
// EXPECT: immediate failure (exit 2) with error message containing
// "no longer accepted" and ".vyn".
//
// NOTE: this file is intentionally NOT valid Vyn code — it must never
// reach the lexer/parser. The CLI rejects it by extension first.

#pragma vyn cnumber

int main() {
    int x = 42;
    return x;
}
