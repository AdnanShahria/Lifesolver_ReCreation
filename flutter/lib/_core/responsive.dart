import 'package:flutter/widgets.dart';

/// Shared responsive breakpoints matching the web/laptop workspace design.
///
/// Android tablets (portrait ~600–800dp and landscape ~900–1280dp+) always
/// receive the desktop/laptop sidebar + multi-column layout instead of the
/// compact phone bottom dock.
bool isTabletOrDesktop(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 600;

bool isWideDesktop(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 900;
