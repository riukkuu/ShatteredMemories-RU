// The Russian localization of the game (Metallist) sets the letters that look like Latin ones in their Latin
// lookalikes: the font it brings has only the Cyrillic letters that differ from Latin. The game's own strings
// are written that way; any Russian text this port puts into the game's text renderer has to be as well, or
// those letters come out as '?'. (Seen in the pause menu's "Quit to Desktop" line: "?ыйти н? ??б?чий ?т?л".)
#pragma once

#include <string>

namespace shsm::input {

inline std::u16string ru_font(const char16_t* s) {
  std::u16string out;
  for (; *s; ++s) {
    switch (*s) {
      case u'а': out += u'a'; break;
      case u'е': out += u'e'; break;
      case u'о': out += u'o'; break;
      case u'р': out += u'p'; break;
      case u'с': out += u'c'; break;
      case u'у': out += u'y'; break;
      case u'х': out += u'x'; break;
      case u'А': out += u'A'; break;
      case u'В': out += u'B'; break;
      case u'Е': out += u'E'; break;
      case u'З': out += u'3'; break;
      case u'К': out += u'K'; break;
      case u'М': out += u'M'; break;
      case u'Н': out += u'H'; break;
      case u'О': out += u'O'; break;
      case u'Р': out += u'P'; break;
      case u'С': out += u'C'; break;
      case u'Т': out += u'T'; break;
      case u'Х': out += u'X'; break;
      default: out += *s; break;
    }
  }
  return out;
}

}  // namespace shsm::input
