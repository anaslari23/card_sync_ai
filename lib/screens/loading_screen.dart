import 'package:card_sync_ai/constants/asset_constant.dart';
import 'package:card_sync_ai/exports.dart';
import 'package:card_sync_ai/widgets/animated_logo_widget.dart'; // Add this import
import 'package:card_sync_ai/widgets/my_scaffold.dart';
import 'package:card_sync_ai/widgets/powered_by_section.dart';
import 'package:flutter/material.dart';

class LoadingScreen extends StatefulWidget {
  static const String routeName = '/loading';

  final String loadingText;
  final Color? primaryColor;
  final bool showProgressIndicator;
  final VoidCallback? onLoadingComplete;
  final Widget? logo;
  final double logoSize;
  final String? tagline;
  final bool isAppSplash;

  const LoadingScreen({
    super.key,
    this.loadingText = 'Loading...',
    this.primaryColor,
    this.showProgressIndicator = true,
    this.onLoadingComplete,
    this.logo,
    this.logoSize = 120.0,
    this.tagline,
    this.isAppSplash = false,
  });

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeIn,
      ),
    );

    _animationController.forward();

    // Handle completion callback if provided
    if (widget.onLoadingComplete != null) {
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) widget.onLoadingComplete!();
      });
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = widget.primaryColor ?? Theme.of(context).primaryColor;

    return MyScaffold(
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              _buildLogo(),
              const SizedBox(height: 24),
              _buildLoadingText(primaryColor),
              const SizedBox(height: 24),
              if (widget.showProgressIndicator && !widget.isAppSplash)
                _buildProgressIndicator(primaryColor),
              const Spacer(),
              PoweredBySection(context: context),
              SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogo() {
    // Calculate appropriate size reduction based on stroke width
    final double strokeWidth = 5.0;
    final double sizeReduction = strokeWidth * 2;
    final Color primaryColor =
        widget.primaryColor ?? Theme.of(context).primaryColor;

    Widget logoContent = widget.logo ??
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: primaryColor.withOpacity(0.2),
                blurRadius: 8,
                spreadRadius: 1,
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              AssetConstant.icon,
              fit: BoxFit.cover,
              width: widget.logoSize - sizeReduction,
              height: widget.logoSize - sizeReduction,
            ),
          ),
        );

    return AnimatedLogoWidget(
      size: widget.logoSize,
      primaryColor: primaryColor,
      secondaryColor:
          Colors.white, // Using white as secondary color for contrast
      strokeWidth: strokeWidth,
      child: logoContent,
    );
  }

  Widget _buildLoadingText(Color primaryColor) {
    final String textToShow = widget.isAppSplash
        ? "Card Sync AI"
        : widget.tagline ?? widget.loadingText;

    return Text(
      textToShow,
      style: TextStyle(
        fontSize: widget.isAppSplash ? 24 : 18,
        fontWeight: FontWeight.bold,
        color: primaryColor,
      ),
      textAlign: TextAlign.center,
    );
  }

  Widget _buildProgressIndicator(Color primaryColor) {
    return Container(
      width: 150,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: LinearProgressIndicator(
        backgroundColor: Colors.grey[300],
        valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
        minHeight: 4,
      ),
    );
  }
}
