#ifndef RUNNER_LANGUAGE_NAMES_H_
#define RUNNER_LANGUAGE_NAMES_H_

#include <string>
#include <vector>

#include "livebridge/json.h"

// Language names in the interface language, for the bridge's `languageNames` (docs/bridge-contract.md): the Windows
// twin of `Locale.localizedString(forLanguageCode:)` in MainFlutterWindow.swift. The names come from the ICU that
// Windows itself ships (icu.dll, Windows 10 version 1903 and later). It is loaded when first needed, not linked, so
// an older Windows still starts the app and gets no names: the app then shows its own or the English ones.
namespace language_names {

// Code -> name of each of `codes` in the language `locale` ("uz", "ru", ...), first letter capitalised. A code the
// system has no name for in that language is left out.
livebridge::Json ForBridge(const std::vector<std::string>& codes, const std::string& locale);

}  // namespace language_names

#endif  // RUNNER_LANGUAGE_NAMES_H_
