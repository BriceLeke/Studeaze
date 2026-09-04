# Google ML Kit Text Recognition keep rules
# This prevents R8 from stripping away language-specific recognizer classes
-keep class com.google.mlkit.vision.text.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_common.** { *; }

# Ignore missing references to language-specific recognizers (Chinese, Devanagari, Japanese, Korean)
# These are referenced by the library but may not be included if your app doesn't use them.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
