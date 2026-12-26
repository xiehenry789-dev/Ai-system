# SnowDesk

Snow for the Windows desktop. It falls over the screen, piles up along the bottom and on top of
open windows, and can be scooped, rolled, thrown and built into snowmen.

**No-download version:** `snow-day.html` is the same background as a web page. Open it in any browser.

**Desktop background:** install [Lively Wallpaper](https://apps.microsoft.com/store/detail/9NTM2QC6QWS7)
and drag `HolidayWorlds.zip`, without extracting it, into the Lively window.

It follows the date, and any holiday can be picked under Holiday in the snowflake menu. Each of the
twelve has its own place and its own things to do; only Christmas and plain winter have snow.

![All twelve holidays](all-holidays.jpg)

**New Year's:** `NewYearsNight.zip` is a separate, realistic background: a 3D-rendered harbor city with live
fireworks, a clock tower that shows the real time, and a drone countdown at midnight on New Year's Eve.
Its sources are in `new-years-night/`.

![New Year's Night](new-years-night.jpg)

**Windows app:** Windows security currently flags this app, and it has not been cleared by Microsoft.
If Windows blocks it, leave it blocked.

**To get it:** open [SnowDesk.zip](SnowDesk.zip), press the download button, extract the zip and
double-click `SnowDesk`.

It does not install itself or start with Windows. It runs when opened and stops with Exit in the
snowflake menu by the clock. Snowmen are saved in `%LOCALAPPDATA%\SnowDesk`, and settings in
`HKCU\Software\SnowDesk`.

The source is in `src/`; `build.sh` builds it on Linux with mingw-w64.
