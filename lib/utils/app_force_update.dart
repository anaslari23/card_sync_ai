import 'dart:developer' as developer;

import 'package:flutter/services.dart';
import 'package:new_version_plus/new_version_plus.dart';

import '../constants/app_constant.dart';
import '../exports.dart';
import '../managers/luanch_url_manager.dart';

class AppForceUpdate {
  static Future<void> checkForceUpdate() async {
    try {
      await Future.delayed(const Duration(milliseconds: 500));
      final newVersion = NewVersionPlus();

      final status = await newVersion.getVersionStatus();

      if (status == null) return;

      if (status.canUpdate) {
        Get.to(
          _CustomUpdateScreen(status: status),
          fullscreenDialog: true,
          preventDuplicates: true,
          transition: Transition.fadeIn,
          popGesture: false,
        );
      }
    } catch (e) {
      developer.log('Force update check failed: $e');
    }
  }
}

class _CustomUpdateScreen extends StatefulWidget {
  final VersionStatus status;

  const _CustomUpdateScreen({
    super.key,
    required this.status,
  });

  @override
  State<_CustomUpdateScreen> createState() => _CustomUpdateScreenState();
}

class _CustomUpdateScreenState extends State<_CustomUpdateScreen> {
  VersionStatus get _status => widget.status;
  bool _showExitDialog = false;

  @override
  void initState() {
    super.initState();
    _preventBackNavigation();
  }

  void _preventBackNavigation() {
    // Prevent back navigation on Android
    SystemChannels.platform
        .invokeMethod<void>('SystemNavigator.preventPopOnAndroid')
        .catchError((e) => developer.log('Could not prevent pop: $e'));
  }

  // Handle back button
  Future<void> _onWillPop() async {
    if (_showExitDialog) return;

    setState(() => _showExitDialog = true);

    final theme = Theme.of(context);

    try {
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => _buildExitDialog(theme),
      );
    } finally {
      if (mounted) setState(() => _showExitDialog = false);
    }
  }

  Widget _buildExitDialog(ThemeData theme) {
    return AlertDialog(
      backgroundColor: theme.cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: theme.colorScheme.error,
            size: 24,
            semanticLabel: 'Warning',
          ),
          const SizedBox(width: 10),
          Text(
            'Update Required',
            style: TextStyle(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
      content: Text(
        'This update is mandatory for continued use of the app. Please update to the latest version.',
        style: theme.textTheme.bodyMedium,
      ),
      actions: [
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            side: BorderSide(color: theme.colorScheme.primary),
          ),
          onPressed: () {
            Navigator.pop(context);
          },
          child:
              Text('Stay', style: TextStyle(color: theme.colorScheme.primary)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            backgroundColor: theme.colorScheme.primary,
          ),
          onPressed: () {
            Navigator.pop(context);
            LaunchUrlManager.launchWebUrl(_status.appStoreLink);
          },
          child: Text(
            'Update Now',
            style: TextStyle(color: theme.colorScheme.onPrimary),
          ),
        ),
      ],
      actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      onPopInvoked: (_) => _onWillPop(),
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App logo
                  SizedBox(
                    height: 140,
                    child: _buildUpdateHeader(theme),
                  ),

                  // Content section
                  Expanded(
                    child: _buildContentSection(theme),
                  ),

                  // Update button at the bottom
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 8),
                    child: _buildUpdateButton(theme),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContentSection(ThemeData theme) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.rocket_launch_rounded,
                color: theme.colorScheme.primary,
                size: 28,
                semanticLabel: 'Update notification',
              ),
              const SizedBox(width: 10),
              Text(
                "Update Available!",
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 38, top: 5),
            child: Text(
              "Time to upgrade your experience",
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _buildVersionCard(theme),
          const SizedBox(height: 24),
          _buildReleaseNotesCard(theme),
          const SizedBox(height: 20),
          _buildInfoCard(theme),
        ],
      ),
    );
  }

  Widget _buildInfoCard(ThemeData theme) {
    return Card(
      elevation: 0,
      color: theme.colorScheme.inversePrimary.withOpacity(0.2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              Icons.info_outline,
              color: theme.colorScheme.primary,
              size: 24,
              semanticLabel: 'Information',
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "A new version (${_status.storeVersion}) is available. Your current version (${_status.localVersion}) needs to be updated.",
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpdateHeader(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withOpacity(0.2),
                  blurRadius: 8,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: Image.asset(
                AppConstant.logoPng,
                width: 65,
                height: 65,
                fit: BoxFit.contain,
                semanticLabel: 'App logo',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVersionCard(ThemeData theme) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            // App logo
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                AppConstant.logoPng,
                width: 65,
                height: 65,
                semanticLabel: 'App icon',
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppConstant.appTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildVersionInfo("Current", _status.localVersion,
                      theme.colorScheme.error, theme),
                  const SizedBox(height: 6),
                  _buildVersionInfo("New", _status.storeVersion,
                      theme.colorScheme.primary, theme),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVersionInfo(
      String label, String version, Color color, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            "$label: ",
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            version,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReleaseNotesCard(ThemeData theme) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.new_releases_outlined,
                    color: theme.colorScheme.secondary,
                    size: 22,
                    semanticLabel: 'Release notes',
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  "What's New",
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.secondary,
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, thickness: 0.8),
            ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: theme.dividerColor,
                ),
              ),
              child: Text(
                _status.releaseNotes ??
                    'This update includes performance improvements and bug fixes.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpdateButton(ThemeData theme) {
    return Container(
      height: 55,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        color: theme.colorScheme.primary,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => LaunchUrlManager.launchWebUrl(_status.appStoreLink),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.system_update_alt,
                  color: Colors.white,
                  size: 24,
                  semanticLabel: 'Update icon',
                ),
                const SizedBox(width: 12),
                Text(
                  "UPDATE NOW",
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
