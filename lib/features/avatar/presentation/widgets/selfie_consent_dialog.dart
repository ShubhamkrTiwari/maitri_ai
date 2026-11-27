import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

class SelfieConsentDialog extends StatelessWidget {
  const SelfieConsentDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Row(
        children: [
          Icon(Icons.privacy_tip_rounded, color: AppColors.primaryLight),
          SizedBox(width: 10),
          Expanded(child: Text('Privacy & 3D Face Creation')),
        ],
      ),
      content: const SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'How your selfie is processed:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            SizedBox(height: 8),
            Text('1. Your selfie photo is securely uploaded to generate your 3D avatar (.glb model).'),
            SizedBox(height: 6),
            Text('2. PRIVACY GUARANTEE: Your original selfie photo is automatically DELETED immediately after generating the 3D model.'),
            SizedBox(height: 6),
            Text('3. Your 3D model is stored in a private, RLS-protected storage bucket.'),
            SizedBox(height: 6),
            Text('4. You can delete your 3D model and return to cartoon avatar anytime in Settings.'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryLight,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('I Agree & Take Selfie'),
        ),
      ],
    );
  }
}
