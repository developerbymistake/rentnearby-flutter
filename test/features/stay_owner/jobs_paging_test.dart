import 'package:bakhli/features/jobs/controllers/my_jobs_controller.dart';
import 'package:bakhli/features/jobs/data/jobs_repository.dart';
import 'package:bakhli/features/jobs/models/my_job_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

MyJobModel _job(int i) => MyJobModel.fromJson({'id': 'j$i', 'title': 'Cook $i', 'status': i < 3 ? 'Active' : 'Closed'});

class _Jobs extends JobsRepository {
  final List<String?> asked = [];

  MyJobsPage _page(int from) {
    final to = from + 20 > 45 ? 45 : from + 20;
    return MyJobsPage(
      items: [for (var i = from; i < to; i++) _job(i)],
      activeCount: 3,
      maxActive: 4,
      stayStatus: 'Approved',
      canPost: true,
      nextCursor: to < 45 ? '$to' : null,
    );
  }

  @override
  Future<MyJobsPage> getMine() async {
    asked.add(null);
    return _page(0);
  }

  @override
  Future<MyJobsPage> getMinePage(String cursor) async {
    asked.add(cursor);
    return _page(int.parse(cursor));
  }
}

void main() {
  tearDown(Get.reset);

  test('45 jobs walk to the end, 20 per request; the counts come from the first page; a reload starts again', () async {
    final repo = _Jobs();
    final c = Get.put(MyJobsController(repo: repo));
    await c.load();
    expect(c.jobs.items, hasLength(20));
    while (c.jobs.hasMore) {
      await c.jobs.loadMore();
    }
    expect(repo.asked, [null, '20', '40']);
    expect(c.jobs.items.map((j) => j.id), [for (var i = 0; i < 45; i++) 'j$i']);
    expect(c.page.value!.activeCount, 3);
    await c.load();
    expect(c.jobs.items, hasLength(20));
    expect(c.jobs.hasMore, isTrue);
  });
}
