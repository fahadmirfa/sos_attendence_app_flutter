import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/edit_profile_image_provider.dart';
import '../../utils/app_colors.dart';
import 'capture_profile_image_screen.dart';

class EditProfileImageScreen extends StatelessWidget {
  const EditProfileImageScreen({super.key, this.onProfileImageUpdated});

  final Future<void> Function()? onProfileImageUpdated;

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    return ChangeNotifierProvider(
      create: (_) => EditProfileImageProvider(authToken: auth.authToken),
      child: _EditProfileImageView(
        onProfileImageUpdated: onProfileImageUpdated,
      ),
    );
  }
}

class _EditProfileImageView extends StatelessWidget {
  const _EditProfileImageView({this.onProfileImageUpdated});

  final Future<void> Function()? onProfileImageUpdated;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EditProfileImageProvider>();
    final auth = context.read<AuthProvider>();
    final selectedPath = provider.selectedImage?.path;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Edit profile photo'),
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 30),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 26),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFB71C1C), Color(0xFFE53935)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 184,
                      height: 184,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white70, width: 2),
                      ),
                      child: ClipOval(
                        child: selectedPath != null
                            ? Image.file(
                                File(selectedPath),
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    _currentImage(auth.employeeImageUrl),
                              )
                            : _currentImage(auth.employeeImageUrl),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      auth.employeeName.isEmpty
                          ? 'Employee'
                          : auth.employeeName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      selectedPath == null
                          ? 'Choose a new photo for your profile'
                          : provider.selectedImage!.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .82),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (provider.error != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: .2),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.danger,
                        size: 19,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          provider.error!,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton.icon(
                  onPressed: provider.isPicking || provider.isUploading
                      ? null
                      : provider.pickImage,
                  icon: provider.isPicking
                      ? const SizedBox(
                          width: 19,
                          height: 19,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_library_outlined),
                  label: Text(
                    selectedPath == null
                        ? 'Choose photo'
                        : 'Choose another photo',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: .35),
                    ),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton.icon(
                  onPressed: provider.isPicking || provider.isUploading
                      ? null
                      : () async {
                          final imagePath = await Navigator.of(context)
                              .push<String>(
                                MaterialPageRoute<String>(
                                  builder: (_) =>
                                      const CaptureProfileImageScreen(),
                                ),
                              );
                          if (imagePath == null || !context.mounted) return;
                          await provider.useCapturedImage(imagePath);
                        },
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Take a photo'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: .35),
                    ),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: selectedPath == null || provider.isUploading
                      ? null
                      : () async {
                          final imageUrl = await provider.upload();
                          if (imageUrl == null || !context.mounted) return;
                          try {
                            await auth.updateEmployeeImageUrl(imageUrl);
                          } catch (_) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Image uploaded, but profile could not be refreshed. Please reopen the app.',
                                ),
                              ),
                            );
                            return;
                          }
                          await onProfileImageUpdated?.call();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                  icon: provider.isUploading
                      ? const SizedBox(
                          width: 19,
                          height: 19,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text(
                    provider.isUploading ? 'Uploading photo...' : 'Save photo',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.primary.withValues(
                      alpha: .45,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Your photo will be uploaded securely to your employee profile.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _currentImage(String imageUrl) {
    if (imageUrl.trim().isNotEmpty) {
      return Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _imagePlaceholder(),
      );
    }
    return _imagePlaceholder();
  }

  Widget _imagePlaceholder() => Container(
    color: Colors.white.withValues(alpha: .18),
    child: const Icon(Icons.person_rounded, color: Colors.white, size: 88),
  );
}
