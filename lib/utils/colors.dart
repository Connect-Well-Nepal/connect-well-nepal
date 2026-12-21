import 'package:flutter/material.dart';

/// AppColors - Centralized color palette for Connect Well Nepal
/// 
/// This class defines the primary colors used throughout the app:
/// - Navy Blue: Represents trust and professionalism in healthcare
/// - Crimson Red: Honors the Nepalese flag
/// - Background colors: Clean and accessible
class AppColors {
  // Primary Color - Deep Navy Blue (Connect Well Blue)
  // Used for primary actions, headers, and branding
  static const Color primaryNavyBlue = Color(0xFF1A2F5A);
  
  // Secondary Color - Crimson Red (Nepal Red)
  // Used for accents, important CTAs, and complementary elements
  static const Color secondaryCrimsonRed = Color(0xFFAE173B);
  
  // Background Colors
  static const Color backgroundWhite = Color(0xFFFFFFFF);
  static const Color backgroundOffWhite = Color(0xFFF4F7FC);
  
  // Additional Utility Colors
  static const Color textPrimary = Color(0xFF243044);
  static const Color textSecondary = Color(0xFF4E5A70);
  static const Color dividerGray = Color(0xFFDBE2EC);
  static const Color successGreen = Color(0xFF28A745);
  
  // Private constructor to prevent instantiation
  AppColors._();
}

