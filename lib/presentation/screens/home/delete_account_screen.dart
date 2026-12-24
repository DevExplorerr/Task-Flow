// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:task_management_app/global/snackbar.dart';
import 'package:task_management_app/logic/provider/settings_provider.dart';
import 'package:task_management_app/logic/provider/task_provider.dart';
import 'package:task_management_app/presentation/screens/auth/login_screen.dart';
import 'package:task_management_app/logic/services/auth_service.dart';
import 'package:task_management_app/core/constants/app_colors.dart';
import 'package:task_management_app/presentation/widgets/app_bar/custom_app_bar.dart';
import 'package:task_management_app/presentation/widgets/buttons/custom_button.dart';
import 'package:task_management_app/presentation/widgets/forms/custom_textfield.dart';

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  bool obsecureText = true;
  bool isLoading = false;
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> deleteAccount() async {
    if (emailController.text.isEmpty || passwordController.text.isEmpty) {
      showFloatingSnackBar(
        context,
        message: "Please fill all fields",
        backgroundColor: AppColors.error,
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      await context.read<TaskProvider>().stopListeningAndCancelNotifications();
      await authservice.value.deleteAccount(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      if (!mounted) return;
      showFloatingSnackBar(
        context,
        message: "Account deleted successfully",
        backgroundColor: AppColors.success,
      );

      await Future.delayed(const Duration(seconds: 1));

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      _resumeTaskListenerAfterFailure();
      if (!mounted) return;
      showFloatingSnackBar(
        context,
        message: e.message ?? "Account deletion failed",
        backgroundColor: AppColors.error,
      );
    } catch (e) {
      _resumeTaskListenerAfterFailure();
      if (!mounted) return;
      showFloatingSnackBar(
        context,
        message: "An unexpected error occurred",
        backgroundColor: AppColors.error,
      );
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _resumeTaskListenerAfterFailure() {
    if (!mounted || authservice.value.currentUser == null) return;
    context.read<TaskProvider>().resumeListening(
          notificationsEnabled:
              context.read<SettingsProvider>().notificationEnabled,
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: PreferredSize(
          preferredSize: Size.fromHeight(50),
          child: const CustomAppBar(),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 25),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Icon(
                      Icons.delete_forever,
                      size: 80,
                      color: theme.iconTheme.color,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    "Delete my account",
                    style: theme.textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 40),
                  CustomTextfield(
                    hintText: "Email",
                    text: "Enter your email",
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 25),
                  CustomTextfield(
                    hintText: 'Enter your password',
                    text: 'Password',
                    keyboardType: TextInputType.visiblePassword,
                    obsecureText: obsecureText,
                    controller: passwordController,
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          obsecureText = !obsecureText;
                        });
                      },
                      icon: Icon(
                        obsecureText ? Icons.visibility_off : Icons.visibility,
                        color: theme.iconTheme.color,
                      ),
                    ),
                  ),
                  const SizedBox(height: 35),
                  isLoading
                      ? Center(
                          child: CircularProgressIndicator(
                            color: theme.primaryColor,
                            strokeWidth: 5,
                          ),
                        )
                      : CustomButton(
                          onPressed: () => deleteAccount(),
                          height: 50,
                          width: double.infinity,
                          fontSize: 22,
                          buttonText: 'Delete Permanently',
                        ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
