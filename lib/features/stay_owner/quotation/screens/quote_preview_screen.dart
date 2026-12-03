import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/app_routes.dart';
import '../../../../controllers/plan_controller.dart';
import '../../../../design/design.dart';
import '../../../../utils/app_toast.dart';
import '../../../owner_core/ui/owner_ui.dart';
import '../../calendar/widgets/stay_calendar_widgets.dart';
import '../../strings/stay_quote_strings.dart';
import '../../widgets/stay_widgets.dart';
import '../controllers/quote_download_controller.dart';
import '../controllers/quote_form_controller.dart';
import '../model/quote_money.dart';
import '../model/quote_source.dart';
import '../pdf/quote_engine.dart';
import '../pdf/quote_log.dart';
import '../pdf/quote_page_image.dart';
import '../pdf/quote_preview_runner.dart';
import '../pdf/quote_templates.dart';
import '../widgets/quote_calm_limit_sheet.dart';
import '../widgets/quote_line_card.dart';
import '../widgets/quote_plain_rows.dart';
import '../widgets/quote_usage_line.dart';

// The A4 page as an image (offline, no PDF, no count) with the design chips, then Download PDF.
class QuotePreviewScreen extends StatefulWidget {
  const QuotePreviewScreen({super.key, required this.args, this.source, this.engine, this.offline});

  final Map<String, dynamic> args;
  final QuoteSource? source;
  final QuoteEngineApi? engine;
  final QuoteOfflineCheck? offline;

  static const int maxWidthPx = 1080;
  static const Duration imageWait = Duration(seconds: 5);

  @override
  State<QuotePreviewScreen> createState() => _QuotePreviewScreenState();
}

