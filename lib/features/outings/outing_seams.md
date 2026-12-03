# OUTING SEAMS (app): frozen by APP-0 in W2 for W3 / W4

Source: `Buddy_resume/trip_simple/arch/LANES.md` 2.1, 2.2, 2.4 and the APP-0 lane. A W3 lane writes these imports from its first line and never waits for a move. A lane that needs a change to a name here stops and reports (request line to APP-0); it never edits an APP-0 file.

## 1. Frozen import paths (package `bakhli`, under `lib/`)

| What | Path | Owner |
|---|---|---|
| Kit (all create-flow widgets) | `design/design.dart` (exports `design/extra/ext_create_flow.dart`) | APP-0 |
| Tokens of the feature | `features/outings/outing_look.dart` (`OutingLook`) | APP-0 |
| Copy | `features/outings/outing_strings.dart` (`OutingStrings`; other lanes: request lines) | APP-0 |
| Server rule mirror | `features/outings/outing_rules.dart` (`OutingRules`, `GenderRuleResult`) | APP-0 |
| Route names / args | `features/outings/outing_route_names.dart` (`OutingRouteNames`, `OutingRouteArgs`) | APP-0 |
| Navigation | `features/outings/outing_nav.dart` (`OutingNav`, `MyOutingsTab`, `TravelPurpose`) | APP-0 |
| Models | `features/outings/models/outing_models.dart` (`Outing`, `OutingPage`, `OutingViewer`, `OutingMemberBlock`, `OutingWhen` = `OutingExact` / `OutingRough` / `OutingAt`, `PersonLite`, `OutingCity`, `GeoPoint`, `GoingPreview`, `OutingPageOf<T>`, `PlanChanged`, enums `OutingKind` (= `ItemKind`), `OutingVisibility {public, friends, private}`, `JoinGender`, `OutingMyState`, `OutingStatus`, `OutingViewerRole`, `NotOpenReason`) | APP-0 |
| Request bodies | `features/outings/models/outing_requests.dart` (`CreateOutingBody.plan / .event`, `UpdateOutingBody`, `TravelBody`, `ResolvePlaceBody.spot / .search`, `PutPlacesBody`, `OutingTime.withOffset`) | APP-0 |
| Places, place refs, cities | `features/outings/models/outing_places.dart` (`OutingPlaces`, `OutingPlace`, `PlaceRef`, `NearestCity`, `EventCityRef`, `EventCityResult`) | APP-0 |
| Join, members, invites | `features/outings/models/outing_join_models.dart` (`JoinResult`, `JoinRequestRow`, `MemberRow`, `BannedMember`, `InviteCandidate`, `OutingInvite`, `InviteLink` (`display` = V2 rule), `InvitePreview`, `InviteCode.fromUri`) | APP-0 |
| Inbox, notices, profile views | `features/outings/models/outing_inbox_models.dart` (`RequestInboxRow`, `NoticeRow`, `NoticeTab`, `ProfileViews`, `ProfileViewRow`) | APP-0 |
| Paths | `features/outings/data/outing_paths.dart` (`OutingPaths`, `OutingMineTab`) | APP-0 |
| Reads and writes | `features/outings/data/outing_repository.dart` (`OutingRepository.instance`, `OutingTransport`, `OutingWire`) | APP-0 |
| Join / link / inbox | `features/outings/data/outing_join_repository.dart` (`OutingJoinRepository.instance`) | APP-0 |
| Errors | `features/outings/data/outing_errors.dart` (`OutingErrorTypes`, sealed `OutingFailure` and its 25 subclasses, `OutingResult<T>` = `OutingOk` / `OutingErr`) | APP-0 |
| Cache | `features/outings/data/outing_cache.dart` (`OutingCache.instance`, `wipeFor(userId)`, `OutingBox`, `MemoryOutingBox`) | APP-0 |
| Draft store | `features/outings/data/outing_draft_store.dart` (`OutingDraftStore.instance`, `wipe()`) | APP-0 |
| Friends | `features/friends/models/friend_models.dart`, `features/friends/data/friends_api.dart` (`FriendsApi.instance`) | APP-0 |
| Limit models (ONE file) | `features/plan_limits/item_limit_models.dart` (`ItemKind`, `ItemLockReason`, `KindLimit`, `SeekerItemLimits`, `LimitData`, `ItemLockedData`, `PlusRequiredData`, `JoinLimitData`, `NewChatLimitData`, `LockedItems`) | APP-0 (moved from `buddy/triplimit/trip_limit_models.dart`) |
| Limit gate, sheet, strings, actions | `features/plan_limits/item_limit_gate.dart` (`ItemLimitGate`), `item_limit_sheet.dart`, `item_limit_strings.dart`, `item_limit_actions.dart` | APP-6 (git mv of `buddy/triplimit/**` as its first task) |
| Seeker plan keys | `features/plan_limits/seeker_plan_keys.dart` | APP-6 (git mv from `social/c/plus/`) |
| Join CTA | `features/outings/requests/join_cta.dart` (`JoinCta({required Outing outing, required VoidCallback onChanged})`; APP-2 passes `page.card`, reads `OutingPage.viewer` itself through the page controller) | APP-4 |
| Friend button | `features/friends/widgets/friend_button.dart` (`FriendButton({required String userId, required FriendState state, bool compact})`) | APP-3 |
| `/social/me` | `features/social/shared/social_me_controller.dart` (`itemLimits`, `counts`, `plus`, `eventCity`, `serverNow()`, `serverOffset`, `invalidate()`, `applyEventCity`, `applyPlusBadge`, `applyFriendRequests`) | APP-0 |
| Live hints | `features/social/shared/social_live.dart` (`SocialLive.trip(tripId, scope)`, `friends`, `friendRequests`, `joinRequests`, `revalidateVisible`, `PlanScopes`) | APP-0 |
| One socket | `services/hub_link.dart` (`HubLink.instance`: `invoke`, `addConnectedListener`, `addRevalidateListener`); facades `ChatHubService`, `NotificationHubService`, `BannerHubService` keep their API | APP-0 |
| Test support | `test/support/five_sizes.dart` (`sevenSizes`, `textScales`, `testSevenSizes`), `test/support/keyboard_probe.dart` (`probeKeyboard`, `setKeyboardInset`, `caretRectOf`, `probeInset`), samples `test/contract_samples/outings/*.json` | APP-0 |

