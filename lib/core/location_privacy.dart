import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One display preference across every route, including sheets and dialogs.
class LocationPrivacy extends InheritedNotifier<ValueNotifier<bool>> {
  LocationPrivacy({super.key, required super.child}) : super(notifier: _hidden);

  static final _hidden = ValueNotifier<bool>(false);
  static const _key = 'hide_location_details';

  static bool get enabled => _hidden.value;

  static bool of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LocationPrivacy>();
    return scope?.notifier?.value ?? enabled;
  }

  static String gateAlias(int index) => index < 0 ? '归家门禁' : '门禁 ${index + 1}';

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _hidden.value = prefs.getBool(_key) ?? false;
  }

  static Future<void> save(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_key, enabled)) {
      throw StateError('地点隐私设置未能保存');
    }
    _hidden.value = enabled;
  }
}
