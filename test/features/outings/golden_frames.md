# Golden frames of the plans and events build (one list for the verifiers)

Mode: `--dart-define=UI_SCALE=approved`. Render with `--update-goldens` on these files only, then compare against the mock frames
(`F:/Dhasu/Mode/create_plan_mock.html`, `F:/Dhasu/Mode/profile_settings_mock.html`). A green golden is not design proof.

| Lane | Frames | Golden test file |
|---|---|---|
| APP-1 | 1, 2, 3, 3b, R3, 4, R1, 5, 6, 6b, 6c, 7, 8, 9, E1, E1b, E1c, E2-E9 (text steps also `_kb`) | `test/features/outings/create/outing_create_golden_test.dart` (frame table: `create/GOLDEN_FRAMES.md`) |
| APP-2 | 0, 0b | `test/features/trip/trips_discovery_screen_test.dart` |
| APP-2 | 10, 10b, 13 (page), 14 (card), 16, E10, E11, X1, X2, X3, X5 | `test/features/outings/page/outing_page_screen_test.dart` |
| APP-2 | 12, 13, D2 | `test/features/outings/places/outing_places_list_test.dart`, `outing_days_board_test.dart` |
| APP-2 | 15, 15b, X4, E14 | `test/features/outings/list/my_outings_screen_test.dart` |
| APP-2 | D1 | `test/features/outings/edit/outing_edit_screen_test.dart` |
| APP-2 | F1, T1, P12 | `test/features/outings/feed/outing_feed_screen_test.dart` |
| APP-3 | P1-P12, P4d, PV1, PV2, G1-G6 | `test/features/friends/goldens/app3_frames_golden_test.dart` |
| APP-4 | 11, 11b | `test/features/outings/requests/pending_requests_sheet_test.dart` |
| APP-4 | 11c, 11d, J2a-J2g, V4 | `test/features/outings/requests/join_cta_test.dart` |
| APP-4 | C1, C4, C4b, C6 | `test/features/social/c/plan_chat_outing_test.dart` |
| APP-4 | C2, C3 | `test/features/outings/requests/outing_members_sheet_test.dart` |
| APP-4 | C5a-C5e | `test/features/outings/requests/outing_page_menu_test.dart` |
| APP-4 | V1, V1b, V2, V3 | `test/features/outings/invite/invite_test.dart` |
| APP-4 | N1, N1b, N1c | `test/features/requests_inbox/requests_inbox_test.dart` |
| APP-5 | 14a-14k, E12, E13, R2 | `test/features/outings/goldens/app5_frames_golden_test.dart` |
| APP-6 | S1-S9, S6h, L1-L11 | `test/features/plan_limits/plan_limits_golden_test.dart` |