## 2. Seam signatures (LANES 2.4) and where they are

| Seam | Signature | Owner |
|---|---|---|
| `OutingNav` | `openCreate(OutingKind)`, `openPage(String tripId, {bool openRequests, String? memberId})`, `replaceWithPage(tripId)`, `openMyOutings({MyOutingsTab tab, OutingKind? kind})`, `openPlaces(tripId)`, `openDays(tripId)`, `openEdit(tripId)`, `openFeed({OutingKind? kind})`, `openTravelDetails(tripId, TravelPurpose)`, `openInviteFriends(tripId)`, `openInviteLink(tripId)`, `openInvitePreview(String code)`, `openProfileViews()`, `openFriends()`, `openFriendRequests()`; `args()`, `tripIdOf()` | APP-0 |
| `ItemLimitGate.ensureCanCreate(ItemKind) -> Future<bool>` | reads `SocialMeController.to.itemLimits.reached(kind)` (`used >= limit`), single-flight `_checking`, then the sheet built from `LimitData.fromLimits(kind, limits)`; NEVER an HTTP call | APP-6 |
| `ItemLimitGate.handleRefusal(String type, Map data)` | or take an `OutingFailure` (`OutingLimitReached`, `OutingLocked`, `OutingPlusRequired`, `OutingJoinLimit`, `OutingNewChatLimit`) | APP-6 |
| `LockedItemsBanner()`, `PlanStateStrip()`, `UsageMeters()`, `LockedCardLine({required bool owner})`, `LockedPageBanner({required Outing outing})`, `LockedChatBar({required bool owner})`, `LockedItemsSheet.show(context)`, `PlusGate.show(context, feature)` (features `travelMode`, `profileViews`, `groupChat`, `nearMe`, `plusBadge`, `newChats`, `joinRequests`) | as LANES 2.4 | APP-6 |
| `PendingRequestsSheet.show(context, tripId)`, `JoinCta(...)`, `OutingMembersSheet.show(context, tripId)`, `OutingPageMenu.show(context, Outing)` | as LANES 2.4 | APP-4 |
| `FriendButton(...)`, `FriendStateStore.to`, `PlusCrown({required bool show})` | as LANES 2.4 | APP-3 |
| `TravelDetailsGate.ensureExact(context, Outing, TravelMode) -> Future<bool>`, `TripNavigation.openTaxiFlow(context, Outing)`, `openStayFlow(context, Outing)` | as LANES 2.4 | APP-5 |

