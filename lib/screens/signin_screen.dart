import 'package:card_sync_ai/constants/app_constant.dart';
import 'package:card_sync_ai/constants/asset_constant.dart';
import 'package:card_sync_ai/managers/loading_manager.dart';
import 'package:card_sync_ai/services/auth_service.dart';
import 'package:card_sync_ai/utils/select_option.dart';
import 'package:card_sync_ai/widgets/custom_button.dart';
import 'package:card_sync_ai/widgets/custom_form_field.dart';
import 'package:card_sync_ai/widgets/my_scaffold.dart'; // Add the import for MyScaffold
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../widgets/powered_by_section.dart';

class SigninScreen extends StatefulWidget {
  static const String routeName = "/sign-in";
  const SigninScreen({super.key});

  @override
  State<SigninScreen> createState() => _SigninScreenState();
}

class _SigninScreenState extends State<SigninScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _baseUrlController = TextEditingController();
  final _dbController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String _urlScheme = 'http'; // Default URL scheme
  bool _isLoading = false;
  String _appVersion = '';
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _getAppVersion();

    // Pre-fill base URL with default from AppInfo
    _baseUrlController.text = AppConstant.apiHostName;
    _urlScheme = AppConstant.apiScheme;

    // Setup animation for logo section
    _animationController = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    );
    _animation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _dbController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _getAppVersion() async {
    final packageInfo = await PackageInfo.fromPlatform();
    setState(() {
      _appVersion = packageInfo.version;
    });
  }

  Future<void> _handleSignIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final result = await Get.find<AuthService>().signIn(
        db: _dbController.text,
        email: _emailController.text,
        password: _passwordController.text,
        baseUrl: _baseUrlController.text,
        urlScheme: _urlScheme,
      );
      // Handle successful sign-in if needed
      TextInput.finishAutofillContext(shouldSave: true);
    } catch (e) {
      // Even on error, we should finish autofill context (but don't save)
      TextInput.finishAutofillContext(shouldSave: false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _selectDb() async {
    LoadingManager.startLoading();
    final dbList = await Get.find<AuthService>().getAllDb(
      baseUrl: _baseUrlController.text,
      urlScheme: _urlScheme,
    );
    LoadingManager.dismissLoading();

    final selectedOption = await selectOption(
      title: "Select Database",
      options: dbList,
    );
    if (selectedOption != null) {
      _dbController.text = selectedOption;
      if (mounted) setState(() {});
    }
  }

  Future<void> _forgotPassword() async {
    if (_emailController.text.isEmpty ||
        !GetUtils.isEmail(_emailController.text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid email address first'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Password'),
        content: Text(
            'Send password reset instructions to ${_emailController.text}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('SEND'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password reset link sent. Please check your email.'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final theme = Theme.of(context);
    // Calculate if we're on a very small device
    final isSmallDevice = size.height < 600;

    return MyScaffold(
      // useSafeArea: false,
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: size.width * 0.04,
            vertical: isSmallDevice ? 8.0 : size.height * 0.015,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Reduced space for small devices
              SizedBox(height: isSmallDevice ? 10 : size.height * 0.04),

              // Enhanced App Logo and Title Section with more compact sizing
              FadeTransition(
                opacity: _animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, -0.2),
                    end: Offset.zero,
                  ).animate(_animation),
                  child: Hero(
                    tag: 'app_logo',
                    child: Container(
                      padding: EdgeInsets.all(isSmallDevice ? 14 : 18),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            theme.primaryColor,
                            theme.primaryColor.withOpacity(0.7),
                            Colors.black87,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: theme.primaryColor.withOpacity(0.4),
                            blurRadius: 20,
                            spreadRadius: 2,
                            offset: const Offset(0, 4),
                          ),
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 15,
                            spreadRadius: -2,
                            offset: const Offset(0, 8),
                          ),
                        ],
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              // Enhanced logo container
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color: theme.primaryColor,
                                      blurRadius: 15,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(24),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(24),
                                    onTap: () {
                                      _animationController.reset();
                                      _animationController.forward();
                                    },
                                    splashColor: theme.primaryColor,
                                    highlightColor:
                                        Colors.white.withOpacity(0.2),
                                    child: Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Colors.white.withOpacity(0.3),
                                            Colors.white.withOpacity(0.1),
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2.5,
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: Image.asset(
                                          AssetConstant.icon,
                                          height: isSmallDevice ? 44 : 50,
                                          width: isSmallDevice ? 44 : 50,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(width: 15),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Welcome to",
                                      style: TextStyle(
                                        fontSize: isSmallDevice ? 13 : 15,
                                        color: Colors.white,
                                        letterSpacing: 0.5,
                                        fontWeight: FontWeight.w500,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black54,
                                            blurRadius: 3,
                                            offset: const Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    ShaderMask(
                                      shaderCallback: (bounds) =>
                                          LinearGradient(
                                        colors: [
                                          Colors.white,
                                          theme.colorScheme.secondary,
                                        ],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      ).createShader(bounds),
                                      child: Text(
                                        AppConstant.appName,
                                        style: TextStyle(
                                          fontSize: isSmallDevice ? 16 : 20,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          letterSpacing: 0.8,
                                          height: 1.0,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black,
                                              blurRadius: 4,
                                              offset: const Offset(1, 1),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: EdgeInsets.symmetric(
                              vertical: isSmallDevice ? 8 : 10,
                              horizontal: 16,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withOpacity(0.3),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              AppConstant.appShortDescription,
                              style: TextStyle(
                                fontSize: isSmallDevice ? 12 : 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.white,
                                letterSpacing: 0.3,
                                height: 1.3,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Simplified indicator dots
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              3,
                              (index) => Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                height: 4,
                                width: index == 1 ? 20 : 10,
                                decoration: BoxDecoration(
                                  color: index == 1
                                      ? Colors.white
                                      : Colors.white.withOpacity(0.4),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Reduced space between sections
              SizedBox(height: isSmallDevice ? 16 : size.height * 0.04),

              // Sign In Form Card (optimized spacing)
              Container(
                child: Padding(
                  padding: const EdgeInsets.all(0.0),
                  child: AutofillGroup(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.lock_open_rounded,
                                color: Colors.white,
                                size: isSmallDevice ? 22 : 28,
                              ),
                              SizedBox(width: 8),
                              Text(
                                "Sign In",
                                style: TextStyle(
                                  fontSize: isSmallDevice ? 20 : 24,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: isSmallDevice ? 16 : 25),
                          // Base URL Configuration Section
                          Row(
                            children: [
                              // URL Scheme Selector
                              Container(
                                width: 100,
                                child: DropdownButtonFormField<String>(
                                  value: _urlScheme,
                                  decoration: InputDecoration(
                                    labelText: 'Scheme',
                                    labelStyle: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                    filled: true,
                                    fillColor: Colors.white.withOpacity(0.1),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: Colors.white.withOpacity(0.3),
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: Colors.white.withOpacity(0.3),
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: BorderSide(
                                        color: Theme.of(context).primaryColor,
                                        width: 2,
                                      ),
                                    ),
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 16,
                                    ),
                                  ),
                                  dropdownColor: Colors.grey[900],
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                  ),
                                  items: ['http', 'https']
                                      .map((scheme) => DropdownMenuItem(
                                            value: scheme,
                                            child: Text(scheme.toUpperCase()),
                                          ))
                                      .toList(),
                                  onChanged: (value) {
                                    if (value != null) {
                                      setState(() => _urlScheme = value);
                                    }
                                  },
                                ),
                              ),
                              SizedBox(width: 10),
                              // Base URL Input
                              Expanded(
                                child: CustomFormField(
                                  labelSeparate: true,
                                  controller: _baseUrlController,
                                  label: 'Base URL (Host:Port)',
                                  keyboardType: TextInputType.url,
                                  prefixIcon: Icons.dns_rounded,
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Please enter base URL';
                                    }
                                    // Basic validation for host:port format
                                    if (!value.contains(':') &&
                                        !value.contains('.')) {
                                      return 'Invalid URL format';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: isSmallDevice ? 8 : 10),
                          // Form fields with reduced vertical spacing
                          CustomFormField(
                            autofillHints: const ["database-name"],
                            labelSeparate: true,
                            controller: _dbController,
                            label: 'Select Database',
                            showDropDown: true,
                            readOnly: true,
                            onTap: _selectDb,
                            prefixIcon: Icons.storage_rounded,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please select a database';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: isSmallDevice ? 8 : 10),
                          CustomFormField(
                            autofillHints: const [
                              AutofillHints.email,
                              AutofillHints.username,
                            ],
                            labelSeparate: true,
                            controller: _emailController,
                            label: 'Username / Email Address',
                            keyboardType: TextInputType.emailAddress,
                            prefixIcon: Icons.email_outlined,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter an username or email';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: isSmallDevice ? 8 : 10),
                          CustomFormField(
                            autofillHints: const [AutofillHints.password],
                            labelSeparate: true,
                            controller: _passwordController,
                            label: 'Password',
                            isPassword: true,
                            prefixIcon: Icons.lock_outline_rounded,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter a password';
                              }
                              return null;
                            },
                          ),
                          SizedBox(height: isSmallDevice ? 16 : 20),
                          CustomButton(
                            onPressed: _isLoading ? null : _handleSignIn,
                            text: _isLoading ? 'Signing In...' : 'Sign In',
                            height: isSmallDevice ? 48 : 55,
                            isLoading: _isLoading,
                            borderRadius: 15,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Reduced vertical space
              SizedBox(height: 20),

              // Debug button
              if (kDebugMode)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  child: TextButton.icon(
                    onPressed: () async {
                      LoadingManager.startLoading();
                      await Get.find<AuthService>().debugSignIn();
                      LoadingManager.dismissLoading();
                    },
                    icon: const Icon(Icons.bug_report),
                    label: const Text("Debug Sign In"),
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).primaryColor,
                    ),
                  ),
                ),

              // Version info at the bottom
              PoweredBySection(context: context),
            ],
          ),
        ),
      ),
    );
  }
}
