import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../config/module_palette.dart';
import '../design/design.dart';
import '../models/place_result_model.dart';
import '../services/photon_service.dart';
import '../services/place_search_session.dart';
import '../utils/input_formatters.dart';
import 'location_switch_sheet.dart';

class LocationSearchSheet extends StatefulWidget {
  final LatLng? bias;
  final ModulePalette palette;
  final String? preferState;
  final PlaceSearchCall? search;
  const LocationSearchSheet(
      {super.key,
      this.bias,
      this.palette = templateModulePalette,
      this.preferState,
      @visibleForTesting this.search});

  static const Duration debounce = Duration(milliseconds: 400);

  static Future<PlaceResult?> show(BuildContext context,
      {LatLng? bias,
      ModulePalette palette = templateModulePalette,
      String? preferState,
      @visibleForTesting PlaceSearchCall? search}) {
    return Sheet3D.show<PlaceResult>(
      context,
      builder: (_) => LocationSearchSheet(
          bias: bias, palette: palette, preferState: preferState, search: search),
    );
  }

  @override
  State<LocationSearchSheet> createState() => _LocationSearchSheetState();
}

class _LocationSearchSheetState extends State<LocationSearchSheet>
    with TickerProviderStateMixin {
  final _searchCtrl = TextEditingController();
  late final ListingTone _tone = moduleToneFor(widget.palette);
  late final PlaceSearchSession _session = PlaceSearchSession(widget.search ??
      (q, token) => PhotonService.search(q,
          bias: widget.bias, preferState: widget.preferState, cancelToken: token));
  Timer? _debounce;
  late final AnimationController _enter = AnimationController(
      duration: const Duration(milliseconds: 600), vsync: this)
    ..forward();
  late final AnimationController _rows = AnimationController(
      duration: const Duration(milliseconds: 600), vsync: this)
    ..forward();

  List<PlaceResult> _results = [];
  bool _loading = false;
  PlaceSearchStatus? _status;
  String _shownQuery = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _session.dispose();
    _searchCtrl.dispose();
    _enter.dispose();
    _rows.dispose();
    super.dispose();
  }

  void _onChanged(String query) {
    _debounce?.cancel();
    final q = query.trim();
    if (q.isEmpty || !PlaceSearchSession.longEnough(q)) {
      _session.cancel();
      setState(() {
        _results = [];
        _loading = false;
        _status = q.isEmpty ? null : PlaceSearchStatus.tooShort;
      });
      return;
    }
    setState(() => _loading = true);
    _debounce = Timer(LocationSearchSheet.debounce, () => _runSearch(q));
  }

  Future<void> _runSearch(String query) async {
    final q = query.trim();
    if (!PlaceSearchSession.longEnough(q)) {
      _onChanged(q);
      return;
    }
    setState(() => _loading = true);
    final out = await _session.run(q);
    if (!mounted || out.status == PlaceSearchStatus.stale) return;
    setState(() {
      _results = out.results;
      _status = out.status;
      _shownQuery = q;
      _loading = false;
    });
    if (out.status == PlaceSearchStatus.results) _rows.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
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
            SheetListHeader(tone: _tone, title: 'Search location'),
            TemplateEntrance(
              animation: templateInterval(_enter, 0, 2),
              animationController: _enter,
              child: _buildSearchBox(),
            ),
            Expanded(
              child: TemplateEntrance(
                animation: templateInterval(_enter, 1, 2),
                animationController: _enter,
                child: _buildBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBox() {
    return SheetSearchField(
      tone: _tone,
      controller: _searchCtrl,
      autofocus: true,
      hint: 'Search area, locality, landmark...',
      leadingArt: ListingArt.search,
      inputFormatters: noEmojiInputFormatters,
      onChanged: _onChanged,
    );
  }

  Widget _buildBody() {
    if (_loading) return sheetSkeleton(twoLines: true);
    final status = _status;
    if (status == null) return sheetStateView(_tone, PlaceSearchStrings.idle);
    final message = PlaceSearchStrings.forStatus(status, _shownQuery);
    if (message != null) {
      final retry = PlaceSearchOutcome(status).isError;
      return sheetStateView(_tone, message,
          onRetry: retry ? () => _runSearch(_searchCtrl.text) : null);
    }
    final count = math.min(_results.length, 10);
    return ListView.builder(
      padding: DS.insets(t: 4, b: 8),
      itemCount: _results.length,
      itemBuilder: (context, i) {
        final result = _results[i];
        return TemplateEntrance(
          animation: templateInterval(_rows, math.min(i, count - 1), count),
          animationController: _rows,
          child: SheetListRow(
            tone: _tone,
            title: result.name,
            subtitle: result.subtitle.isEmpty ? null : result.subtitle,
            art: ListingArt.roundPushpin,
            divider: i > 0,
            onTap: () => Navigator.pop(context, result),
          ),
        );
      },
    );
  }
}
