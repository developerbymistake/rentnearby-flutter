import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../jobs/models/job_summary_model.dart';
import '../../jobs/models/my_job_model.dart';
import '../../owner_core/home/numbers_row.dart';
import '../../owner_core/look/owner_look.dart';
import '../../owner_core/strings/owner_shared_strings.dart';
import '../../owner_core/ui/owner_ui.dart';
import '../strings/stay_gate_strings_work.dart';
import '../strings/stay_work_strings.dart';

const double _btnFont = 13;
const double _btnHeight = 42;

class StayJobCard extends StatelessWidget {
  const StayJobCard({super.key, required this.job, required this.onView, this.onEdit, this.onClose, this.inactiveReason});

  final MyJobModel job;
  final VoidCallback? onView;
  final VoidCallback? onEdit;
  final VoidCallback? onClose;
  final String? inactiveReason;

  static String _salary(MyJobModel j) {
    final amount = j.minSalary == j.maxSalary ? jobSalaryLabel(j.minSalary, j.maxSalary) : jobSalaryCompact(j.minSalary, j.maxSalary);
    return j.salaryTypeName == 'Monthly' ? '$amount ${StayWorkStrings.perMonth}' : amount;
  }

  @override
  Widget build(BuildContext context) {
    final active = job.isActive;
    final inactive = inactiveReason != null;
    final status = active ? StayWorkStrings.jobActive : (inactive ? OwnerSharedStrings.inactive : StayWorkStrings.jobClosed);
    final stay = job.stayName;
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        StatusPill3D(label: status, color: active ? StatusTone3D.both.pillText : StatusTone3D.closed.pillText, onGradient: false),
        const Spacer(),
        Text(StayWorkStrings.ago(job.createdAt, DateTime.now()), style: Ink3D.text(11.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
      ]),
      Gap.v(6),
      Text(job.title, maxLines: 2, style: Ink3D.text(13.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
      if (stay != null && stay.isNotEmpty) Text(stay, maxLines: 2, style: Ink3D.text(11.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
      Gap.v(10),
      Divider(height: 1, thickness: 1, color: OwnerLook.greySoft),
      OwnerFacts(labelFirst: true, facts: [
        NumberTile(value: _salary(job), label: StayWorkStrings.salary),
        NumberTile(value: StayWorkStrings.experience(job.minimumExperienceYears), label: StayGateStringsWork.experienceLabel),
        NumberTile(value: job.foodAndStay ? StayWorkStrings.foodAndStay : NumberTile.missing, label: StayGateStringsWork.benefitsLabel),
      ]),
      Divider(height: 1, thickness: 1, color: OwnerLook.greySoft),
    ]);
    final view = onView;
    final edit = onEdit;
    return Semantics(
      container: true,
      label: '${job.title}, $status',
      child: OwnerCard(
        padding: DS.all(15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          active ? body : Opacity(opacity: inactive ? Alpha.v72 : Alpha.strong, child: body),
          if (active || inactive) ...[
            Gap.v(8),
            Text(inactiveReason ?? StayWorkStrings.applicantsLine, style: Ink3D.text(12, FontWeight.w500, Ink3D.body, letterSpacing: 0)),
          ],
          Gap.v(10),
          Row(children: [
            Expanded(
              child: GradientPillButton(
                tone: OwnerUi.tone,
                label: StayWorkStrings.view,
                height: _btnHeight,
                fontSize: _btnFont,
                offColor: Ink3D.line,
                offLabelColor: Ink3D.grey,
                enabled: view != null,
                onTap: view,
              ),
            ),
            if (edit != null || inactive) ...[
              Gap.h(8),
              Expanded(child: OwnerButton(label: StayWorkStrings.edit, kind: edit == null ? OwnerButtonKind.off : OwnerButtonKind.line, full: true, fontSize: _btnFont, minHeight: _btnHeight, onTap: edit)),
            ],
            if (onClose != null) ...[
              Gap.h(8),
              Expanded(child: OwnerButton(label: StayWorkStrings.close, kind: OwnerButtonKind.danger, full: true, fontSize: _btnFont, minHeight: _btnHeight, onTap: onClose)),
            ],
          ]),
        ]),
      ),
    );
  }
}
