import 'package:semes_project/shared/loop_touch.dart';
import 'package:semes_project/shared/widgets/app_feedback.dart';
import 'package:semes_project/features/auth/auth_feedback_message.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:semes_project/app/router/app_router.dart';
import 'package:semes_project/shared/widgets/custom_loader.dart';
import 'package:semes_project/shared/widgets/custom_text_field.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:semes_project/features/auth/signup/signup_actions.dart';

class Signup extends StatefulWidget {
  const Signup({super.key, this.entrance = const AlwaysStoppedAnimation<double>(1)});
  final Animation<double> entrance;

  @override
  State<Signup> createState() => _SignupState();
}

class _SignupState extends State<Signup> {
  TextEditingController nameController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController passwordController = TextEditingController();
  bool isLoading = false;
  bool isGoogleLoading = false;

  Future<void> signupUser() async {
    if (isLoading || isGoogleLoading) return;
    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text;
    if (name.isEmpty || email.isEmpty || password.isEmpty) {
      FocusScope.of(context).unfocus();
      AppFeedback.warning(context, 'Please enter your name, email and password.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => isLoading = true);
    try {
      await SignupActions().register(name: name, email: email, password: password);
      if (!mounted) return;

      nameController.clear();
      emailController.clear();
      passwordController.clear();
      AppFeedback.success(context, 'Account created successfully.');
      Navigator.pushNamedAndRemoveUntil(context, AppRouter.splashRoute, (route) => false);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      AppFeedback.error(context, authFeedbackMessage(e, 'Unable to create account.'));
    } on FirebaseException catch (e) {
      debugPrint('Account setup failed: ${e.code}');
      if (!mounted) return;
      AppFeedback.error(context, 'Unable to finish account setup. Please try signing in.');
    } catch (_) {
      if (!mounted) return;
      AppFeedback.error(context, 'Unable to create account. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> signUpWithGoogle() async {
    if (isLoading || isGoogleLoading) return;
    FocusScope.of(context).unfocus();
    setState(() => isGoogleLoading = true);
    try {
      await SignupActions().signInWithGoogle();
      if (!mounted) return;

      // Google may sign in an existing account rather than create a new one.
      AppFeedback.success(context, 'Signed in successfully.');
      Navigator.pushNamedAndRemoveUntil(context, AppRouter.splashRoute, (route) => false);
    } on GoogleSignInException catch (e) {
      if (!mounted || e.code == GoogleSignInExceptionCode.canceled) return;
      AppFeedback.error(context, 'Google sign-in failed. Please try again.');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      AppFeedback.error(context, authFeedbackMessage(e, 'Google sign-in failed.'));
    } on FirebaseException catch (e) {
      debugPrint('Google account setup failed: ${e.code}');
      if (!mounted) return;
      AppFeedback.error(context, 'Unable to finish account setup. Please try signing in.');
    } catch (_) {
      if (!mounted) return;
      AppFeedback.error(context, 'Google sign-in failed. Please try again.');
    } finally {
      if (mounted) setState(() => isGoogleLoading = false);
    }
  }

  Widget _arrive(double start, Widget child) {
    final phase = widget.entrance.drive(CurveTween(
      curve: Interval(start, start + .23, curve: Curves.easeOutCubic),
    ));
    return FadeTransition(
      opacity: phase,
      child: SlideTransition(
        position: phase.drive(Tween<Offset>(
          begin: const Offset(0, .48), end: Offset.zero,
        )),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      // Keep the original design canvas at full screen size.
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Only the scroll viewport shrinks, never the design itself.
          return Padding(
            padding: EdgeInsets.only(bottom: keyboardHeight),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const ClampingScrollPhysics(),
              child: SizedBox(
                width: constraints.maxWidth,
                height: constraints.maxHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Background Image
                    Image.asset('assets/images/signup-bg.png', fit: BoxFit.cover),

                    SafeArea(
                      maintainBottomViewPadding: true,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          return SizedBox(
                            width: constraints.maxWidth,
                            height: constraints.maxHeight,
                            child: FittedBox(
                              fit: BoxFit.contain,
                              alignment: Alignment.center,
                              child: SizedBox(
                                width: 360,
                                height: 810,
                                child: Stack(
                                  children: [
                                    // Heading
                                    Positioned(
                                      left: 22,
                                      top: 164,
                                      child: _arrive(
                                        .50,
                                        Text(
                                          'Sign Up',
                                          style: GoogleFonts.ibmPlexSerif(
                                            fontSize: 45,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Subtitle
                                    Positioned(
                                      left: 24,
                                      top: 225,
                                      child: _arrive(
                                        .52,
                                        SizedBox(
                                          width: 200,
                                          child: Text(
                                            'Create your account to\ncontinue',
                                            style: GoogleFonts.roboto(
                                              fontSize: 12,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Already have an account?
                                    Positioned(
                                      left: 22,
                                      top: 268,
                                      child: _arrive(
                                        .54,
                                        Text(
                                          'Already have an\naccount?',
                                          style: GoogleFonts.ibmPlexSans(
                                            fontSize: 14,
                                            fontStyle: FontStyle.italic,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Sign In small button
                                    Positioned(
                                      left: 14,
                                      top: 315,
                                      child: _arrive(
                                        .56,
                                        SizedBox(
                                          width: 123,
                                          height: 38,
                                          child: ElevatedButton(
                                            onPressed: LoopTouch.bind(Cue.nav, () {
                                              Navigator.pushNamed(context, AppRouter.signinRoute);
                                            }),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Color(0xFF07076C),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(30),
                                              ),
                                              padding: EdgeInsets.zero,
                                            ).copyWith(enableFeedback: false),
                                            child: Text(
                                              'Sign In',
                                              style: GoogleFonts.ibmPlexSans(
                                                fontSize: 20,
                                                color: Colors.white,
                                                fontStyle: FontStyle.italic,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Full Name Field
                                    Positioned(
                                      left: 14,
                                      top: 390,
                                      child: _arrive(
                                        .59,
                                        SizedBox(
                                          width: 332,
                                          height: 52,
                                          child: SignupTextField(
                                            hintText: 'Full Name',
                                            prefixIcon: Icons.person_outline,
                                            controller: nameController,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Email Field
                                    Positioned(
                                      left: 14,
                                      top: 458,
                                      child: _arrive(
                                        .625,
                                        SizedBox(
                                          width: 332,
                                          height: 52,
                                          child: SignupTextField(
                                            hintText: 'Email Address',
                                            prefixIcon: Icons.email_outlined,
                                            controller: emailController,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Password Field
                                    Positioned(
                                      left: 14,
                                      top: 526,
                                      child: _arrive(
                                        .66,
                                        SizedBox(
                                          width: 332,
                                          height: 52,
                                          child: SignupTextField(
                                            hintText: 'Password',
                                            prefixIcon: Icons.lock_rounded,
                                            postfixIcon: Icons.remove_red_eye,
                                            obscureText: true,
                                            controller: passwordController,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Main Sign Up Button
                                    Positioned(
                                      left: 101,
                                      top: 600,
                                      child: _arrive(
                                        .695,
                                        Container(
                                          width: 158,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            color: Color(0xFF07076C),
                                            borderRadius: BorderRadius.circular(30),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Color(0xFF143DF4).withValues(alpha: 0.5),
                                                blurRadius: 12,
                                                offset: Offset(0, 4),
                                              ),
                                            ],
                                          ),
                                          child: ElevatedButton(
                                            onPressed: LoopTouch.bind(
                                              Cue.primary,
                                              isLoading ? null : signupUser,
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: Colors.transparent,
                                              shadowColor: Colors.transparent,
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(30),
                                              ),
                                            ).copyWith(enableFeedback: false),
                                            child: isLoading
                                                ? SizedBox(
                                                    width: 24,
                                                    height: 24,
                                                    child: CustomLoader(size: 100,color: Colors.white),
                                                  )
                                                : Text(
                                                    'Sign Up',
                                                    style: GoogleFonts.ibmPlexSans(
                                                      fontSize: 24,
                                                      fontWeight: FontWeight.w600,
                                                      letterSpacing: 1.5,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Google Sign Up Button
                                    Positioned(
                                      left: 14,
                                      top: 670,
                                      child: _arrive(
                                        .73,
                                        Container(
                                          width: 332,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(30),
                                          ),

                                          child: TextButton(
                                            onPressed: LoopTouch.bind(
                                              Cue.primary,
                                              (isGoogleLoading || isLoading)
                                                  ? null
                                                  : signUpWithGoogle,
                                            ),

                                            style: TextButton.styleFrom(
                                              backgroundColor: Colors.transparent,
                                              foregroundColor: Colors.black,
                                              padding: EdgeInsets.zero,
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(30),
                                              ),
                                            ).copyWith(enableFeedback: false),

                                            child: isGoogleLoading
                                                ? SizedBox(
                                                    width: 22,
                                                    height: 22,
                                                    child: CustomLoader(size: 100),
                                                  )
                                                : Row(
                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                    children: [
                                                      SvgPicture.asset(
                                                        'assets/images/devicon_google.svg',
                                                        width: 23,
                                                        height: 23,
                                                      ),

                                                      SizedBox(width: 12),

                                                      Text(
                                                        'Continue with Google',
                                                        style: GoogleFonts.ibmPlexSerif(
                                                          fontSize: 19,
                                                          color: Colors.black,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 758,
                                      left: 0,
                                      right: 0,
                                      child: _arrive(
                                        .76,
                                        Column(
                                          children: [
                                            Text(
                                              "© 2026 all rights reserved",
                                              style: TextStyle(color: Colors.white, fontSize: 12),
                                            ),
                                            Text(
                                              "Made with ♡ by ZS Developer's",
                                              style: TextStyle(color: Colors.white, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();

    super.dispose();
  }
}
