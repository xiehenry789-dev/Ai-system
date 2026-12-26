# SnowDesk

Snow for the Windows desktop. It falls over the screen, piles up along the bottom and on top of
open windows, and can be scooped, rolled, thrown and built into snowmen.

**No-download version:** `snow-day.html` is the same snow as a web page, with its own small windows for
snow to land on. Open it in any browser.

**Desktop background:** install [Lively Wallpaper](https://apps.microsoft.com/store/detail/9NTM2QC6QWS7)
and drag `HolidaySnow.zip`, without extracting it, into the Lively window.

The background follows the date: New Year's, Lunar New Year, Valentine's Day, St. Patrick's Day, Easter,
Eid, Fourth of July, Halloween, Diwali, Thanksgiving, Hanukkah and Christmas, with plain seasons between.
Any holiday can also be picked under Holiday in the snowflake menu.

`NewYearSnow.zip` is the same background, set to open on New Year's.

**Windows app:** Windows security currently flags this app, and it has not been cleared by Microsoft.
If Windows blocks it, leave it blocked.

**To get it:** open [SnowDesk.zip](SnowDesk.zip), press the download button, extract the zip and
double-click `SnowDesk`.

It does not install itself or start with Windows. It runs when opened and stops with Exit in the
snowflake menu by the clock. Snowmen are saved in `%LOCALAPPDATA%\SnowDesk`, and settings in
`HKCU\Software\SnowDesk`.

The source is in `src/`; `build.sh` builds it on Linux with mingw-w64.