## 3. Kit constructors (`design/extra/ext_create_flow.dart`)

`CreateFlowScaffold({tone, title, stepIndex, stepCount = 0, question, body, footer, onBack, background, trailing})` (Scaffold `resizeToAvoidBottomInset: false`; header, step bar and question OUTSIDE the body viewport; the viewport ends at the dock; centred at 640; `CreateFlowScaffold.compactOf(context)`) · `FlowHeader({tone, title, onBack, trailing})` · `FlowStepBar({tone, count, index})` · `QuestionBlock({title, sub, art, tone})` (art and sub hide in place with the keyboard open and under `DS.s(140)` of body) · `BigInputField({controller, tone, hint, leadingArt, leadingIcon, maxLength = 60, multiline, action, onSubmitted, focusNode, errorText, autofocus, fieldKey})` (no-emoji formatter, text only in the controller) · `TipsTitle(text)` · `TipRow({text, icon, tone})` · `InfoNote({text, tone, linkLabel, onLink})` · `TallRow({title, sub, leading, trailing, selected, enabled, tone, onTap})` · `RowArtTile({art, tone, alpha})` · `ChoiceRadioCard({title, sub, art, artAlpha = 1, selected, locked, tag, tone, onTap, leading})` · `PlusTag({label})` · `QuickPick({id, label})` + `QuickPickChips({picks, selectedId, onPick, tone})` · `DateFieldPill({tone, value, hint, onTap, label, art})` (= raised `PillPickerField`) · `GlossyCountSlider({value, min = 1, max = 50, onChanged, onChangeEnd, tone, unitLabel})` · `KeyboardDock({child})` (the ONLY keyboard-aware widget) · `FlowCta({label, onNext, tone, onBack, backLabel, loading, secondaryLabel, onSecondary, above})` (`above` = the About chips pinned in the dock) · `PinnedFooter({child, surface})` for screens outside the shell (taxi, stay, edit) · `FlowBody({children, controller, top})` · `CreateHeroCard({tone, title, line, art, actionLabel, onTap, notch = 54, tourKey})` · `FitOrWrapRow({children, spacing, minChildWidth})` (row form; the text form is the existing `FitOrWrap3D` of `pill_buttons_3d.dart`) · `RangeCalendarPage({tone, initialStart, initialEnd, first, last, maxNights, title, saveLabel, tooLongNote, formatRange})` + `RangeCalendarPage.open(context, page)` (frame 3b and R3, on the existing `TemplateCalendarGrid`) · `FlowKeyboard.isOpen / inset / closeAndSettle` (rule 6) · `FlowDebounce` (300 ms) · `FlowLook` (kit tokens).

Reused as they are (no wrapper): steppers = `StepperField`, toggle = `ToneSegmentControl(cellHeight: 44)` (05 section 7 `.tg`; `SlidingTabs` lives under `social/b/widgets/` which APP-7 deletes, so the kit does not depend on it), sheets = `Sheet3D` (height now fixed with the keyboard) / `TripSheetFrame`, dialogs = `Dialog3D`, toasts = `AppToast`.

