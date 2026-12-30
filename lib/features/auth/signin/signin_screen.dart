import 'package:semes_project/shared/loop_touch.dart';
import 'package:semes_project/shared/widgets/app_feedback.dart';
import 'package:semes_project/features/auth/auth_feedback_message.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:semes_project/app/router/app_router.dart';
import 'package:semes_project/shared/widgets/custom_text_field.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:semes_project/features/auth/signin/signin_actions.dart';

import '../../../shared/widgets/custom_loader.dart';

class Signin extends StatefulWidget {
  @override
  State<Signin> createState() => _SigninState();
}

class _SigninState extends State<Signin> {
  TextEditingController emailController = TextEditingController();
  TextEditingController passwordController = TextEditingController();

  bool isLoading = false;
  bool isGoogleLoading = false;

  Future<void> signinUser() async {
    if (isLoading || isGoogleLoading) return;
    final email = emailController.text.trim();
    final password = passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      FocusScope.of(context).unfocus();
      AppFeedback.warning(context, 'Please enter your email and password.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => isLoading = true);
    try {
      await SigninActions().signIn(email: email, password: password);
      if (!mounted) return;

      emailController.clear();
      passwordController.clear();
      AppFeedback.success(context, 'Signed in successfully.');
      Navigator.pushNamedAndRemoveUntil(context, AppRouter.splashRoute, (route) => false);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      AppFeedback.error(context, authFeedbackMessage(e, 'Unable to sign in.'));
    } catch (_) {
      if (!mounted) return;
      AppFeedback.error(context, 'Unable to sign in. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> signInWithGoogle() async {
    if (isLoading || isGoogleLoading) return;
    FocusScope.of(context).unfocus();
    setState(() => isGoogleLoading = true);
    try {
      await SigninActions().signInWithGoogle();
      if (!mounted) return;

      emailController.clear();
      passwordController.clear();
      AppFeedback.success(context, 'Signed in successfully.');
      Navigator.pushNamedAndRemoveUntil(context, AppRouter.splashRoute, (route) => false);
    } on GoogleSignInException catch (e) {
      if (!mounted || e.code == GoogleSignInExceptionCode.canceled) return;
      AppFeedback.error(context, 'Google sign-in failed. Please try again.');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      AppFeedback.error(context, authFeedbackMessage(e, 'Google sign-in failed.'));
    } catch (_) {
      if (!mounted) return;
      AppFeedback.error(context, 'Google sign-in failed. Please try again.');
    } finally {
      if (mounted) setState(() => isGoogleLoading = false);
    }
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
                    // Full-screen background image
                    Image.asset('assets/images/signup-bg.png', fit: BoxFit.cover),

                    // Responsive content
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
                                  clipBehavior: Clip.hardEdge,
                                  children: [
                                    // Sign In heading
                                    Positioned(
                                      left: 22,
                                      top: 164,
                                      child: Text(
                                        "Sign In",
                                        style: GoogleFonts.ibmPlexSans(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 45,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),

                                    // Subtitle
                                    Positioned(
                                      left: 24,
                                      top: 225,
                                      child: SizedBox(
                                        width: 160,
                                        child: Text(
                                          "Enter your credentials to\ncontinue",
                                          style: GoogleFonts.roboto(
                                            color: Colors.grey.shade300,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Don't have an account?
                                    Positioned(
                                      left: 22,
                                      top: 268,
                                      child: Text(
                                        "Don't have an\naccount?",
                                        style: GoogleFonts.ibmPlexSans(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 14,
                                          color: Colors.white,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ),

                                    // Sign Up button
                                    Positioned(
                                      left: 14,
                                      top: 315,
                                      width: 123,
                                      height: 38,
                                      child: TextButton(
                                        onPressed: LoopTouch.bind(Cue.nav, () {
                                          Navigator.pushNamed(context, AppRouter.signupRoute);
                                        }),
                                        style: TextButton.styleFrom(
                                          backgroundColor: Color(0xff07076C),
                                          foregroundColor: Colors.white,
                                          padding: EdgeInsets.zero,
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(100),
                                          ),
                                        ).copyWith(enableFeedback: false),
                                        child: Text(
                                          "SignUp",
                                          style: GoogleFonts.ibmPlexSans(
                                            fontSize: 20,
                                            color: Colors.white,
                                            fontWeight: FontWeight.w500,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Email field
                                    Positioned(
                                      left: 14,
                                      top: 415,
                                      width: 332,
                                      height: 52,
                                      child: SignupTextField(
                                        hintText: "Enter your Email",
                                        prefixIcon: Icons.email_outlined,
                                        controller: emailController,
                                      ),
                                    ),

                                    // Password field
                                    Positioned(
                                      left: 14,
                                      top: 493,
                                      width: 332,
                                      height: 52,
                                      child: SignupTextField(
                                        hintText: "Enter your Password",
                                        prefixIcon: Icons.lock_rounded,
                                        postfixIcon: Icons.remove_red_eye,
                                        obscureText: true,
                                        controller: passwordController,
                                      ),
                                    ),

                                    // Forgot password
                                    Positioned(
                                      right: 25,
                                      top: 558,
                                      child: TextButton(
                                        onPressed: LoopTouch.bind(Cue.nav, () {
                                          Navigator.pushNamed(context, AppRouter.forgotRoute);
                                        }),
                                        style: TextButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                          minimumSize: Size.zero,
                                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        ).copyWith(enableFeedback: false),
                                        child: Text(
                                          "Forgot password?",
                                          style: GoogleFonts.ibmPlexSans(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Sign In button
                                    Positioned(
                                      left: 101,
                                      top: 587,
                                      width: 158,
                                      height: 48,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Color(0xff07076C),
                                          borderRadius: BorderRadius.circular(40),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Color(0xff143DF4).withValues(alpha: 0.3),
                                              blurRadius: 15,
                                              offset: Offset(0, 6),
                                            ),
                                          ],
                                        ),

                                        child: TextButton(
                                          onPressed: LoopTouch.bind(
                                            Cue.primary,
                                            (isLoading || isGoogleLoading) ? null : signinUser,
                                          ),

                                          style: TextButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(40),
                                            ),
                                          ).copyWith(enableFeedback: false),

                                          child: isLoading
                                              ? SizedBox(
                                                  width: 24,
                                                  height: 24,
                                            child: CustomLoader(
                                              size: 100,
                                              color: Colors.white,
                                            ),
                                                )
                                              : Text(
                                                  "Sign In",
                                                  style: GoogleFonts.ibmPlexSans(
                                                    fontSize: 24,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.white,
                                                    letterSpacing: 1.5,
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ),

                                    // Continue with Google button
                                    Positioned(
                                      left: 14,
                                      top: 660,
                                      width: 332,
                                      height: 44,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(199),
                                        ),

                                        child: TextButton(
                                          onPressed: LoopTouch.bind(
                                            Cue.primary,
                                            (isGoogleLoading || isLoading)
                                                ? null
                                                : signInWithGoogle,
                                          ),

                                          style: TextButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            backgroundColor: Colors.transparent,
                                            foregroundColor: Colors.black,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(199),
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
                                                      "assets/images/devicon_google.svg",
                                                      width: 23,
                                                      height: 23,
                                                    ),

                                                    SizedBox(width: 12),

                                                    Text(
                                                      "Continue with Google",
                                                      textAlign: TextAlign.center,
                                                      style: GoogleFonts.ibmPlexSans(
                                                        fontSize: 19,
                                                        fontStyle: FontStyle.italic,
                                                        color: Colors.black,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                      ),
                                    ),

                                    // Footer
                                    Positioned(
                                      top: 758,
                                      left: 0,
                                      right: 0,
                                      child: Column(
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
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }
}
