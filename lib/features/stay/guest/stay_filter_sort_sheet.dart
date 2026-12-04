import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../setup/stay_option_sets.dart';
import '../stay_types_controller.dart';
import 'v2/stay_landing_controller_v2.dart';

final _tone = ListingTone.indigo;

class StayFilterSortSheet extends StatefulWidget {
  final StayLandingControllerV2 controller;

  const StayFilterSortSheet({super.key, required this.controller});

  static Future<void> show(BuildContext context, {required StayLandingControllerV2 controller}) {
    return Sheet3D.show<void>(context, builder: (_) => StayFilterSortSheet(controller: controller));
  }

  @override
  State<StayFilterSortSheet> createState() => _StayFilterSortSheetState();
}

class _StayFilterSortSheetState extends State<StayFilterSortSheet> {
  late String? _meals = widget.controller.selectedMeals.value;
  late String? _stayTypeId = widget.controller.selectedStayTypeId.value;
  final _types = StayTypesController.ensure();
  late String _sort = widget.controller.sortBy.value;

  Worker? _externalResetWorker;
  bool _closing = false;

  static const _sortOptions = [
    (value: 'nearest', label: 'Nearest'),
    (value: 'price_asc', label: 'Price: low to high'),
    (value: 'price_desc', label: 'Price: high to low'),
  ];

  @override
  void initState() {
    super.initState();
    _types.ensureLoaded();
    _externalResetWorker = ever(widget.controller.resetGeneration, (_) {
      if (_closing || !mounted) return;
      _closing = true;
      Navigator.of(context).maybePop();
    });
  }

  @override
  void dispose() {
    _externalResetWorker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Sheet3D(
      tone: _tone,
      title: 'Filter & Sort · Stays',
      centerTitle: false,
      largeTitle: true,
      padding: EdgeInsets.fromLTRB(DS.s(18), 0, DS.s(18), DS.s(8)),
      footer: _footer(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _label('Stay type', first: true),
          _stayTypeGrid(),
          _label('Meals'),
          _grid([
            for (final m in StayOptionSets.meals)
              _option(m.label, _meals == m.value, () => setState(() => _meals = _meals == m.value ? null : m.value)),
          ]),
          _label('Sort by'),
          _grid([
            for (final o in _sortOptions) _option(o.label, _sort == o.value, () => setState(() => _sort = o.value)),
          ]),
        ],
      ),
    );
  }

  Widget _label(String text, {bool first = false}) => Padding(
        padding: EdgeInsets.fromLTRB(DS.s(2), DS.gv(first ? 4 : 18), DS.s(2), DS.gv(10)),
        child: Semantics(header: true, child: Text(text, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, height: 1.45))),
      );

  Widget _option(String label, bool selected, VoidCallback onTap) => Tap3D(
        onTap: onTap,
        label: label,
        selected: selected,
        exclude: true,
        child: Container(
          constraints: BoxConstraints(minHeight: DS.s(56)),
          alignment: Alignment.center,
          padding: DS.sym(h: 6, v: 8),
          decoration: BoxDecoration(
            color: selected ? null : DesignColors.scaffold,
            gradient: selected ? _tone.gradient : null,
            borderRadius: DS.circular(18),
          ),
          child: Text(label, maxLines: 3, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w600, selected ? Colors.white : Ink3D.body, letterSpacing: 0, height: 1.3)),
        ),
      );

  Widget _grid(List<Widget> cards) {
    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += 3) {
      rows.add(Padding(
        padding: i == 0 ? EdgeInsets.zero : EdgeInsets.only(top: DS.gv(10)),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = i; j < i + 3; j++) ...[
                if (j > i) Gap.h(10),
                Expanded(child: j < cards.length ? cards[j] : const SizedBox.shrink()),
              ],
            ],
          ),
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: rows);
  }

  Widget _footer() {
    return PillButtonRow(
      children: [
        WhitePillButton(
          tone: _tone,
          label: 'Clear',
          height: 52,
          onTap: () => setState(() {
            _meals = null;
            _stayTypeId = null;
            _sort = StayLandingControllerV2.defaultSort;
          }),
        ),
        GradientPillButton(
          tone: _tone,
          label: 'Apply',
          height: 52,
          onTap: () {
            _closing = true;
            Navigator.of(context).pop();
            widget.controller.applyFilters(meals: _meals, stayTypeId: _stayTypeId, sort: _sort);
          },
        ),
      ],
    );
  }

  Widget _stayTypeGrid() {
    return Obx(() {
      final options = <({String? id, String name})>[
        (id: null, name: 'All'),
        ..._types.types.map((t) => (id: t.id, name: t.name)),
      ];
      return _grid([
        for (final o in options) _option(o.name, _stayTypeId == o.id, () => setState(() => _stayTypeId = o.id)),
      ]);
    });
  }
}
