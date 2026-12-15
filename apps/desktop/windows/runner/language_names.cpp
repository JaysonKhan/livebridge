#include "language_names.h"

#include <windows.h>

#include <cstddef>
#include <cstdint>
#include <iterator>
#include <string>

#include "utils.h"

namespace language_names {
namespace {

// The two ICU C functions used, under the plain names icu.dll exports. ICU's UChar is a 16-bit unit like wchar_t on
// Windows, and its UErrorCode is an int-sized enum: 0 is success, above 0 a failure, below 0 a warning.
using GetDisplayLanguage = std::int32_t (*)(const char* locale, const char* display_locale, wchar_t* name,
                                            std::int32_t capacity, int* status);
using StrToUpper = std::int32_t (*)(wchar_t* dest, std::int32_t capacity, const wchar_t* src, std::int32_t length,
                                    const char* locale, int* status);

// U_USING_DEFAULT_WARNING: ICU has no name for the code in that language (nor in its parents) and gave the code back.
constexpr int kUsingDefaultWarning = -127;

struct Icu {
  GetDisplayLanguage display_language = nullptr;
  StrToUpper to_upper = nullptr;
};

// Loaded once and kept for the life of the process; both stay null where Windows has no icu.dll.
const Icu& LoadIcu() {
  static const Icu icu = [] {
    Icu loaded;
    HMODULE module = LoadLibraryExW(L"icu.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (module == nullptr) return loaded;
    loaded.display_language =
        reinterpret_cast<GetDisplayLanguage>(GetProcAddress(module, "uloc_getDisplayLanguage"));
    loaded.to_upper = reinterpret_cast<StrToUpper>(GetProcAddress(module, "u_strToUpper"));
    return loaded;
  }();
  return icu;
}

}  // namespace

livebridge::Json ForBridge(const std::vector<std::string>& codes, const std::string& locale) {
  livebridge::Json names = livebridge::Json::Object{};
  const Icu& icu = LoadIcu();
  if (icu.display_language == nullptr || icu.to_upper == nullptr) return names;
  for (const std::string& code : codes) {
    // One unit is kept back, so the name always ends in the zero the array starts with.
    wchar_t name[128] = {};
    int status = 0;
    const std::int32_t length = icu.display_language(code.c_str(), locale.c_str(), name,
                                                     static_cast<std::int32_t>(std::size(name)) - 1, &status);
    if (status > 0 || status == kUsingDefaultWarning || length <= 0) continue;
    if (Utf8FromUtf16(name) == code) continue;

    // The first letter in upper case, by the rules of the interface language (Turkish i -> İ); the rest as ICU wrote
    // it. A letter outside the Basic Multilingual Plane is two units.
    const std::int32_t first = IS_HIGH_SURROGATE(name[0]) && length > 1 ? 2 : 1;
    wchar_t upper[8] = {};
    int upper_status = 0;
    const std::int32_t upper_length = icu.to_upper(upper, static_cast<std::int32_t>(std::size(upper)) - 1, name,
                                                   first, locale.c_str(), &upper_status);
    std::wstring capitalised = upper_status > 0 || upper_length <= 0
                                   ? std::wstring(name, static_cast<std::size_t>(first))
                                   : std::wstring(upper, static_cast<std::size_t>(upper_length));
    capitalised.append(name + first, static_cast<std::size_t>(length - first));

    const std::string utf8 = Utf8FromUtf16(capitalised.c_str());
    if (!utf8.empty()) names.set(code, utf8);
  }
  return names;
}

}  // namespace language_names
