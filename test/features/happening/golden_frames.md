# Golden frames: What's Happening, people, shell bar (lane XT-GOLD-H)

Mode `--dart-define=UI_SCALE=approved`; rendered by the orchestrator with `--update-goldens` on the two files below only, then compared with the mock. A green golden is not design proof.
Size suffix: `_392x800`, `_320x640`, `_320x640_t13` (text 1.3), `_800x1280` (tablet).

H = `test/features/happening/goldens/happening_frames_golden_test.dart`, P = `test/features/people/goldens/people_frames_golden_test.dart` (goldens beside each file).

| Frame | Lane | Widget file (lib/) | Golden test file | Golden name | Mock source | Signed by |
|---|---|---|---|---|---|---|
| H1 | XA-HAP + XA-PEOPLE | `features/happening/happening_screen.dart`, `widgets/teleport_banner.dart`, `features/people/near/people_near_rail.dart`, `widgets/event_poster_tile.dart` | H | `H1_392x800`, `H1_320x640`, `H1_320x640_t13`, `H1_800x1280` | whats_happening_mock.html H1 | verify round |
| H1 scrolled (H2 merged) | XA-HAP | `widgets/event_poster_tile.dart` (grid) | H | `H1_scrolled_392x800` | whats_happening_mock.html H1/H2 | verify round |
| H1b | XA-PEOPLE (placed by XA-HAP) | `features/people/near/locked_people_block.dart`, `people/widgets/locked_person_card.dart` | H | `H1b_392x800`, `H1b_320x640`, `H1b_320x640_t13` | whats_happening_mock.html H1b | verify round |
| H3 | XA-SHELL | `config/tab_shell.dart`, `config/tab_slot.dart` (`TabSlots.bar`), `design/extra/template_nav.dart` | H | `H3_392x800` | whats_happening_mock.html H3 | verify round |
| E1 | reuse | `features/outings/page/outing_page_screen.dart` (opened from `EventPosterTile`) | H | `E1_392x800` | whats_happening_mock.html E1 | verify round |
| T1 | XA-HAP + XA-KIT | `features/plan_limits/plus_gate.dart` (`single`, airplane art) | H | `T1_392x800` | whats_happening_mock.html T1 | verify round |
| L1 | XA-HAP | `features/happening/widgets/location_off_cards.dart` | H | `L1_392x800`, `L1_320x640`, `L1_320x640_t13` | whats_happening_mock.html L1 | verify round |
| L2 | XA-HAP | `happening_screen.dart` (`StateCard` + `LocationGateActions`) | H | `L2_392x800` | whats_happening_mock.html L2 | verify round |
| H-409 | XA-HAP | `happening_screen.dart` (location block, look of `outing_feed_screen.dart:234-243`) | H | `H-409_392x800` | no mock frame (Z25), signed against the events-feed location block | verify round |
| S1 | XA-HAP | `widgets/happening_skeleton.dart` | H | `S1_392x800` | whats_happening_mock.html S1 | verify round |
| N1 | XA-HAP | `happening_screen.dart` (no people: heading + line) | H | `N1_392x800`, `N1_320x640`, `N1_320x640_t13` | whats_happening_mock.html N1 | verify round |
| N2 | XA-HAP | `happening_screen.dart` (nothing: both headings + line) | H | `N2_392x800` | whats_happening_mock.html N2 | verify round |
| S3 | XA-HAP + XA-SHELL | `happening_screen.dart` (`JourneyBanner3D` over the saved copy) | H | `S3_392x800`, `S3_320x640`, `S3_320x640_t13` | whats_happening_mock.html S3 | verify round |
| S4 | XA-HAP | `happening_screen.dart` (`StateCard.error`) | H | `S4_392x800` | whats_happening_mock.html S4 | verify round |
| G1 | XA-PEOPLE | `features/people/near/people_near_screen.dart` | P | `G1_392x800`, `G1_320x640`, `G1_320x640_t13` | whats_happening_mock.html G1 | verify round |
| P1 | reuse | `features/social/a/profile/traveller_profile_screen.dart` (from a G1 card) | P | `P1_392x800`, `P1_320x640`, `P1_320x640_t13` | profile_settings_mock.html P4a | verify round |
| P2 | reuse | same + `features/friends/widgets/friend_button.dart` (pending + toast) | P | `P2_392x800` | profile_settings_mock.html P4b | verify round |
| E-P1 | reuse | `traveller_profile_screen.dart` (from a Recommended rail card) | P | `E-P1_392x800`, `E-P1_320x640`, `E-P1_320x640_t13` | explore_tab_mock.html E-P1 | verify round |
| E-P2 | reuse | same (Request pending + toast) | P | `E-P2_392x800` | explore_tab_mock.html E-P2 | verify round |
| E-P3 | reuse | `features/social/shared/widgets/person_actions.dart` (menu) | P | `E-P3_392x800` | explore_tab_mock.html E-P3 | verify round |
| E-P4 | reuse | `features/buddy/buddies/widgets/block_dialog.dart` | P | `E-P4_392x800` | explore_tab_mock.html E-P4 | verify round |
| E-P5 | reuse | `features/friends/widgets/friend_limit_sheet.dart` (429 FriendDailyLimit) | P | `E-P5_392x800` | explore_tab_mock.html E-P5 | verify round |
