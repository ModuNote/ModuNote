import 'package:flutter/widgets.dart';
import 'package:modu_note/extensions/bridge/extension_bridge.dart';
import 'package:modu_note/extensions/manifest/extension_manifest.dart';
import 'package:modu_note/extensions/widgets/extension_widget_session.dart';

/// Request used to build an extension widget panel.
class ExtensionWidgetBuildRequest {
  /// Creates a widget build request.
  const ExtensionWidgetBuildRequest({
    required this.package,
    required this.panel,
    required this.session,
    required this.bridge,
  });

  /// Owning extension package.
  final ExtensionPackageManifest package;

  /// Panel contribution to render.
  final ExtensionPanelContribution panel;

  /// Active widget session.
  final ExtensionWidgetSession session;

  /// Bridge for the widget context.
  final ExtensionBridge bridge;
}

/// Builds a Flutter widget for an extension panel contribution.
abstract interface class ExtensionWidgetHost {
  /// Builds a Flutter widget for an extension panel.
  Widget buildPanel(ExtensionWidgetBuildRequest request);
}

/// Resolves extension panel contributions into Flutter widgets.
class ExtensionWidgetResolver {
  /// Creates an extension widget resolver.
  const ExtensionWidgetResolver({required ExtensionWidgetHost host})
    : _host = host;

  final ExtensionWidgetHost _host;

  /// Builds a Flutter widget for the selected extension panel contribution.
  Widget resolve(ExtensionWidgetBuildRequest request) {
    return _host.buildPanel(request);
  }
}
