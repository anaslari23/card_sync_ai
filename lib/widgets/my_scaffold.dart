import 'package:card_sync_ai/widgets/background_section.dart';
import 'package:flutter/material.dart';

/// A custom scaffold widget that includes a consistent background design.
///
/// This widget wraps Flutter's standard Scaffold and adds the app's
/// standard background design automatically.
class MyScaffold extends StatelessWidget {
  /// The primary content of the scaffold
  final Widget body;

  /// Optional app bar to display at the top
  final PreferredSizeWidget? appBar;

  /// Whether the body should resize when the keyboard appears
  final bool resizeToAvoidBottomInset;

  /// Optional floating action button
  final Widget? floatingActionButton;

  /// Positioning of the floating action button
  final FloatingActionButtonLocation? floatingActionButtonLocation;

  /// Optional bottom navigation bar
  final Widget? bottomNavigationBar;

  /// Background color behind everything else
  final Color? backgroundColor;

  /// Whether to extend the body behind bottom navigation bar
  final bool extendBody;

  /// Whether to extend the body behind the app bar
  final bool extendBodyBehindAppBar;

  /// Whether to wrap the scaffold in a SafeArea
  final bool useSafeArea;

  //
  Widget? drawer;

  //
  bool useSingleBgColor;

  MyScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.resizeToAvoidBottomInset = true,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.bottomNavigationBar,
    this.backgroundColor,
    this.extendBody = false,
    this.extendBodyBehindAppBar = false,
    this.useSafeArea = false,
    this.drawer,
    this.useSingleBgColor = false,
  });

  @override
  Widget build(BuildContext context) {
    // Create the basic scaffold with background and content
    final scaffold = Scaffold(
      drawer: drawer,
      appBar: appBar,
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      bottomNavigationBar: bottomNavigationBar,
      extendBody: extendBody,
      extendBodyBehindAppBar: extendBodyBehindAppBar,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background layer
          BackgroundSection(
            useSingleColor: useSingleBgColor,
          ),

          // Content layer
          Builder(builder: (context) {
            // If using full SafeArea, just return the body as-is
            // since we'll wrap the entire scaffold later
            if (useSafeArea) {
              return body;
            }

            // For selective edge protection
            return SafeArea(
              // Only apply top padding if no app bar and not extending behind app bar
              top: appBar == null && !extendBodyBehindAppBar,
              // Only apply bottom padding if no bottom nav bar and not extending body
              bottom: bottomNavigationBar == null && !extendBody,
              // Always protect left and right edges
              left: true,
              right: true,
              // Apply manual top inset if extending behind app bar but need status bar padding
              maintainBottomViewPadding: true,
              child: extendBodyBehindAppBar && appBar == null
                  ? Padding(
                      padding: EdgeInsets.only(
                        top: MediaQuery.of(context).padding.top,
                      ),
                      child: body,
                    )
                  : body,
            );
          }),
        ],
      ),
    );

    // Apply full SafeArea if requested, otherwise return scaffold as-is
    return useSafeArea ? SafeArea(child: scaffold) : scaffold;
  }
}
