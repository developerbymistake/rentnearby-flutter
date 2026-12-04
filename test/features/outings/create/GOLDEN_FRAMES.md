# APP-1 golden frames (R-U42)

Test: `test/features/outings/create/outing_create_golden_test.dart`. Files: `test/features/outings/create/goldens/frame_<id>_<w>x<h>[_kb].png`.
Sizes: 360x800 and 320x568. `_kb` = keyboard open (inset 300) for the text steps.

| Frame | Mock (`create_plan_mock.html`) | States in the file |
|---|---|---|
| 1 | Where to next? | closed, `_kb` |
| 2 | Name your plan | closed, `_kb` |
| 3 | When: exact date | closed |
| 3b | Range calendar (Dec 6 - Dec 8) | closed |
| R3 | Range over 5 nights (Dec 6 - Dec 14), red note, Save grey | closed |
| 4 | When: roughly | closed |
| R1 | Months sheet over frame 4 | closed |
| 5 | How many can join? | closed |
| 6 | Who can join? (a man) | closed (the red toast of the mock is shown only on a tap of Women; not in the golden) |
| 6b | Who can join? (a woman, no Plus) | closed |
| 6c | Who can join? (gender missing) | closed |
| L9-pending | Who can join? (a woman, Plus purchase pending): Women locked, line `womenPending` | closed |
| L9-paused | Who can join? (a woman, Plus paused in Google Play): Women locked, paused line + Resume | closed |
| 7 | Public or private? (three cards, Public picked) | closed |
| 8 | Tell travellers about it | closed, `_kb` |
| 9 | Plan created dialog over frame 8 | closed |
| E1 | Event: allow location | closed |
| E1b | Event: location is off | closed |
| E1c | Event: not open in your area | closed |
| E2 | Where is it happening? (district cities, Nainital picked) | closed, `_kb` |
| E3 | Name your event | closed, `_kb` |
| E4 | When is it? (Dec 7, 6:00 PM) | closed |
| E5 | How many can join? (20) | closed |
| E6 | Who can join? (event, a man) | closed |
| E7 | Public or private? (event) | closed |
| E8 | Tell people about it | closed, `_kb` |
| E9 | Event created dialog over frame E8 | closed |
