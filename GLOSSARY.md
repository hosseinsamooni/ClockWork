# ClockWork

Domain language for macOS date, time, time zone, and region control in ClockWork.

## Language

**System Region**:
The country or territory selected for formatting dates, times, numbers, and currency, independent of **Display Language**.
_Avoid_: Locale, country setting

**Display Language**:
The primary language used for user interface text, preserved when changing the **System Region**.
_Avoid_: UI language, preferred language

**Locale Identifier**:
The combined language-and-region code (such as `en_US` or `en_GB`) that pairs a **Display Language** with a **System Region**.
_Avoid_: Region ID, locale string
