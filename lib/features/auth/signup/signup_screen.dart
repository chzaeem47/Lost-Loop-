import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:semes_project/app/router/app_router.dart';
import 'package:semes_project/shared/widgets/custom_text_field.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:semes_project/features/auth/signup/signup_actions.dart';

class Signup extends StatefulWidget {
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
    setState(() {
      isLoading = true;
    });

    try {
      await SignupActions().register(
        name: nameController.text,
        email: emailController.text,
        password: passwordController.text,
      );

      if (!mounted) return;

      nameController.clear();
      emailController.clear();
      passwordController.clear();

      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRouter.splashRoute,
        (route) => false,
      );
    } on FirebaseException catch (e) {
      debugPrint('FIREBASE ERROR CODE: ${e.code}');
      debugPrint('FIREBASE ERROR MESSAGE: ${e.message}');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${e.code}: ${e.message}'),
          backgroundColor: Colors.red,
        ),
      );
    }  catch (e, stackTrace) {
  debugPrint('SIGNUP ERROR: $e');
  debugPrint('ERROR DETAILS: $stackTrace');

  if (!mounted) return;

  ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(
  content: Text('Error: $e'),
  backgroundColor: Colors.red,
  ),
  );
} finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Future<void> signUpWithGoogle() async {
    if (isLoading || isGoogleLoading) return;
    setState(() {
      isGoogleLoading = true;
    });

    try {
      await SignupActions().signInWithGoogle();

      if (!mounted) return;

      // 7. Navigate to existing Splash route
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRouter.splashRoute,
            (route) => false,
      );

    } on GoogleSignInException catch (e) {
      if (!mounted) return;

      if (e.code != GoogleSignInExceptionCode.canceled) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.description ?? 'Google Sign Up failed!'),
            backgroundColor: Colors.red,
          ),
        );
      }

    } on FirebaseException catch (e) {
      debugPrint('GOOGLE FIREBASE ERROR CODE: ${e.code}');
      debugPrint('GOOGLE FIREBASE ERROR: ${e.message}');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${e.code}: ${e.message}'),
          backgroundColor: Colors.red,
        ),
      );

    } catch (e, stackTrace) {
      debugPrint('GOOGLE SIGNUP ERROR: $e');
      debugPrint('GOOGLE SIGNUP STACKTRACE: $stackTrace');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Google signup failed: $e'),
          backgroundColor: Colors.red,
        ),
      );

    } finally {
      if (mounted) {
        setState(() {
          isGoogleLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background Image
          Image.asset('assets/images/signup-bg.png', fit: BoxFit.cover),

          SafeArea(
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
                            child: Text(
                              'Sign Up',
                              style: GoogleFonts.ibmPlexSerif(
                                fontSize: 45,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),

                          // Subtitle
                          Positioned(
                            left: 24,
                            top: 225,
                            child: SizedBox(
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

                          // Already have an account?
                          Positioned(
                            left: 22,
                            top: 268,
                            child: Text(
                              'Already have an\naccount?',
                              style: GoogleFonts.ibmPlexSans(
                                fontSize: 14,
                                fontStyle: FontStyle.italic,
                                color: Colors.white,
                              ),
                            ),
                          ),

                          // Sign In small button
                          Positioned(
                            left: 14,
                            top: 315,
                            child: SizedBox(
                              width: 123,
                              height: 38,
                              child: ElevatedButton(
                                onPressed: () {
                                  Navigator.pushNamed(
                                    context,
                                    AppRouter.signinRoute,
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Color(0xFF07076C),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  padding: EdgeInsets.zero,
                                ),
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

                          // Full Name Field
                          Positioned(
                            left: 14,
                            top: 390,
                            child: SizedBox(
                              width: 332,
                              height: 52,
                              child: SignupTextField(
                                hintText: 'Full Name',
                                prefixIcon: Icons.person_outline,
                                controller: nameController,
                              ),
                            ),
                          ),

                          // Email Field
                          Positioned(
                            left: 14,
                            top: 458,
                            child: SizedBox(
                              width: 332,
                              height: 52,
                              child: SignupTextField(
                                hintText: 'Email Address',
                                prefixIcon: Icons.email_outlined,
                                controller: emailController,
                              ),
                            ),
                          ),

                          // Password Field
                          Positioned(
                            left: 14,
                            top: 526,
                            child: SizedBox(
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

                          // Main Sign Up Button
                          Positioned(
                            left: 101,
                            top: 600,
                            child: Container(
                              width: 158,
                              height: 48,
                              decoration: BoxDecoration(
                                color: Color(0xFF07076C),
                                borderRadius: BorderRadius.circular(30),
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0xFF143DF4).withOpacity(0.5),
                                    blurRadius: 12,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ElevatedButton(
                                onPressed: isLoading ? null : signupUser,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                ),
                                child: isLoading
                                    ? SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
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

                          // Google Sign Up Button
                          Positioned(
                            left: 14,
                            top: 670,
                            child: Container(
                              width: 332,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(30),
                              ),

                              child: TextButton(
                                onPressed: (isGoogleLoading || isLoading)
                                    ? null
                                    : signUpWithGoogle,

                                style: TextButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  foregroundColor: Colors.black,
                                  padding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                ),

                                child: isGoogleLoading
                                    ? SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          color: Color(0xFF143DF4),
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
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
                          Positioned(
                            top: 758,
                            left: 0,
                            right: 0,
                            child: Column(
                              children: [
                                Text(
                                  "© 2026 all rights reserved",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  "Made with ♡ by ZS Developer's",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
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