Keyboard rules for every screen this feature touches (ARCH 8): 1 `resizeToAvoidBottomInset: false` + `KeyboardDock`; 2 viewport ends at the dock (`CreateFlowScaffold` does it; outside it put `PinnedFooter` as the last child of a Column whose first child is `Expanded(scroll view)`); 3 sheets with a text field go through `Sheet3D` (sized once from the closed-keyboard room); 4 tips hide while typing only in the Name steps (`FlowKeyboard.isOpen`); About chips go in `FlowCta.above`; 5 automatic in `QuestionBlock`; 6 `await FlowKeyboard.closeAndSettle(context)` before a dialog; 7 lists in sheets keep `SheetSize.list`; 8 the chat room is the written exception. Every lane proves 1-6 with `test/support/keyboard_probe.dart`.

## 4. Data rules every lane keeps

- One `clientTripId` per create draft (stored in the draft JSON), one `clientRequestId` per screen instance (a `const Uuid().v4()` field of the State), kept across retries.
- Never compose a link: `OutingPage.shareUrl` and `InviteLink.url` are used as sent; the invite code is never shown in full, logged or put in a toast (`InviteLink.display`).
- Visibility is `OutingVisibility`; no model has `isPublic`. Join result is `JoinResult.state` (`requested` 202 / `joined` 200).
- Controllers never fetch on init; the cold-start `/social/me` stays the one `SocialMeController.onInit` load (APP-7 owns the 2-call budget in `main_screen.dart`). Hints come through `SocialLive` (one scope = one targeted refetch); after a reconnect only the visible screen listens to `HubLink.addRevalidateListener` / `SocialLive.revalidateVisible`.
- Page controllers call `HubLink.instance.invoke('WatchOuting', [tripId])` on open and `'UnwatchOuting'` on close (owner or joined only) and listen to `SocialLive.trip(tripId, scope)`.
- Logout / 401 / role change: `OutingCache.instance.wipeFor(userId)` and `OutingDraftStore.instance.wipe()` (wired by APP-7 in the session cleanup).

## 5. Corrected frame table (wins over arch/05 section 8; matrix of record `existing/MOCK_COVERAGE.md` 1-5)

