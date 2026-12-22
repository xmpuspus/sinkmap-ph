# Known faults that still need a fix

## The "Watch it sink" slider shows Metro Manila's number for every city

Found on 2026-12-23. The live site has this fault.

The date and the map picture are correct. The number beside the date always comes from
Metro Manila. A reader who looks at Cebu sees a value three times too large.

To see it:

1. Open the map.
2. In **Find your city**, select **Cebu / Mandaue**.
3. Click **Watch it sink**.
4. Move the time slider to the end, October 2025.

The slider shows 325 mm. Cebu's own value for that date is 101 mm.

| City | Shown at October 2025 | Its own value (mm) |
| --- | --- | --- |
| Metro Manila / Bulacan | 325 mm | 325 |
| Cebu / Mandaue | 325 mm | 101 |
| Iloilo City | 325 mm | 102 |
| Dagupan / Pangasinan | 325 mm | 151 |
| Bacolod / Negros | 325 mm | 92 |
| Tacloban / Leyte | 325 mm | 82 |
| Cavite coast (Manila Bay) | 325 mm | 119 |

Cause: `updateFrameLabel()` in `web/index.html` reads `CITIES[0].lapse`, and the first
city in `web/data/cities.json` is Metro Manila. The own values are `cum_mm` in the same
file.

A fix must also decide what to show when the map shows more than one city.
