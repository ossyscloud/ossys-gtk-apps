// std::char_traits<unsigned int>, for AbiWord's std::basic_string<UT_UCS4Char> (components/ossys-gtk-apps/ports/abiword/build.sh,
// given to every C++ file with -include). libc++ has character traits only for the standard character types (it
// dropped its generic template in LLVM 19); libstdc++, which AbiWord was written against, still has one. This is
// that, for 32-bit code points: everything a basic_string asks of its traits, with loops. GPL-2.0-or-later, OSSys's own.
#ifndef OSSYS_ABIWORD_CHAR_TRAITS_H
#define OSSYS_ABIWORD_CHAR_TRAITS_H
#ifdef __cplusplus
#include <cstddef>
#include <cwchar>
#include <ios>
#include <string>

namespace std {
template <> struct char_traits<unsigned int> {
  using char_type = unsigned int;
  using int_type = unsigned long long;
  using off_type = streamoff;
  using pos_type = streampos;
  using state_type = mbstate_t;

  static void assign(char_type &a, const char_type &b) noexcept { a = b; }
  static bool eq(char_type a, char_type b) noexcept { return a == b; }
  static bool lt(char_type a, char_type b) noexcept { return a < b; }
  static int compare(const char_type *a, const char_type *b, size_t n) noexcept {
    for (size_t i = 0; i < n; i++)
      if (a[i] != b[i]) return a[i] < b[i] ? -1 : 1;
    return 0;
  }
  static size_t length(const char_type *s) noexcept {
    size_t n = 0;
    while (s[n]) n++;
    return n;
  }
  static const char_type *find(const char_type *s, size_t n, const char_type &c) noexcept {
    for (size_t i = 0; i < n; i++)
      if (s[i] == c) return s + i;
    return nullptr;
  }
  static char_type *move(char_type *d, const char_type *s, size_t n) noexcept {
    if (d < s)
      for (size_t i = 0; i < n; i++) d[i] = s[i];
    else
      for (size_t i = n; i > 0; i--) d[i - 1] = s[i - 1];
    return d;
  }
  static char_type *copy(char_type *d, const char_type *s, size_t n) noexcept {
    for (size_t i = 0; i < n; i++) d[i] = s[i];
    return d;
  }
  static char_type *assign(char_type *s, size_t n, char_type c) noexcept {
    for (size_t i = 0; i < n; i++) s[i] = c;
    return s;
  }
  static int_type eof() noexcept { return ~0ULL; }
  static int_type not_eof(int_type c) noexcept { return c == eof() ? 0 : c; }
  static char_type to_char_type(int_type c) noexcept { return char_type(c); }
  static int_type to_int_type(char_type c) noexcept { return int_type(c); }
  static bool eq_int_type(int_type a, int_type b) noexcept { return a == b; }
};
} // namespace std
#endif
#endif
