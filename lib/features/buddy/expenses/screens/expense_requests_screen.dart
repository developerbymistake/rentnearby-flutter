import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../../utils/input_formatters.dart';
import '../../buddy_limits.dart';
import '../../shared/strings_shared.dart';
import '../../shared/widgets/buddy_confirm_box.dart';
import '../../shared/widgets/buddy_page.dart';
import '../../shared/widgets/buddy_snack.dart';
import '../../shared/widgets/money_chrome.dart';
import '../../shared/widgets/small_pill.dart';
import '../controllers/expense_requests_controller.dart';
import '../controllers/trip_expenses_controller.dart' show ExpenseLoad;
import '../expense_look.dart';
import '../expense_strings.dart';
import '../models/expense_request_models.dart';
import '../widgets/expense_form_parts.dart';
import '../widgets/request_block.dart';

class ExpenseRequestsScreen extends StatefulWidget {
  const ExpenseRequestsScreen({super.key, required this.tripId});

  static const Key retryKey = ValueKey('requests_retry');
  static const Key reasonKey = ValueKey('request_reject_reason');

  final String tripId;

  @override
  State<ExpenseRequestsScreen> createState() => _ExpenseRequestsScreenState();
}

class _ExpenseRequestsScreenState extends State<ExpenseRequestsScreen> {
  late final String _tag = 'expense_requests_${identityHashCode(this)}';
  late final ExpenseRequestsController c;

  @override
  void initState() {
    super.initState();
    c = Get.put(ExpenseRequestsController(widget.tripId), tag: _tag);
  }

  @override
  void dispose() {
    Get.delete<ExpenseRequestsController>(tag: _tag);
    super.dispose();
  }

  Future<bool> _ask(String title, String confirm, {String cancel = BuddySharedStrings.cancel, Widget? content}) => BuddyConfirmBox.ask(
        context,
        art: ExpenseLook.warning,
        artInside: true,
        title: title,
        cancelLabel: cancel,
        confirmLabel: confirm,
        confirmKind: ConfirmKind.danger,
        content: content,
      );

  Future<void> _accept(ExpenseRequest r) async {
    if (await c.accept(r) && mounted) BuddySnack.show(context, ExpenseStrings.added);
  }

  Future<void> _reject(ExpenseRequest r) async {
    var reason = '';
    final ok = await _ask(ExpenseStrings.rejectTitle, ExpenseStrings.reject, content: _ReasonField(onChanged: (v) => reason = v));
    if (!ok || !mounted) return;
    final text = reason.trim();
    await c.reject(r, text.isEmpty ? null : text);
  }

  Future<void> _withdraw(ExpenseRequest r) async {
    if (await _ask(ExpenseStrings.withdrawTitle, ExpenseStrings.withdraw, cancel: ExpenseStrings.keep) && mounted) await c.remove(r);
  }

  Future<void> _remove(ExpenseRequest r) async {
    if (await _ask(ExpenseStrings.removeTitle, ExpenseStrings.remove) && mounted) await c.remove(r);
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final l = c.list.value;
        final status = c.status.value;
        final busy = c.busy.toSet();
        final gone = status == ExpenseLoad.gone;
        return BuddyPage(
          title: ExpenseStrings.requestsTitle,
          header: MoneyHeader(title: ExpenseStrings.requestsTitle, subtitle: gone ? null : l?.tripTitle),
          scroll: false,
          body: gone
              ? _state(ExpenseStrings.tripGone, ExpenseStrings.tripGoneLine)
              : l == null
                  ? (status == ExpenseLoad.failed
                      ? _state(BuddySharedStrings.couldNotLoad, c.failedLine ?? BuddySharedStrings.couldNotLoadLine, retry: true)
                      : const Center(child: CircularProgressIndicator()))
                  : RefreshIndicator(
                      onRefresh: c.reload,
                      child: ListView(
                        padding: DS.insets(b: 20),
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          if (l.items.isEmpty)
                            const MoneyEmpty(art: ListingArt.clipboard, title: ExpenseStrings.noRequests)
                          else
                            ExpenseRequestBlock(
                              requests: l.items,
                              isOwner: l.isOwner,
                              ownerName: ExpenseStrings.firstName(l.ownerName),
                              busy: busy,
                              onAccept: _accept,
                              onReject: _reject,
                              onWithdraw: _withdraw,
                              onRemove: _remove,
                            ),
                        ],
                      ),
                    ),
        );
      });

  Widget _state(String title, String line, {bool retry = false}) => Center(
        child: SingleChildScrollView(
          child: MoneyEmpty(
            art: ExpenseLook.moneyBag,
            title: title,
            line: line,
            action: retry ? SmallPill(key: ExpenseRequestsScreen.retryKey, label: BuddySharedStrings.retry, onTap: c.reload) : null,
          ),
        ),
      );
}

class _ReasonField extends StatefulWidget {
  const _ReasonField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  State<_ReasonField> createState() => _ReasonFieldState();
}

class _ReasonFieldState extends State<_ReasonField> {
  final TextEditingController _ctl = TextEditingController();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExpenseFieldBox(
        child: TextField(
          key: ExpenseRequestsScreen.reasonKey,
          controller: _ctl,
          onChanged: widget.onChanged,
          maxLength: BuddyLimits.rejectReasonMax,
          inputFormatters: noEmojiInputFormatters,
          textCapitalization: TextCapitalization.sentences,
          style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0),
          decoration: InputDecoration(
            isDense: true,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            counterText: '',
            contentPadding: DS.sym(v: 10),
            hintText: ExpenseStrings.reasonHint,
            hintStyle: Ink3D.text(15, FontWeight.w400, ExpenseLook.placeholder, letterSpacing: 0),
          ),
        ),
      );
}
