import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/stay_owner/quotation/data/quote_models.dart';
import 'package:bakhli/features/stay_owner/quotation/model/quote_doc.dart';
import 'package:bakhli/features/stay_owner/quotation/model/quote_draft.dart';
import 'package:bakhli/features/stay_owner/quotation/pdf/quote_engine.dart';
import 'package:bakhli/features/stay_owner/quotation/pdf/quote_templates.dart';
import 'package:flutter_test/flutter_test.dart';

import '../doc/quote_fakes.dart';

// FIX-2: the real templates, fonts and doc JSON that the native engine loads (the WebView itself runs only on a phone).
const _kotlin = 'android/app/src/main/kotlin/com/rentnearby/rentnearby/QuotePdfChannel.kt';
const _folder = 'assets/quote_templates';

Set<String> _attr(String html, String name) => {for (final m in RegExp('$name="([^"]*)"').allMatches(html)) m.group(1)!};

bool _has(Map<String, dynamic> json, String path) {
  Object? o = json;
  for (final part in path.split('.')) {
    if (o is! Map || !o.containsKey(part)) return false;
    o = o[part];
  }
  return true;
}

Set<String> _kotlinSet(String kt, String name) {
  final m = RegExp('val $name = setOf\\(([^)]*)\\)', dotAll: true).firstMatch(kt)!;
  return {for (final s in RegExp('"([^"]+)"').allMatches(m.group(1)!)) s.group(1)!};
}

List<QuoteDoc> _docs() => [
      QuoteDocBuilder.build(sampleDraft(), sampleBusiness(), number: 'Q-0001', owner: 'user-1'),
      QuoteDocBuilder.build(sampleDraft(kind: QuoteKind.proforma), sampleBusiness(), number: 'P-0001', owner: 'user-1'),
      QuoteDocBuilder.build(sampleDraft().copyWith(guestName: 'हर्षित शर्मा'), sampleBusiness(gstin: ''), number: 'Q-0002', owner: 'user-1'),
    ];

