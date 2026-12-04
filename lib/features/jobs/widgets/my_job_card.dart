import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_jobs.dart';
import '../models/job_summary_model.dart';
import '../models/my_job_model.dart';
import 'jobs_ui.dart';

class MyJobCard extends StatelessWidget {
  static const double _pillFont = 13.5;

  final MyJobModel job;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const MyJobCard({
    super.key,
    required this.job,
    required this.onTap,
    required this.onClose,
  });

  static Future<bool> confirmClose(BuildContext context) => showJobsConfirm(
        context,
        title: 'Close this job?',
        content: "It will stop showing. You can't reopen it.",
        cancelLabel: 'Cancel',
        confirmLabel: 'Close job',
        art: null,
      );

  @override
  Widget build(BuildContext context) {
    final active = job.isActive;
    final tone = JobsLook.page;
    final state = active ? DesignColors.success : Ink3D.grey;
    final salary = MediaQuery.sizeOf(context).width < 340 ? jobSalaryCompact(job.minSalary, job.maxSalary) : job.salaryLabel;
    final experience = job.experienceLabel;
    final meta = job.metaLabel;
    return PlainCard(
      onTap: onTap,
      padding: DS.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(job.roleName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w700, tone.text, letterSpacing: 0))),
              Gap.h(8),
              Container(width: DS.s(7), height: DS.s(7), decoration: BoxDecoration(color: state, shape: BoxShape.circle)),
              Gap.h(5),
              Text(active ? 'ACTIVE' : 'CLOSED', style: Ink3D.text(11.5, FontWeight.w700, state, letterSpacing: 0.4)),
            ],
          ),
          Gap.v(6),
          Text(job.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0)),
          if (meta.isNotEmpty) Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, height: 1.35, letterSpacing: 0)),
          Gap.v(10),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: salary),
                      if (job.salaryUnit.isNotEmpty) TextSpan(text: ' ${job.salaryUnit}', style: Ink3D.text(12, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
                    ]),
                    maxLines: 1,
                    softWrap: false,
                    style: Ink3D.text(19, FontWeight.w700, tone.text, letterSpacing: 0),
                  ),
                ),
              ),
              if (experience.isNotEmpty) ...[
                Gap.h(8),
                Text(experience, style: Ink3D.text(12.5, FontWeight.w700, Ink3D.sub, letterSpacing: 0)),
              ],
            ],
          ),
          Gap.v(12),
          Row(
            children: [
              Expanded(child: WhitePillButton(tone: tone, label: 'View', height: 48, fontSize: _pillFont, onTap: onTap)),
              Gap.h(10),
              Expanded(
                child: active
                    ? WhitePillButton(tone: tone, label: 'Close', height: 48, fontSize: _pillFont, danger: true, onTap: onClose)
                    : Text('Closed', textAlign: TextAlign.center, style: Ink3D.text(13.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
