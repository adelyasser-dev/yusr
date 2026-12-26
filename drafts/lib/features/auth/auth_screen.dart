import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/services/firebase_sync_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  bool _isLoading = false;
  bool _obscurePassword = true;
  
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleAuth() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      if (_isLogin) {
        await FirebaseSyncService.loginUser(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        await FirebaseSyncService.registerUser(
          email: _emailController.text.trim(),
          password: _passwordController.text,
          displayName: _nameController.text.trim(),
        );
      }

      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),

              // Header
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('🌙', style: TextStyle(fontSize: 48)),
                  const SizedBox(height: 16),
                  Text(
                    _isLogin ? 'أهلاً بعودتك' : 'أهلاً بك في ختمة برو',
                    style: AppTextStyles.headline1,
                  ),
                  Text(
                    _isLogin ? 'سجل دخولك لمتابعة تقدمك' : 'أنشئ حسابك لبدء الرحلة',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // Form
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    // Email
                    TextFormField(
                      controller: _emailController,
                      decoration: InputDecoration(
                        hintText: 'البريد الإلكتروني',
                        prefixIcon: const Icon(Icons.email_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        if (value?.isEmpty ?? true) return 'أدخل البريد الإلكتروني';
                        if (!value!.contains('@')) return 'البريد غير صحيح';
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Name (Register only)
                    if (!_isLogin) ...[
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          hintText: 'اسمك الكامل',
                          prefixIcon: const Icon(Icons.person_outline),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        validator: (value) {
                          if (value?.isEmpty ?? true) return 'أدخل اسمك';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Password
                    TextFormField(
                      controller: _passwordController,
                      decoration: InputDecoration(
                        hintText: 'كلمة المرور',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      obscureText: _obscurePassword,
                      validator: (value) {
                        if (value?.isEmpty ?? true) return 'أدخل كلمة المرور';
                        if (value!.length < 6) return 'كلمة المرور قصيرة جداً';
                        return null;
                      },
                    ),

                    const SizedBox(height: 24),

                    // Submit Button
                    GoldBtn(
                      label: _isLoading
                          ? 'جاري المعالجة...'
                          : (_isLogin ? 'دخول' : 'إنشاء حساب'),
                      onTap: _isLoading ? null : _handleAuth,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Toggle Login/Register
              Center(
                child: GestureDetector(
                  onTap: () => setState(() => _isLogin = !_isLogin),
                  child: RichText(
                    text: TextSpan(
                      text: _isLogin ? 'ليس لديك حساب؟ ' : 'لديك حساب بالفعل؟ ',
                      style: AppTextStyles.caption,
                      children: [
                        TextSpan(
                          text: _isLogin ? 'إنشاء حساب' : 'دخول',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.gold,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 40),

              // Info Box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.emerald.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.emerald),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('💡 فوائد التسجيل:', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text('✅ مزامنة تقدمك على جميع الأجهزة', style: AppTextStyles.caption),
                    Text('✅ مشاركة التقدم مع العائلة', style: AppTextStyles.caption),
                    Text('✅ نسخ احتياطية آمنة للبيانات', style: AppTextStyles.caption),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
