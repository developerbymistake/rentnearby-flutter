# Explore and Search golden frames (lane XT-GOLD-E)

Mock: `F:/Dhasu/Mode/explore_all_mock.html` section A (also `F:/Dhasu/Mode/explore_tab_mock.html`). Rendered in `--dart-define=UI_SCALE=approved`.
Size tags: `392` = 392x800, `320` = 320x640, `392_t13` = 392x800 with text 1.3, `tablet` = 800x1280. Golden files sit beside the test in `test/features/explore/goldens/`.
E = `test/features/explore/goldens/explore_frames_golden_test.dart`, S = `test/features/explore/goldens/search_frames_golden_test.dart`.

| Frame | Lane | Widget file (under `lib/`) | Golden test file | Golden name | Mock source (file + section) | Signed by |
|---|---|---|---|---|---|---|
| E-B1 | XA-HOME (+ XA-KIT cards) | `screens/home_screen.dart`, `features/explore/home/explore_search_pill.dart`, `explore_home_body.dart`, `recommended_rail.dart`, `plans_rail.dart`, `features/trip/widgets/trip_popular_rail.dart` | E | `E-B1_392.png`, `E-B1_320.png`, `E-B1_392_t13.png`, `E-B1_tablet.png`, `E-B1_full_392.png` (392x2600, whole page), `E-B1_end_392.png` (scrolled to Follow us) | explore_all_mock.html A, E-B1 | |
| S1 | XA-HOME | `features/explore/home/explore_search_pill.dart` (placed by `screens/home_screen.dart`) | E | `S1_392.png`, `S1_320.png`, `S1_392_t13.png` | explore_all_mock.html A, S1 | |
| E-N1 | XA-HOME | `features/explore/home/explore_home_body.dart` | E | `E-N1_392.png`, `E-N1_320.png`, `E-N1_392_t13.png` | explore_all_mock.html A, E-N1 | |
| E-N2 | XA-HOME | `features/explore/home/explore_home_body.dart` | E | `E-N2_392.png`, `E-N2_320.png`, `E-N2_392_t13.png` | explore_all_mock.html A, E-N2 | |
| E-S2 | XA-HOME | `features/seeker_home/seeker_home_parts.dart` (`SeekerHomeSkeleton`) | E | `E-S2_392.png`, `E-S2_320.png`, `E-S2_392_t13.png` | explore_all_mock.html A, E-S2 | |
| E-S3 | XA-HOME | `features/explore/home/explore_home_body.dart` (`StateCard.error`) | E | `E-S3_392.png`, `E-S3_320.png`, `E-S3_392_t13.png` | explore_all_mock.html A, E-S3 | |
| E-S4 | XA-HOME | `features/explore/home/explore_home_body.dart` (`SeekerRailsErrorCard`) | E | `E-S4_392.png`, `E-S4_320.png`, `E-S4_392_t13.png` | explore_all_mock.html A, E-S4 | |
| E-L0 | XA-HOME | `features/explore/home/explore_plans_list_screen.dart` (Trending) | E | `E-L0_392.png`, `E-L0_320.png`, `E-L0_392_t13.png` | explore_all_mock.html A, E-L0 | |
| E-L1 | XA-HOME | `features/explore/home/explore_plans_list_screen.dart` (Upcoming) | E | `E-L1_392.png`, `E-L1_320.png`, `E-L1_392_t13.png` | explore_all_mock.html A, E-L1 | |
| E-D1 | XA-HOME | `features/explore/home/explore_destinations_screen.dart` | E | `E-D1_392.png`, `E-D1_320.png`, `E-D1_392_t13.png` | explore_all_mock.html A, E-D1 | |
| S2 | XA-SEARCH | `features/explore/search/explore_search_screen.dart` | S | `S2_392.png`, `S2_320.png`, `S2_392_t13.png` | explore_all_mock.html A, S2 | |
| S3 | XA-SEARCH | `features/explore/search/place_search_page.dart` | S | `S3_392.png`, `S3_320.png`, `S3_392_t13.png`, `S3_kb_392.png`, `S3_kb_320.png`, `S3_kb_392_t13.png` | explore_all_mock.html A, S3 | |
| S4 | XA-SEARCH | `features/explore/search/explore_search_screen.dart` | S | `S4_392.png`, `S4_320.png`, `S4_392_t13.png` | explore_all_mock.html A, S4 | |
| S5a | XA-SEARCH | `design/extra/ext_create_flow.dart` (`RangeCalendarPage` stacked), `design/extra/template_calendar.dart` | S | `S5a_392.png`, `S5a_320.png`, `S5a_392_t13.png` | explore_all_mock.html A, S5a | |
| S5b | XA-SEARCH | same as S5a | S | `S5b_392.png`, `S5b_320.png`, `S5b_392_t13.png` | explore_all_mock.html A, S5b | |
| S5c | XA-SEARCH | same as S5a | S | `S5c_392.png`, `S5c_320.png`, `S5c_392_t13.png` | explore_all_mock.html A, S5c | |
| S5d | XA-SEARCH | `features/explore/search/explore_search_screen.dart` | S | `S5d_392.png`, `S5d_320.png`, `S5d_392_t13.png` | explore_all_mock.html A, S5d | |
| S6 | XA-SEARCH | `features/explore/search/explore_search_screen.dart` (`AppToast`) | S | `S6_392.png`, `S6_320.png`, `S6_392_t13.png` | explore_all_mock.html A, S6 | |
| S7 | XA-SEARCH | `features/explore/search/city_plans_screen.dart` | S | `S7_392.png`, `S7_320.png`, `S7_392_t13.png` | explore_all_mock.html A, S7 | |
| S7b | reuse (XA-SEARCH check) | `features/outings/page/outing_page_screen.dart`, `features/outings/requests/join_cta.dart` | S | `S7b_392.png`, `S7b_320.png`, `S7b_392_t13.png` | explore_all_mock.html A, S7b (create_plan_mock.html J2d) | |
| S8 | XA-SEARCH | `features/explore/search/search_results_screen.dart`, `plans_results_tab.dart` | S | `S8_392.png`, `S8_320.png`, `S8_392_t13.png` | explore_all_mock.html A, S8 | |
| S9 (switch off) | XA-PEOPLE | `features/people/going/people_going_tab.dart`, `features/people/widgets/person_portrait_card.dart`, `locked_person_card.dart` | S | `S9_392.png`, `S9_320.png`, `S9_392_t13.png` | explore_all_mock.html A, S9 | |
| S9 (switch on) | XA-PEOPLE | same as S9 | S | `S9_on_392.png`, `S9_on_320.png`, `S9_on_392_t13.png` | explore_all_mock.html A, S9 | |
| S10 (switch off) | XA-PEOPLE | `features/people/going/refine_people_sheet.dart` | S | `S10_392.png`, `S10_320.png`, `S10_392_t13.png` | explore_all_mock.html A, S10 | |
| S10 (switch on) | XA-PEOPLE | same as S10 | S | `S10_on_392.png`, `S10_on_320.png`, `S10_on_392_t13.png` | explore_all_mock.html A, S10 | |
| S11 | XA-SEARCH | `features/explore/search/refine_plans_sheet.dart` | S | `S11_392.png`, `S11_320.png`, `S11_392_t13.png` | explore_all_mock.html A, S11 | |

Not in this table: E-P1..E-P5 (traveller profile, reused AS IS) and every Happening / people-near frame: `test/features/happening/golden_frames.md` (XT-GOLD-H). E-I and section C Map are not built.
