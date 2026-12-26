# SnowDesk

Snow for the Windows desktop. It falls over the screen, piles up along the bottom and on top of
open windows, and can be scooped, rolled, thrown and built into snowmen.

**Desktop background:** install [Lively Wallpaper](https://apps.microsoft.com/store/detail/9NTM2QC6QWS7)
and drag `HolidayWorlds.zip`, without extracting it, into the Lively window. That is the drawn version.

**Realistic version, in progress:** the full-size pictures are still being rendered, so there is no zip yet.

It has twelve 3D-rendered places, one for each holiday, and each has its own things to do. It follows the
date; any holiday can also be picked from the calendar button at the top right. Snow and presents belong
to Christmas only. Its sources are in `holidays/`.

| Holiday | Place | What you can do |
|---|---|---|
| New Year's | City harbor | Launch fireworks, start the countdown on the clock tower |
| Lunar New Year | Misty lake with a pavilion | Release paper lanterns, light the firecrackers |
| Valentine's Day | Rainy window with roses | Draw on the foggy glass |
| St. Patrick's Day | Irish hills by the sea | Bring rain and a rainbow, find the four-leaf clover |
| Easter | Garden table | Paint the eggs |
| Eid | Courtyard with a pool | Light brass lanterns that throw patterns on the walls |
| Fourth of July | Lake dock at dusk | Draw with a sparkler, launch fireworks |
| Halloween | Foggy woods | Look around with a flashlight |
| Diwali | Stone floor of oil lamps | Light the lamps, pour colored powder |
| Thanksgiving | Table under a maple | Blow the leaves around |
| Hanukkah | Menorah by a snowy window | Light the candles, spin the dreidel |
| Christmas | Snowy cabin | Build snowmen, throw snowballs, spot Santa |

**New Year's alone:** `NewYearsNight.zip` is only the New Year's harbor. Its sources are in `new-years-night/`.

**Older drawn version:** `snow-day.html` is the first, cartoon-style background as a web page.

**Windows app:** Windows security currently flags this app, and it has not been cleared by Microsoft.
If Windows blocks it, leave it blocked.

**To get it:** open [SnowDesk.zip](SnowDesk.zip), press the download button, extract the zip and
double-click `SnowDesk`.

It does not install itself or start with Windows. It runs when opened and stops with Exit in the
snowflake menu by the clock. Snowmen are saved in `%LOCALAPPDATA%\SnowDesk`, and settings in
`HKCU\Software\SnowDesk`.

The source is in `src/`; `build.sh` builds it on Linux with mingw-w64.