class _QuotePreviewScreenState extends State<QuotePreviewScreen> {
  late final QuoteSource _source = widget.source ?? AppQuoteSource();
  late final QuoteEngineApi _engine = widget.engine ?? QuoteEngine.instance;
  late final QuotePreviewRunner _runner = QuotePreviewRunner(_engine);
  QuoteFormController? _c;
  QuoteDownloadController? _dl;
  bool _owns = false;
  List<ui.Image> _pages = const [];
  List<TransformationController> _zoom = const [];
  final _zoomed = ValueNotifier<bool>(false);
  String? _error;
  String? _code;
  bool _tooLong = false;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final had = QuoteFormController.maybe;
    final QuoteFormController? c;
    try {
      c = await QuoteFormController.open(widget.args, _source);
    } catch (e) {
      final f = QuoteEngineException.from(e, 'open');
      QuoteLog.warn('preview open failed: ${f.code} $e');
      if (!_disposed) _fail(f.failure, f.code);
      return;
    }
    if (!mounted) return;
    if (c == null) {
      Get.back<void>();
      return;
    }
    final form = c;
    setState(() {
      _c = form;
      _owns = !identical(had, form);
      _dl = QuoteDownloadController(form: form, source: _source, engine: _engine, offline: widget.offline);
    });
    Future<void>? late;
    if (!_source.offline) {
      Future<void>? fetch;
      try {
        fetch = _source.ensureImages(form.business.value.assetsVersion);
        await fetch.timeout(QuotePreviewScreen.imageWait);
      } on TimeoutException {
        late = fetch;
        QuoteLog.warn('images slow: preview shown without waiting');
      } catch (e) {
        QuoteLog.warn('images not fetched: $e');
      }
      if (!mounted) return;
    }
    await _render(form);
    if (late != null) unawaited(_redrawWhenFetched(form, late));
  }

  Future<void> _redrawWhenFetched(QuoteFormController form, Future<void> fetch) async {
    try {
      await fetch;
    } catch (e) {
      QuoteLog.warn('images not fetched: $e');
      return;
    }
    if (!mounted || (_dl?.busy.value ?? false)) return;
    await _render(form);
  }

  int _widthPx() {
    return math.min((MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round(), QuotePreviewScreen.maxWidthPx);
  }

  void _fail(QuoteEngineFailure failure, String code) => setState(() {
        _error = QuoteDownloadController.messageOf(failure);
        _code = failure == QuoteEngineFailure.renderFailed ? code : null;
      });

  void _clear() {
    final old = _pages;
    setState(() {
      _pages = const [];
      _error = null;
      _code = null;
      _tooLong = false;
      for (final z in _zoom) {
        z.value = Matrix4.identity();
      }
    });
    QuotePageImage.disposeAll(old);
  }

  // The runner keeps only the newest request, so quick chip taps never show an older design.
  Future<void> _render(QuoteFormController c) async {
    _clear();
    final out = await _runner.run(QuoteTemplates.safe(c.draft.value.template), c.doc, widthPx: _widthPx(), watermark: c.business.value.previewWatermark);
    if (_disposed) {
      if (out is QuotePreviewReady) QuotePageImage.disposeAll(out.images);
      return;
    }
    switch (out) {
      case QuotePreviewReady(:final images, :final tooLong):
        setState(() {
          if (_zoom.length != images.length) _resetZoom(images.length);
          _pages = images;
          _tooLong = tooLong;
        });
      case QuotePreviewFailed(:final failure, :final code):
        _fail(failure, code);
      case QuotePreviewStale():
        break;
    }
  }

  Future<void> _retry() async {
    final c = _c;
    if (c == null) {
      setState(() => _error = null);
      await _start();
      return;
    }
    await _render(c);
  }

  Future<void> _choose(String id) async {
    final c = _c;
    if (c == null || (_dl?.busy.value ?? false) || QuoteTemplates.safe(c.draft.value.template) == id) return;
    c.setTemplate(id);
    await _render(c);
  }

  // One zoom per page; while a page is zoomed the list stops scrolling, so a drag pans the page instead of fighting the list.
  void _resetZoom(int n) {
    for (final z in _zoom) {
      z.dispose();
    }
    _zoomed.value = false;
    _zoom = [
      for (var i = 0; i < n; i++) TransformationController()..addListener(_onZoom),
    ];
  }

  void _onZoom() => _zoomed.value = _zoom.any((z) => z.value.getMaxScaleOnAxis() > 1.01);

  @override
  void dispose() {
    _disposed = true;
    _runner.cancel();
    for (final z in _zoom) {
      z.dispose();
    }
    _zoomed.dispose();
    QuotePageImage.disposeAll(_pages);
    if (_owns && identical(QuoteFormController.maybe, _c)) Get.delete<QuoteFormController>(tag: QuoteFormController.tag, force: true);
    super.dispose();
  }

  Future<void> _download() async {
    final dl = _dl;
    if (dl == null) return;
    final r = await dl.download();
    if (!mounted) return;
    switch (r) {
      case QuoteDownloadSaved saved:
        if (Get.isRegistered<PlanController>()) Get.find<PlanController>().invalidate().ignore();
        setState(() {});
        await QuoteSavedSheet.show(context, result: saved, template: QuoteTemplates.of(_c!.draft.value.template).name, total: _c!.totals.total, engine: _engine);
      case QuoteDownloadLimit limit:
        await QuoteLimitSheets.show(context, used: limit.used, limit: limit.limit, canUpgrade: limit.canUpgrade, resetsAt: limit.resetsAt);
        // The owner may have bought Plus from the sheet: the next tap must see the new limit.
        await _source.refreshUsage();
        if (mounted) setState(() {});
      case QuoteDownloadMessage message:
        AppToast.info(message.text);
      case QuoteDownloadInvalid():
        AppToast.info(StayQuoteStrings.fixForm);
    }
  }

  String _footLine(QuoteFormController c) {
    final res = c.draft.value.reservation;
    if (res != null && res.freeAt(DateTime.now())) return StayQuoteStrings.freeUntil(res.freeUntil.toLocal());
    return StayQuoteStrings.downloadsLine(QuoteUsageSource.view(hub: _source.usage).line1);
  }

  Widget _chip(QuoteTemplateInfo t, bool on) => Semantics(
        button: true,
        selected: on,
        label: t.name,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('quote_design_${t.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _choose(t.id),
          child: Container(
            padding: DS.sym(h: 4, v: 7),
            decoration: BoxDecoration(
              color: on ? DesignColors.brandTint : DesignColors.surface,
              borderRadius: DS.circular(16),
              border: Border.all(color: on ? DesignColors.brandRoyal : Colors.transparent, width: DS.s(2)),
              boxShadow: DS.shadows(Ink3D.softShadow),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                width: DS.s(56),
                height: DS.s(56) * 1123 / 794,
                child: Image.asset(t.thumb, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
              ),
              Gap.v(5),
              FittedBox(fit: BoxFit.scaleDown, child: Text(t.name, maxLines: 1, style: QuoteText.label)),
            ]),
          ),
        ),
      );

  List<Widget> _picker(QuoteFormController c) {
    final selected = QuoteTemplates.safe(c.draft.value.template);
    return [
      Row(children: [
        for (var i = 0; i < QuoteTemplates.all.length; i++) ...[
          if (i > 0) Gap.h(9),
          Expanded(child: _chip(QuoteTemplates.all[i], QuoteTemplates.all[i].id == selected)),
        ],
      ]),
      Padding(
        padding: DS.insets(t: 7, b: 4),
        child: Text(QuoteTemplates.of(selected).sub, textAlign: TextAlign.center, style: QuoteText.small),
      ),
    ];
  }

  Widget _body() {
    final c = _c;
    final error = _error;
    return ValueListenableBuilder<bool>(
      valueListenable: _zoomed,
      builder: (context, zoomed, _) => ListView(
        physics: zoomed ? const NeverScrollableScrollPhysics() : null,
        padding: DS.insets(l: 14, t: 8, r: 14, b: 16),
        children: [
          if (c != null) ..._picker(c),
          if (error != null)
            QuoteMessageCard(radius: OwnerUi.radius, title: error, message: _code == null ? null : StayQuoteStrings.errorCode(_code!), actionLabel: StayQuoteStrings.tryAgain, onAction: _retry)
          else if (_pages.isEmpty)
            Padding(padding: DS.insets(t: 10), child: const SkeletonFormCard())
          else ...[
            if (_tooLong) Padding(padding: DS.insets(t: 4), child: Text(StayQuoteStrings.tooLong, textAlign: TextAlign.center, style: QuoteText.error)),
            for (var i = 0; i < _pages.length; i++)
              Container(
                margin: DS.insets(t: 8),
                decoration: BoxDecoration(boxShadow: DS.shadows(Ink3D.softShadow)),
                child: AspectRatio(
                  aspectRatio: _pages[i].width / _pages[i].height,
                  child: InteractiveViewer(
                    transformationController: i < _zoom.length ? _zoom[i] : null,
                    maxScale: 2,
                    minScale: 1,
                    panEnabled: zoomed,
                    child: RawImage(image: _pages[i], fit: BoxFit.fill),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _bar(QuoteFormController c) {
    final canDownload = QuoteTemplates.canDownload(c.business.value.minTemplateVersion);
    return Container(
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(DS.radius(22))),
        boxShadow: DS.shadows(Ink3D.topEdge),
      ),
      padding: EdgeInsets.fromLTRB(DS.s(14), DS.s(10), DS.s(14), MediaQuery.viewPaddingOf(context).bottom + DS.s(12)),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(StayQuoteStrings.previewOnly, textAlign: TextAlign.center, style: QuoteText.small),
        Gap.v(8),
        Row(children: [
          Expanded(child: StayPill(label: StayQuoteStrings.edit, kind: StayPillKind.outline, expand: true, onTap: () => Get.until((r) => r.settings.name == AppRoutes.stayQuotationEdit || r.isFirst))),
          Gap.h(10),
          Expanded(
            flex: 2,
            child: Obx(() => PrimaryButton(
                  label: StayQuoteStrings.downloadPdf,
                  compact: true,
                  loading: _dl?.busy.value ?? false,
                  onPressed: canDownload && !(_dl?.busy.value ?? false) && _pages.isNotEmpty ? _download : null,
                )),
          ),
        ]),
        Gap.v(4),
        Text(canDownload ? _footLine(c) : StayQuoteStrings.updateToDownload, textAlign: TextAlign.center, style: QuoteText.small),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final guest = c?.draft.value.guestName ?? '';
    return Scaffold(
      body: OwnerPlainFrame(
        title: StayQuoteStrings.preview,
        subtitle: c == null ? null : (guest.isEmpty ? c.numberHint : '${c.numberHint} · $guest'),
        showIcons: false,
        onBack: () => Navigator.maybePop(context),
        child: Column(children: [
          Expanded(child: _body()),
          if (c != null) _bar(c),
        ]),
      ),
    );
  }
}

class QuoteSavedSheet extends StatelessWidget {
  const QuoteSavedSheet({super.key, required this.result, required this.template, required this.total, required this.engine});

  final QuoteDownloadSaved result;
  final String template;
  final int total;
  final QuoteEngineApi engine;

  static Future<void> show(BuildContext context, {required QuoteDownloadSaved result, required String template, required int total, required QuoteEngineApi engine}) =>
      SheetFrame.show<void>(context, builder: (_) => QuoteSavedSheet(result: result, template: template, total: total, engine: engine));

  Widget _kv(String k, String v) => StayKv(label: k, value: v);

  @override
  Widget build(BuildContext context) {
    final f = result.file;
    final r = result.reservation;
    final u = result.usage;
    return SheetFrame(
      tone: ListingTone.indigo,
      title: StayQuoteStrings.savedTitle,
      subtitle: StayQuoteStrings.savedSub(f.displayName, f.pages),
      footer: Column(mainAxisSize: MainAxisSize.min, children: [
        PrimaryButton(
          label: StayQuoteStrings.openFile,
          onPressed: () async {
            QuoteOpenResult o;
            try {
              o = await engine.open(f.uri);
            } catch (e) {
              QuoteLog.warn('open failed: ${QuoteEngineException.from(e, 'open').code}');
              o = QuoteOpenResult.noApp;
            }
            if (o == QuoteOpenResult.noApp) AppToast.info(StayQuoteStrings.noPdfApp);
            if (o == QuoteOpenResult.missing) AppToast.info(StayQuoteStrings.fileGone);
          },
        ),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(StayQuoteStrings.done, style: QuoteText.head.copyWith(color: Ink3D.grey))),
      ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Gap.v(8),
        _kv(StayQuoteStrings.total, QuoteMoney.inr(total)),
        _kv(StayQuoteStrings.template, template),
        _kv(StayQuoteStrings.downloadsThisMonth, QuoteUsageSource.view(hub: u).line1),
        if (r.freeAt(DateTime.now()))
          Padding(
            padding: DS.insets(t: 10),
            child: Text(StayQuoteStrings.freeReDownload(r.freeUntil.toLocal()), textAlign: TextAlign.center, style: QuoteText.label.copyWith(color: DesignColors.primary)),
          ),
        Gap.v(8),
      ]),
    );
  }
}