void main() {
  final kt = File(_kotlin).readAsStringSync();

  group('root cause: the template page must reach the WebView', () {
    test('the page is loaded by URL and served by intercept, never as a data: document', () {
      expect(kt.contains('loadDataWithBaseURL'), isFalse,
          reason: 'WebView 1xx sends the data: document through shouldInterceptRequest, intercept answered 404 and the page stayed empty (js-timeout)');
      expect(kt, contains(r'view.loadUrl("$ORIGIN$name.html")'));
      expect(kt, contains('path.endsWith(".html") && path.removePrefix("/").removeSuffix(".html") in TEMPLATES'));
    });

    test('a page without the template script fails at once with a named reason, and template errors are logged', () {
      expect(kt, contains('if (started != "true") throw Fail("RenderFailed", "template not loaded")'));
      expect(kt, contains('ConsoleMessage.MessageLevel.ERROR'));
      expect(kt, contains(r'Log.w(TAG, "quote job failed: ${fail.code} ${fail.message}")'));
    });

    test('every app template id is served by the channel and exists as a bundled file', () {
      final served = _kotlinSet(kt, 'TEMPLATES');
      for (final t in QuoteTemplates.all) {
        expect(served, contains(t.id));
        expect(File('$_folder/${t.id}.html').existsSync(), isTrue, reason: t.id);
        expect(File(t.thumb).existsSync(), isTrue, reason: t.thumb);
      }
    });
  });

  group('real templates', () {
    for (final t in QuoteTemplates.all) {
      final html = File('$_folder/${t.id}.html').readAsStringSync();

      test('${t.id}: same-origin css and script, CSP allows only self', () {
        expect(html, contains('<link rel="stylesheet" href="quote.css">'));
        expect(html, contains('<script src="quote.js"></script>'));
        expect(html, contains("script-src 'self'"));
        expect(html, contains("font-src 'self'"));
        expect(html, contains("img-src 'self'"));
        expect(html, contains('<template id="p1">'));
        expect(html, contains('<template id="p2">'));
      });

      test('${t.id}: every field the template reads exists in the real doc JSON (quotation, proforma, Hindi guest, no GSTIN)', () {
        for (final doc in _docs()) {
          final json = doc.toJson();
          final labels = (json['labels'] as Map).cast<String, String>();
          for (final k in {..._attr(html, 'data-k'), ..._attr(html, 'data-list')}) {
            expect(_has(json, k), isTrue, reason: '${t.id} data-k $k');
          }
          for (final any in _attr(html, 'data-any')) {
            for (final k in any.split(',')) {
              expect(_has(json, k.trim()), isTrue, reason: '${t.id} data-any $k');
            }
          }
          for (final l in _attr(html, 'data-l')) {
            expect(labels[l], isNotNull, reason: '${t.id} data-l $l');
            expect(labels[l], isNotEmpty, reason: '${t.id} data-l $l');
          }
          final cells = _attr(html, 'data-c');
          final line = (json['lines'] as List).first as Map;
          final rowKeys = {...line.keys, 'label', 'date', 'amount'};
          for (final c in cells) {
            expect(rowKeys, contains(c), reason: '${t.id} data-c $c');
          }
        }
      });
    }

    test('quote.js exposes the render entry the channel calls and caps every wait', () {
      final js = File('$_folder/quote.js').readAsStringSync();
      expect(js, contains('window.__quote = {'));
      expect(js, contains('render: function (b64, minLevel, id)'));
      expect(js, contains('return true;'));
      expect(js, contains('window.__quoteState = JSON.stringify(result)'));
      expect(js, contains('capped(document.fonts.ready, 2500)'));
      expect(kt, contains(r"window.__quote&&__quote.render('$b64',$minFit,$id)"));
      expect(kt, contains("window.__quoteState||''"));
    });

    test('every font in quote.css is whitelisted by the channel, bundled and declared in pubspec', () {
      final css = File('$_folder/quote.css').readAsStringSync();
      final fonts = {for (final m in RegExp(r'url\(fonts/([A-Za-z-]+)\.ttf\)').allMatches(css)) m.group(1)!};
      expect(fonts, isNotEmpty);
      final allowed = _kotlinSet(kt, 'FONTS');
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final f in fonts) {
        expect(allowed, contains(f), reason: f);
        final file = File('assets/fonts/$f.ttf');
        expect(file.existsSync(), isTrue, reason: f);
        expect(file.lengthSync(), greaterThan(10000), reason: f);
        expect(pubspec, contains('assets/fonts/$f.ttf'), reason: f);
      }
      expect(pubspec, contains('- $_folder/'));
    });
  });

  group('doc JSON handed to the engine', () {
    test('Hindi, the rupee sign and the multiplication sign survive the base64 / UTF-8 path unchanged', () {
      final doc = _docs()[2];
      final json = QuoteEngine.encode(doc);
      final b64 = base64.encode(utf8.encode(json));
      final back = jsonDecode(utf8.decode(base64.decode(b64))) as Map<String, dynamic>;
      expect((back['guest'] as Map)['name'], 'हर्षित शर्मा');
      expect((back['totals'] as Map)['total'], contains('₹'));
      expect(((back['lines'] as List).first as Map)['detail'], contains('×'));
      expect(back['gstin'], '');
    });

    test('a doc over the size limit is refused as tooLong before it reaches the channel', () {
      final long = sampleDraft().copyWith(note: 'x' * 10, lines: [
        for (var i = 0; i < 4000; i++) QuoteLine(id: 'l$i', description: 'Room with a long description number $i', rate: 1000, qty: 1, nights: 1),
      ]);
      final doc = QuoteDocBuilder.build(long, sampleBusiness());
      expect(() => QuoteEngine.encode(doc), throwsA(isA<QuoteEngineException>().having((e) => e.failure, 'failure', QuoteEngineFailure.tooLong)));
    });
  });
}
