import 'dart:async';

import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../design/design.dart';
import '../../../models/place_result_model.dart';
import '../../../services/photon_service.dart';
import '../../../services/place_search_session.dart';
import '../../../utils/input_formatters.dart';
import '../../../widgets/location_switch_sheet.dart';
import '../../outings/create/create_strings.dart';

/// Meeting point search: Photon over all of India (`box: null`), debounced, one call in flight (rows as LocationSearchSheet).
class RideMeetSearchSheet extends StatefulWidget {
  const RideMeetSearchSheet({super.key, this.bias, this.search});

  final LatLng? bias;
  final PlaceSearchCall? search;

  static const Duration debounce = Duration(milliseconds: 400);
  static const Key fieldKey = ValueKey('ride_meet_search_field');
  static Key rowKey(int i) => ValueKey('ride_meet_hit_$i');

  /// Test seam: replaces the Photon call of every sheet opened while set.
  @visibleForTesting
  static PlaceSearchCall? searchOverride;

  static PlaceSearchCall photon(LatLng? bias) =>
      (q, token) => PhotonService.search(q, bias: bias, box: null, coarseBias: true, cancelToken: token);

  static Future<PlaceResult?> show(BuildContext context, {LatLng? bias}) => Sheet3D.show<PlaceResult>(
    context,
    builder: (_) => RideMeetSearchSheet(bias: bias, search: searchOverride),
  );

  @override
  State<RideMeetSearchSheet> createState() => _RideMeetSearchSheetState();
}

class _RideMeetSearchSheetState extends State<RideMeetSearchSheet> {
  final _searchCtrl = TextEditingController();
  final ListingTone _tone = ListingTone.indigo;
  late final PlaceSearchSession _session = PlaceSearchSession(widget.search ?? RideMeetSearchSheet.photon(widget.bias));
  Timer? _debounce;

  List<PlaceResult> _results = const [];
  bool _loading = false;
  PlaceSearchStatus? _status;
  String _shownQuery = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _session.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onChanged(String query) {
    _debounce?.cancel();
    final q = query.trim();
    if (!PlaceSearchSession.longEnough(q)) {
      _session.cancel();
      setState(() {
        _results = const [];
        _loading = false;
        _status = q.isEmpty ? null : PlaceSearchStatus.tooShort;
      });
      return;
    }
    setState(() => _loading = true);
    _debounce = Timer(RideMeetSearchSheet.debounce, () => _run(q));
  }

  Future<void> _run(String query) async {
    final q = query.trim();
    if (!PlaceSearchSession.longEnough(q)) return _onChanged(q);
    setState(() => _loading = true);
    final out = await _session.run(q);
    if (!mounted || out.status == PlaceSearchStatus.stale) return;
    setState(() {
      _results = out.results;
      _status = out.status;
      _shownQuery = q;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: listSheetHeight(context, DS.s(615.0)),
    child: Sheet3D(
      tone: _tone,
      art: ListingArt.worldMap,
      centerTitle: false,
      scrollable: false,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetListHeader(tone: _tone, title: CreateStrings.searchTitle),
          SheetSearchField(
            key: RideMeetSearchSheet.fieldKey,
            tone: _tone,
            controller: _searchCtrl,
            autofocus: true,
            hint: CreateStrings.searchField,
            leadingArt: ListingArt.search,
            inputFormatters: noEmojiInputFormatters,
            onChanged: _onChanged,
          ),
          Expanded(child: _body()),
        ],
      ),
    ),
  );

  Widget _body() {
    if (_loading) return sheetSkeleton(twoLines: true);
    final status = _status;
    if (status == null) return sheetStateView(_tone, PlaceSearchStrings.idle);
    final message = PlaceSearchStrings.forStatus(status, _shownQuery);
    if (message != null) {
      final retry = PlaceSearchOutcome(status).isError;
      return sheetStateView(_tone, message, onRetry: retry ? () => _run(_searchCtrl.text) : null);
    }
    return ListView.builder(
      padding: DS.insets(t: 4, b: 8),
      itemCount: _results.length,
      itemBuilder: (context, i) {
        final r = _results[i];
        return SheetListRow(
          key: RideMeetSearchSheet.rowKey(i),
          tone: _tone,
          title: r.name,
          subtitle: r.subtitle.isEmpty ? null : r.subtitle,
          art: ListingArt.roundPushpin,
          divider: i > 0,
          onTap: () => Navigator.pop(context, r),
        );
      },
    );
  }
}