| Frames | Owner lane | Built from (existing) | Kit / seam used | Correction to 05 section 8 |
|---|---|---|---|---|
| 0, 0b | APP-2 | `TripsDiscoveryScreen` in place, `HubTripCard`, hub tiles kept | `CreateHeroCard` x 2 (plan `ListingArt.luggage`, event `ListingArt.loudspeaker`), `PlanStateStrip` + `LockedItemsBanner` under the two cards | BOTH start cards always (RC-7); "Your trips" = 3 cards + See all -> `OutingNav.openMyOutings()`; no paging on the tab |
| 1 | APP-1 | `post_where_step.dart`, `trip_city_sheet.dart` list | `CreateFlowScaffold`, `QuestionBlock`, `BigInputField` (search), `FlowDebounce` | search debounce 300 ms; empty = `OutingStrings.noCityTitle` |
| 2, E3 | APP-1 | wizard name field | `BigInputField`, `TipsTitle`, `TipRow` | tips hide while typing (rule 4); event step ids follow the mock: E2 = Where, E3 = Name |
| 3, 3b, R1, R3 | APP-1 (`RangeCalendarPage` APP-0) | `post_when_step.dart`, `TemplateCalendarGrid` | `ToneSegmentControl`, `DateFieldPill`, `QuickPickChips`, `RangeCalendarPage` | R3 note through `tooLongNote` with `OutingStrings.maxNightsLine` |
| 4, E5 | APP-1 | none | `GlossyCountSlider` | seats are "you are not counted"; goingCount = members + 1 |
| 5, 6, 6b, 6c, E6 | APP-1 | `join_gender_rule.dart` | `ChoiceRadioCard`, `PlusTag`, `InfoNote` | gender from `/social/me.profile.gender`; Other / missing: Men and Women locked + Edit profile link (6c); Women card per `itemLimits.planState`; See Plus -> `PlansBillingScreen` (not `SocialNav.openPlus`) |
| 7, E7 | APP-1 | none | `ChoiceRadioCard` x 3 Public / Friends / Private | three values (RC-4) |
| 8, E8 | APP-1 | `post_about_step.dart` | `BigInputField(multiline)`, `FlowCta(above: chips)` | chips pinned in the dock (rule 4) |
| 9, E9 | APP-1 | `Dialog3D` | `FlowKeyboard.closeAndSettle` first | Invite friends -> `OutingNav.openInviteFriends` (not `invite_people_screen.dart`) |
| E1, E1b, E1c | APP-1 | `LocationController` | `CreateFlowScaffold` without step bar | city = `POST /trips/cities/nearest` (`OutingRepository.nearestCity`); event city stored by `SocialMeApi.setEventCity` |
| E2, E4 | APP-1 | Photon service, `TemplateTimePopup` | `FitOrWrapRow` (date + time stacked at 320 / 1.3) | place -> `OutingRepository.resolvePlace` -> `placeRef` |
| 10, 10b, 13, 16, E10, E11, X1-X5, D1, D2 | APP-2 | `trip_post_screen.dart` (cover, facts, About, owner card) | `OutingLook`, `JoinCta` seam, `OutingPageMenu` seam | X1 one copy for every 404; D1 lock rows incl. "Plan type" locked (RC-4); "+ Add a day" -> `OutingNav.openDays` (manual board, no customize board) |
| 11, 11b, 11c, 11d, J2a-J2g | APP-4 | `join_requests_*`, CTA switch `trip_post_screen.dart:406-460` copied | `Sheet3D(size: list)` | one tap, no note sheet (11c -> 11d); J2g Join for a friend on a Friends plan |
| 12 | APP-2 | `trip_spots_screen.dart` adding mode | `PinnedFooter` | places save on reorder end (no 1,500 ms autosave) |
| 14-14k, E12, E13, R2 | APP-5 | `trip_taxi_request_screen.dart`, `trip_stay_screen.dart`, `trip_stay_enquiry_sheet.dart`, `trip_dates_sheet.dart` | `CreateFlowScaffold` / `PinnedFooter`, `StepperField` | 14f / 14k = `outings/dates/travel_details_screen.dart` (moved `TripDatesSheet`), `PUT /trips/{id}/travel`; no `EventTaxiScreen` (same taxi screen, steps pickup + car) |
| 15, 15b, E14, X4 | APP-2 | `outings/list/my_outings_screen.dart`, `outings/controllers/my_outings_controller.dart` (`MyOutingsController`) | `OutingRepository.mine` + `cachedMine` | One screen, two pages by kind: "My Trips" (plans, also with no kind) and "My Events"; tabs own / Joined / Past; no chips; groups "Dates set" / "Dates open" on the own tab only |
| F1, T1 | APP-2 (+ APP-6 `PlusGate`) | feed list of the old travel buddies screen | `OutingRepository.feed` | public only; Travel mode needs Plus |
| C1-C6, L5 | APP-4 (+ APP-6 `LockedChatBar`) | `dm_room_screen.dart`, safety sheet | `OutingRepository.muteChat` | trip rooms obey only the per-room Mute |
| V1-V4 | APP-4 | `invite_people_screen.dart` | `InviteLink.display`, `OutingJoinRepository.preview / redeem` | V1b has no "Find travellers" button (RC-12); V2 shows `developerbymistake.tech/go/p#` + 6 chars |
| N1-N1c | APP-4 | `notifications_screen.dart` | `OutingJoinRepository.inbox / notices(NoticeTab)` | inline Accept / Decline in the Requests tab |
| P1-P12, PV1, PV2, FF1, G1-G6 | APP-3 | profile, settings, connections screens | `FriendsApi`, `SocialMeApi.profileViews / setPlusBadge / sendFeedback` | push routes `/friends`, `/friend-requests`, `/profile-views` are `OutingRouteNames` |
| S1-S9, L1-L11 | APP-6 | Plans & Billing, `plan_limits/*` | `item_limit_models.dart`, `OutingFailure` | gate reads `/social/me.limits`; no separate slot endpoint |
