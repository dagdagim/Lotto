import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../domain/models/winner_announcement.dart';

final winnersProvider = FutureProvider<List<WinnerAnnouncement>>((ref) async {
  return ref.read(winnersRepositoryProvider).fetchWinners();
});
