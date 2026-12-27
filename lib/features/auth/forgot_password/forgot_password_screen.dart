import 'package:semes_project/shared/loop_touch.dart';
import 'package:semes_project/shared/widgets/app_feedback.dart';
import 'package:semes_project/features/auth/auth_feedback_message.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/shared/widgets/rights_footer.dart';
import 'package:semes_project/shared/widgets/custom_text_field.dart';

import 'package:semes_project/features/auth/forgot_password/forgot_password_actions.dart';

import '../../../shared/widgets/custom_loader.dart';

class Forgot extends StatefulWidget {
  const Forgot({super.key});

  @override
  State<Forgot> createState() => _ForgotState();
}

class _ForgotState extends State<Forgot> {
  TextEditingController emailController = TextEditingController();
  bool isLoading = false;

  Future<void> sendResetLink() async {
    if (isLoading) return;
    final email = emailController.text.trim();

    if (email.isEmpty) {
      AppFeedback.warning(context, 'Please enter your email to get the reset link.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => isLoading = true);

    const submitted = 'If an account exists for this email, a reset link will be sent.';
    try {
      await ForgotPasswordActions().sendResetLink(email);
      if (!mounted) return;
      AppFeedback.success(context, submitted);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      // Avoid disclosing whether this email belongs to an account.
      if (e.code == 'user-not-found') {
        AppFeedback.success(context, submitted);
      } else {
        AppFeedback.error(context, authFeedbackMessage(e, 'Unable to send reset link.'));
      }
    } catch (_) {
      if (!mounted) return;
      AppFeedback.error(context, 'Unable to send reset link. Please try again.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Full-screen background
          Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage("assets/images/signup-bg.png"),
                fit: BoxFit.cover,
              ),
            ),
          ),
          // Responsive content
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Original width: 332px
                // Smaller screens automatically reduce it
                final double contentWidth = (constraints.maxWidth - 28)
                    .clamp(0.0, 332.0)
                    .toDouble();
                // Reduce top spacing on shorter screens
                final double topPadding = constraints.maxHeight < 650 ? 20 : 50;
                return SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          // Email field and reset button
                          Expanded(
                            child: Center(
                              child: Padding(
                                padding: EdgeInsets.only(top: topPadding),
                                child: SizedBox(
                                  width: contentWidth,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SignupTextField(
                                        hintText: "Enter your email to get a reset link",
                                        prefixIcon: Icons.email,
                                        controller: emailController,
                                      ),

                                      SizedBox(height: 20),

                                      TextButton(
                                        onPressed: LoopTouch.bind(
                                          Cue.primary,
                                          isLoading ? null : sendResetLink,
                                        ),

                                        style: TextButton.styleFrom(
                                          backgroundColor: Color(0xFF07076C),

                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(30),
                                          ),

                                          padding: EdgeInsets.all(11),
                                        ).copyWith(enableFeedback: false),

                                        child: isLoading
                                            ? SizedBox(
                                                width: 22,
                                                height: 22,
                                                child: CustomLoader(size: 100),
                                              )
                                            : Padding(
                                                padding: EdgeInsets.all(5),

                                                child: Text(
                                                  "Get Reset Link",

                                                  style: GoogleFonts.ibmPlexSans(
                                                    color: Colors.white,
                                                    fontStyle: FontStyle.italic,
                                                    fontSize: 18,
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

                          // Footer
                          RightsFooter(),

                          SizedBox(height: 15),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Back button overlay
          Positioned(
            top: 10,
            left: 3,

            child: SafeArea(
              child: IconButton(
                enableFeedback: false,
                onPressed: LoopTouch.bind(Cue.nav, () {
                  Navigator.pop(context);
                }),

                icon: Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 24),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }
}
