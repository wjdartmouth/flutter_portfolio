import 'package:flutter/material.dart';

/// Durations and flags that follow the system Reduce Motion setting.
abstract final class AppMotion {
  static bool reduce(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration duration(BuildContext context, Duration normal) =>
      reduce(context) ? Duration.zero : normal;
}
