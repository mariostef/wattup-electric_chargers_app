import 'package:flutter/foundation.dart';

class TransactionsRefreshStore {
  static final ValueNotifier<int> tick = ValueNotifier<int>(0);

  static void refresh() {
    tick.value = tick.value + 1;
  }
}
