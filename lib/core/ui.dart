/// One import for every UI file.
///
/// Flutter is moving Material out of the SDK into `material_ui`, but several
/// plugins still expose the SDK's types. Routing the import through here keeps
/// that migration to a single line when they have caught up.
library;

// ignore: deprecated_member_use
export 'package:flutter/material.dart';
export 'theme.dart';
